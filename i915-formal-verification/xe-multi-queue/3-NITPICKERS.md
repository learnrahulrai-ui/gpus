# Every objection I could think of, with an answer

Words, again from zero, so this file stands alone:

- **page fault**: a GPU thread touched memory that is not there yet. It stops until driver answers.
- **queue**: one list per GPU where driver writes each new fault.
- **worker**: piece of kernel work that takes a fault from queue, brings memory, answers. Default 2.
- **poke**: `queue_work()`, asks kernel to run a worker.
- **asleep**: worker found queue empty and returned. Only a poke makes it look again.
- **A, B, C**: A is a slow fault. B and C are quick ones, on unrelated memory. C is what gets stuck.
- **bug in one line**: poke goes to a worker picked by turn. If that worker is busy with A, C waits for A while other worker sleeps.

Claim numbers point into `2-FACT-CHECK.md`.

## "There is no bug"

**1. Any awake worker pulls from shared queue, so C gets picked up.**
Only if some worker looks. Worker 1 already looked, found nothing and returned. Worker 0 is inside A.
Proof: C not answered for 3 s, worker 1 asleep in 300 of 300 looks.

**2. Kernel will just start another thread for it.**
Not for same piece of work. Kernel parks it behind thread that runs it now (claims 14, 15). Extra threads exist, but nobody gave them anything to run.

**3. Next fault will poke other worker, and that worker takes C too.**
True, if a next fault comes. GPU thread that raised C is stopped, so it cannot raise one. If program is alone beside A, C waits for all of A.
Proof: one-thread test, stuck in every run, with 2 to 8 workers.

**4. Workqueue is created with room for 2 at once, so 2 run at once.**
That number is an upper limit. It wakes nobody.

**5. Faults on same memory are meant to wait. That is design.**
Agreed, and patch keeps it. A and C are on unrelated memory and may belong to different programs.

**6. Your slow fault is made up. Faults take microseconds.**
Most do. But a fault on program memory that keeps changing is retried inside one worker for 10 s by default, 30 s with several memory nodes (claims 10, 11). Maintainers discussed "a work item runs for 30s" on 22 December (claim 20). Even common case costs: copying 2M of memory takes about 60 to 140 microseconds by maintainers' own numbers, and they wrote 24 patches to save waiting of that size (claim 22). This bug makes an unrelated fault wait for whatever is left of A, short or long.

**7. How often does it happen in real life?**
I do not know. No number from real programs, and I will not invent one. What is certain: with default 2 workers, while one is busy and other sleeps, every other poke goes to busy one. Section "ask them to look" below gives a way to measure.

## "Your evidence is weak"

**8. This is not real hardware.**
Correct, and commit message says so. Real parts: kernel, workqueues, locks, driver's own file byte for byte. Stand-ins: "bring memory" and "answer GuC". Bug sits entirely in real parts.

**9. Your stand-ins cause it.**
Stand-in only decides how long A takes. C waits for whatever is left of A, long or short. Model shows same thing with no time in it at all.

**10. A model is not code.**
Right, so there are two proofs. Model says which order of steps goes wrong. Test runs driver's own file and it goes wrong in that order.

**11. Your model was built to fail.**
Same model with no slow fault holds (`DriverSane`). Same model with fix holds. Only poke rule differs.

**12. Your timing is luck.**
4 full runs, same outcome each time. One-thread test gives exactly workers minus 1 answers before it is stuck, every time.

## "Your fix is wrong"

**13. Why not skip workers with `work_busy()`?**
It breaks. A worker can find queue empty and still be on its way out. It looks busy, so nobody is poked, then it leaves. Model finds this order (`TemptingFix`). Kernel's own text calls that function "unreliable" (claim 16).

**14. Why not poke everybody, every time?**
That is also correct in model (`PokeAll2`, `PokeAll3`). It costs more: every fault wakes every sleeper, most find nothing. Faults put back into queue would still need a poke of their own. If maintainers like it better, accept it. Rule stays same: if a fault waits and some worker sleeps, somebody is already on its way.

**15. Can fix lose a wake-up?**
Flag and queue change under one lock, so only two orders exist:
- C enters before worker checks: worker sees C.
- C enters after worker checks: flag is already 0, so C pokes it, and kernel runs it again after it returns.

Tested with 8 setups of 4096 faults from 6 threads: 0 lost, 0 answered again.

**16. Worker may stop after its 20 ms slice with faults left. Flag still says awake.**
It queues itself again before it stops, so it will look again. Flag tells truth (claim 13).

**17. Flag could stay 1 forever if work is cancelled.**
Nothing cancels these workers (claim 12).

