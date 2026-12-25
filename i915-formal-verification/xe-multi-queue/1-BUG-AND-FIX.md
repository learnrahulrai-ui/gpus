# A page fault waits while a worker sleeps

> **Update 2026-12-24.** Version 1 is on Intel's list. Intel's short test run passed. Matthew Brost (Intel) answered that
> he had thought about something similar, and that the driver's own note about which fault a worker holds (`cache.start`)
> is enough, no new flag is needed
> (https://lists.freedesktop.org/archives/intel-xe/2026-December/156749.html). Version 2 in `version-2/` does it that way:
> a single file changes, model and all tests pass. Text below describes version 1.

Real bug, yes. It happens while everything runs normally: nothing fails, nothing is torn down.
A page fault can sit in xe's queue for as long as an unrelated slow fault takes, while a worker that could serve it sleeps.

Tree used: drm-xe-next `98209c0af1b6`, fetched 2026-12-23.

## 1. Words, from zero

| word | meaning |
|---|---|
| GPU thread | small program running on GPU |
| page fault | a GPU thread touched an address with no memory behind it yet. That thread stops until driver puts memory there and answers |
| GuC | small processor inside GPU. It carries each fault to driver and carries answer back |
| queue | list inside driver where every new fault is written. One queue for a whole GPU, shared by all programs |
| worker | piece of kernel work that takes a fault from queue, brings memory, answers. Default 2, at most 8 |
| poke | `queue_work()`. Asks kernel to run a worker |
| asleep | worker looked at queue, found it empty, returned. Only a poke makes it look again |
| busy | worker is bringing memory for some fault right now |

## 2. What engineers believe

Author, in commit text:

> Multiple workers can pull page faults from a single queue, eliminating any head-of-queue blocking.

Reviewer, 6 May 2026:

> In the end it could resolve to a case where a single queue had 4 workers instead of one which would be still faster than it is now.

Picture in their head: a fault is stuck only when something stands in front of it in its own queue. Share one queue, and nothing is stuck.

Hidden step in that picture: "some free worker will come and look". No line of code promises that.

## 3. What code does

`drivers/gpu/drm/xe/xe_pagefault.c`, lines 937, 972 and 974:

```c
return xe->usm.current_pf_work++ % xe->info.num_pf_work;
...
int work_index = xe_pagefault_work_index(xe);
queue_work(xe->usm.pagefault_wq, &xe->usm.pf_workers[work_index].work);
```

1. New fault goes into shared queue. Good: any worker may take it.
2. Poke goes to whichever worker has its turn. Nobody asks if that worker is busy.
3. Kernel rule: one piece of work never runs on two threads at once. Poking a busy worker only leaves a note, "run again after you finish".
4. So when turn lands on a busy worker, no free worker hears about this fault.

![](photos/02-data-and-code.jpg)

Kernel rule from step 3, in kernel's own code (`kernel/workqueue.c:1259`):

![](photos/06-busy-worker-rule.jpg)

## 4. Walk through, measured

Real Linux kernel, driver's own file, 2 workers. Numbers from `test/run-driver-as-is.txt`.
A, B and C are faults on unrelated addresses. A is slow, B and C are quick.

| time | what happens | worker 0 | worker 1 | queue |
|---|---|---|---|---|
| 0 ms | A arrives, turn 0, poke worker 0 | takes A | asleep | empty |
| just after | B arrives, turn 1, poke worker 1 | busy with A | takes B | empty |
| 0.43 ms | B answered | busy with A | finds queue empty, sleeps | empty |
| about 24 ms | C arrives, turn 2, 2 % 2 = 0, poke worker 0 | busy with A, gets a note | asleep, not poked | C |
| 24 to 404 ms | nothing | busy with A | asleep | C waits |
| 403.9 ms | A answered | takes C | asleep | empty |
| just after | C answered, **380.3 ms** after it arrived | | | |

Same steps with fix: C answered after **0.48 ms**.

![](photos/01-logic.jpg)
![](photos/05-measured-time.jpg)

## 5. Why nobody rescues C

1. Worker 0 reads its note only when A is over.
2. Worker 1 sleeps, and only a poke wakes it.
3. A later fault D would poke worker 1, and worker 1 would then take C as well. So rescue needs another fault.
4. But GPU thread that raised C is stopped. It cannot raise D.
5. If nobody else faults, C waits for all of A.

Test for step 5: A held open for 3 s. C was never answered in that time. Worker 1 was found asleep in 300 of 300 looks.

A and C can belong to different programs, because queue is shared by whole GPU:

![](photos/10-two-programs.jpg)

How long can A take? A fault on ordinary program memory that keeps changing is retried inside a single worker for 10 s by default, 30 s on machines with several memory nodes (`xe_device_sysfs.c`, text about `userptr_repin_timeout_ms`).

## 6. Trick question: "just add workers"

More workers make it rarer, not gone. Turn walks through all workers and comes back to busy one.

A GPU thread that raises its next fault only after last one is answered, beside a slow fault of 400 ms:

| workers | driver as is | with fix |
|---|---|---|
| 2 | 1 answered, then stuck | 543 answered |
| 3 | 2, then stuck | 550 |
| 4 | 3, then stuck | 541 |
| 5 | 4, then stuck | 548 |
| 6 | 5, then stuck | 534 |
| 7 | 6, then stuck | 559 |
| 8 | 7, then stuck | 549 |

![](photos/04-trick-more-workers.jpg)

## 7. Second face of same bug: many faults in one block

1. Driver guesses that faults inside one 2M block will be solved together, so it hangs them on first one.
2. Guess can be wrong: here each of 16 faults needs its own 64K piece.
3. Then 15 of them go back into queue. **Nobody is poked for them.**
4. Worker that put them back serves all of them alone, one after another.

| workers | driver as is | with fix |
|---|---|---|
| 2 | 323 ms, 1 worker serving | 184 ms, 2 serving |
| 4 | 323 ms, 1 worker serving | 101 ms, 4 serving |
| 8 | 323 ms, 1 worker serving | 61 ms, 8 serving |

Driver's own counter `parallel_pagefault_count` says same: 0 as is, 14 with fix.

![](photos/08-one-block-many-faults.jpg)

## 8. Fix

Rule that must hold: **if a fault waits and some worker sleeps, then somebody is already on its way to queue.**
Today that rule is broken. This is exactly what model checks, under name `NoFaultWaitsWhileAWorkerSleeps`.

1. Each worker gets a flag `awake`, guarded by queue lock.
2. New fault: find a worker with `awake` 0, set it to 1, poke that worker.
3. No such worker? Then every worker will look at queue again before it sleeps. No poke needed.
4. A worker that finds queue empty sets `awake` to 0 under that same lock, then returns.
5. A worker that takes a fault and leaves others behind pokes another sleeper. This covers section 7.

![](photos/03-fix.jpg)

Why a flag, and why under that lock: a worker can find queue empty and still be on its way out when C arrives. Flag already says 0, so C pokes it, and kernel runs it again after it returns.

![](photos/09-sleep-race.jpg)

What a fault looks like in memory:

![](photos/07-fault-bytes.jpg)

## 9. See it on real hardware, no patch needed

Driver already prints evidence. While C is stuck, debugfs file `pagefault_info` says (copied from test run):

```
pagefault queue queued count: 1
pagefault queue active count: 1
pagefault work[0] cache valid
pagefault work[1] cache invalid
```

One fault waits, one worker serves, one worker has nothing. `test/watch_pagefault_info.py` reads that file in a loop and reports longest such wait. It only reads.

## 10. What patch does not do

1. If every worker is busy, a new fault waits. Same as today.
2. Faults on same piece of memory still wait for each other on that memory's lock.
3. SVM garbage collection runs on same workqueue and can take a worker's slot.
4. It was not tested on Intel hardware. Only on a real kernel with stand-ins for "bring memory" and "answer GuC".

## 11. Files

| file | what |
|---|---|
| `0001-drm-xe-pagefault-Wake-a-worker-which-is-asleep-for-a.patch` | fix, author name left as placeholder, no sign-off (only a human may add it) |
| `on-top-of-pending-series/` | same fix, for use after Matthew Auld's 6 pending patches are merged. Bug is still there with his patches, tested |
| `AGENT-INSTRUCTIONS.txt` | give this to a coding agent on your laptop. It prepares patch and stops where you must sign and send |
| `pf_wake_test.c` | source 1: test around driver's own file |
| `FaultWake.tla` | source 2: model of wake-up logic, with `*.cfg` files |
| `test/run.sh` | builds and runs test from a clean tree, about 2 minutes |
| `test/watch_pagefault_info.py` | read-only watcher for a machine with a real GPU |
| `test/*.txt` | logs of runs and of model |
| `photos/` | 10 photos |
| `2-FACT-CHECK.md` | every claim and every photo against source, list or log |
| `3-NITPICKERS.md` | objections and answers |
| `PROGRESS.md` | log of this hunt |