**18. You added a loop inside an interrupt.**
At most 8 flags, under a lock already held there. In return, no poke at all when every worker is awake. Today every fault that is not chained pokes.

**19. Is it legal to call `queue_work()` there, under a spinlock?**
Driver already does exactly that, in same place, under same lock.

**20. Does order of faults change?**
No. Oldest in queue is still taken first.

**21. Worker 0 will do most work.**
Yes, lowest sleeper is poked first. Workers have nothing of their own that suffers from it.

**22. What with `num_pf_work=1`?**
Same as before: one worker, it serves everything in turn. Model `LoneWorker` holds.

**23. Does it cure all waiting?**
No, and do not claim it. If every worker is busy, C waits. Faults on same memory wait on its lock. SVM garbage collection shares this workqueue and can take a slot. Patch promises one thing only: if a fault waits and some worker sleeps, somebody is already on its way to queue.

## "Somebody else has it"

**24. Already known?**
I found no report in 43,497 subject lines, 119 mails of its own review threads, and 25 web searches. Closest is an AI review of 21 December: it says all workers must be stuck before others starve. Here one is enough. Gaps in that search are listed in `2-FACT-CHECK.md`, part D.

**24b. Was this not fixed in 2023?**
No. That was a lost poke: worker served a single fault per poke and a fault was forgotten. Workers loop until empty since then. Today no fault is forgotten, wrong worker gets poked.

**25. Matthew Auld changes these same lines right now.**
Yes, 6 patches of 21 December, not merged yet. His patch 2/6 turns `queue_work()` into `queue_work_node()` here. That picks a CPU group, not a worker, so turn stays and bug stays.
I did not guess this, I ran it: his 6 patches on top of tree, then same test. C still waits 380 ms, still never answered in 3 s. Then my fix on top: 0.35 ms, answered. Log: `test/run-on-top-of-pending-series.txt`. Rebased patch is ready in `on-top-of-pending-series/`, difference is one call.

**26. They may put a stuck fault back into queue instead of looping. Then bug is gone?**
Shorter, not gone. Poke by turn still lands on a busy worker for as long as it is busy. And faults put back today get no poke at all.

**27. This is AI slop.**
Do not argue. Commit message says AI helped. Offer script: `test/run.sh` rebuilds everything from a clean tree in about 2 minutes, and anybody can run it.

**28. Is this a security hole?**
I judge no, plain bug. Wait ends when slow fault ends. Nothing crashes, no data leaks. A program that wants to hurt others already has a stronger way, keeping every worker busy, and that is public on list since 21 December.
Against my view: queue is shared, so slow fault of one program delays another program.
Kernel rules (`Documentation/process/threat-model.rst`) leave this decision to a human, so it is yours. If you disagree with me, write to maintainers privately first.

## Trick questions they may ask you

| question | answer |
|---|---|
| With 8 workers and one slow fault, when does a lone GPU thread get stuck? | after 7 answers. Turn comes back to busy worker |
| Which worker serves C at last? | worker 0, same one that did A. It reads its note after A |
| Where is C while it waits? | in shared queue, state QUEUED. Nobody holds it |
| Is a lock held all that time? | not queue lock. New faults still enter queue fine |
| If D arrives on other memory, who gets served first? | C. Poke goes to worker 1, and it takes oldest |
| Why does fix poke again when a worker leaves faults behind? | faults put back into queue raise no interrupt, so nobody else would poke |
| What happens on a poke of a worker already poked? | nothing. A second note is not written |

## Ask them to look on real hardware, no patch needed

```
sudo ./test/watch_pagefault_info.py 60
```

Run it while one program makes slow faults and another makes quick ones. It reads `pagefault_info` in debugfs and prints longest time a fault waited beside a free worker. A woken worker needs microseconds, so milliseconds mean nobody was woken. Second place to look: `parallel_pagefault_count` in `gt0/stats`.

This script was tested on copied text of that file, not on a GPU.

## Only you can do these

1. Read `1-BUG-AND-FIX.md` until you can tell steps of section 4 without looking. Kernel rule: you must be able to defend it.
2. Open Sashiko link in `2-FACT-CHECK.md`, part D, and look at patch 04/12.
3. Decide on objection 28: plain bug or security.
4. Look at list once more on day of sending. If Matthew Auld's 6 patches are merged by then, use patch from `on-top-of-pending-series/`, otherwise use main one.
5. Put your name in patch and add your own `Signed-off-by`. No AI may do that.
6. Ask kernel who gets it: `./scripts/get_maintainer.pl 0001-*.patch`.
7. Send it. I sent nothing.
