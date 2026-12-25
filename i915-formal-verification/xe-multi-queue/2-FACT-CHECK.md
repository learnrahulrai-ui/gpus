# Fact check, step by step

Every claim below can be opened and checked by hand. No blogs, no influencer posts.
Line numbers: drm-xe-next `98209c0af1b6`. `X` means `drivers/gpu/drm/xe`.

## A. Claims about driver code

| # | claim | where | what it says |
|---|---|---|---|
| 1 | one queue for whole GPU | `X/xe_device_types.h:351` | `struct xe_pagefault_queue pf_queue;` inside device struct |
| 2 | up to 8 workers, default 2 | `X/xe_device_types.h:347`, `X/xe_defaults.h:25`, `X/xe_module.c:86` | `XE_PAGEFAULT_WORK_MAX 8`, `XE_DEFAULT_NUM_PF_WORK 2`, `default=2, min=1, max=8` |
| 3 | goal is no head-of-queue blocking | `X/xe_pagefault.c:47` and `:55` | "This causes head-of-queue blocking across workers, killing parallelism", "This alleviates head-of-queue blocking" |
| 4 | poke is by turn | `X/xe_pagefault.c:937` | `return xe->usm.current_pf_work++ % xe->info.num_pf_work;` |
| 5 | nobody asks if chosen worker is busy | `X/xe_pagefault.c:972` to `:975` | index is taken and passed straight to `queue_work()` |
| 6 | comment above that function talks about an older shape of code | `X/xe_pagefault.c:930` | "can race with multiple page fault producers" while function itself asserts that queue lock is held |
| 7 | worker returns when queue is empty | `X/xe_pagefault.c:521` | `if (xe_pagefault_queue_empty(pf_queue)) return false;` |
| 8 | wrong guess puts faults back, no poke | `X/xe_pagefault.c:396` | `xe_pagefault_queue_unchain_requeue()` adds to queue and returns, no `queue_work()` in it |
| 9 | guess is a 2M block | `X/xe_pagefault.c:515` | `size_t align = SZ_2M;` |
| 10 | a slow fault loops inside one worker | `X/xe_pagefault.c:237` | `} while (err == -EAGAIN);` around pinning of program memory |
| 11 | that loop may last 10 s, or 30 s with several memory nodes | `X/xe_device.h:46`, `:47`, text in `X/xe_device_sysfs.c` | `10000`, `30000`, "Zero means retry indefinitely" |
| 12 | nothing cancels these workers | search for `cancel_work` in `X/xe_pagefault.c` | no hit, so flag of fix cannot go stale that way |
| 13 | worker out of its 20 ms slice queues itself first | `X/xe_pagefault.c`, end of worker loop | `queue_work(xe->usm.pagefault_wq, w); break;` so "awake" stays true and is right |

## B. Claims about kernel's work rule

| # | claim | where | what it says |
|---|---|---|---|
| 14 | one piece of work never runs on two threads | `Documentation/core-api/workqueue.rst:772` | "the work item is guaranteed to be executed by at most one worker system-wide at any given time" |
| 15 | poke of a busy one is parked behind it | `kernel/workqueue.c:1259` to `:1270` | "defer the work to the currently executing one", then `move_linked_works(work, &collision->scheduled, nextp); return false;` |
| 16 | asking "is it busy?" is not safe | `kernel/workqueue.c:6590` | `work_busy()`: "unreliable and only useful as advisory hints or for debugging" |

## C. Claims about what engineers think (mailing list)

| # | who, when | words | link |
|---|---|---|---|
| 17 | Matthew Brost, 6 Aug 2026 | "Multiple workers can pull page faults from a single queue, eliminating any head-of-queue blocking." | [135739](https://lists.freedesktop.org/archives/intel-xe/2026-August/135739.html) |
| 18 | Maciej Patelczyk, 6 May 2026 | "a single queue had 4 workers instead of one which would be still faster than it is now" | [124738](https://lists.freedesktop.org/archives/intel-xe/2026-May/124738.html) |
| 19 | Matthew Brost, 29 Jul 2026 | "We'd also probably want to use try-locking on the VMA lock to avoid HoQ blocking." | [134936](https://lists.freedesktop.org/archives/intel-xe/2026-July/134936.html) |
| 20 | Matthew Brost, 22 Dec 2026 | "What is bad if a work item runs for 30s without yield itself" | [156299](https://lists.freedesktop.org/archives/intel-xe/2026-December/156299.html) |
| 21 | Matthew Auld, 22 Dec 2026 | "the stuck-in-a-worker is also bad. Maybe we can try to requeue the fault somehow." | [156376](https://lists.freedesktop.org/archives/intel-xe/2026-December/156376.html) |
| 22 | Matthew Brost, 25 Sep 2026 | "In the worst case, 2MB copy time (~60–140µs) × (number of pagefault threads − 1) of latency would otherwise be added to a single fault." and "Given the critical nature of fault performance" | [142448](https://lists.freedesktop.org/archives/intel-xe/2026-September/142448.html) |

Reading of 17 to 22: they care about exactly this kind of waiting, wrote 24 patches to save microseconds of it, and are talking about it this week. What nobody wrote down is who gets poked.

## D. Was it reported before?

I found no report of it. Closest mention:

> By triggering concurrent faults at distinct addresses, an unprivileged user can pin **all** xe->usm.pagefault_wq workers indefinitely, starving fault servicing for other users

sashiko-bot, 21 Dec 2026, [156246](https://lists.freedesktop.org/archives/intel-xe/2026-December/156246.html) (bold is mine).

Difference: that says every worker must be stuck. Here **one** stuck worker is enough, with others asleep.

Closest older relative, Brian Welty, 1 Nov 2023, quoted in [016795](https://lists.freedesktop.org/archives/intel-xe/2023-November/016795.html):

> we queue a work item and call queue_work(). This fails if the worker thread is already queued to run.

Difference: back then a worker served a single fault per poke, so a lost poke meant a forgotten fault. Workers now loop until queue is empty, so nothing is forgotten. Today's bug is about who gets poked.

What was searched:

| where | how much | result |
|---|---|---|
| intel-xe archive, subject lines, Feb to Dec 2026 | 43,497 mails, newest 23 Dec 07:39 UTC | nobody names it |
| full review threads of this patch, versions 4, 5, 6, 8, 9 | 119 mails, each writer's own words searched for idle, asleep, busy, wake, starve, round robin, parallel | only "wake" is about GuC firmware |
| single archive pages opened and read | about two dozen | nobody names it |
| full-text search of a list mirror | 3 searches answered | same patches and replies, nothing new |
| web searches | 25 | nothing on this bug, but they led to quotes 22 and 2023 above |

Honest gaps in this search:

- You asked for 10 searches with 10 more inside each. I did 25 web searches, not 100, and spent rest of effort inside mailing list, because web search kept returning unrelated pages.
- Version 7 of that series could not be downloaded. It was replaced by version 8 within hours.
- Sashiko's website asks robots to stay out of its review data. I sent one request before I saw that, then stopped. **Please open this by hand and look at patch 04/12:** https://sashiko.dev/#/patchset/20260723214743.1498125-1-matthew.brost%40intel.com
- Same kind of rule on mirror yhbt.net (no bulk thread files, slow pace). I saw it after downloading five threads, then stopped using it.
- Intel's internal trackers and freedesktop GitLab issues were not read.

## E. Measured claims

Real kernel (User Mode Linux) built from same tree. `xe_pagefault.c` under test is byte for byte driver's own, sha256 `3b36cbd49b7a0056661be553f18ea8f1335e84a0ae1d87ab56e9b01c8fad4033`. Stand-ins: "bring memory" (a sleep) and "answer GuC" (writes down time).

4 full runs, 2 of them from a clean tree. Smallest to largest value seen:

| test | driver as is | with fix |
|---|---|---|
| C waits beside slow A, 2 workers | 370 to 380 ms | 0.34 to 0.48 ms |
| A held for 3 s | C never answered, worker 1 asleep in 300 of 300 looks, every run | C answered, every run |
| one GPU thread, 2 to 8 workers | exactly workers minus 1 answered, then stuck, every run | 513 to 564 answered |
| 16 faults in one block, 2 / 4 / 8 workers | 322 to 326 ms for all, 1 worker serving | 182 to 184 / 101 / 61 to 62 ms |
| `parallel_pagefault_count` in that test (last 2 runs) | 0 | 14 |
| storm, 8 setups of 4096 faults | 0 lost, 0 answered again | 0 lost, 0 answered again |

5th run, with Matthew Auld's 6 pending patches applied first (`test/run-on-top-of-pending-series.txt`):

| test | his 6 patches | his 6 patches and fix |
|---|---|---|
| C waits beside slow A | 380 ms | 0.35 ms |
| A held for 3 s | C never answered | C answered |
| one GPU thread, 2 to 8 workers | workers minus 1 answered, then stuck | 541 to 567 answered |
| 16 faults in one block, 2 / 4 / 8 workers | 323 / 323 / 324 ms | 182 / 101 / 62 ms |
| storm | 0 lost | 0 lost |

Kernel lock checker was on: no complaint. Only warning in log comes from `arch/um/drivers/virtio_pcidev.c` (no PCI device there), unrelated.

## F. Model claims

`FaultWake.tla`, checked by TLC. Full output lines in `test/model-results.txt`.

| setup | variant | result |
|---|---|---|
| DriverState | as is | **broken**: a fault waits, a worker sleeps, nobody on its way |
| DriverLive | as is | **broken**: a quick fault may never be answered while a slow one lasts |
| DriverSane | as is, no slow fault | holds, so model itself is not rigged |
| TemptingFix | skip workers that look busy | **broken** |
| PokeAll2, PokeAll3 | poke everybody | holds |
| Fixed2, Fixed3 | flag, as in patch | holds |
| LoneWorker | flag, single worker | holds |

## G. Patch checks

| check | result |
|---|---|
| builds for x86, extra warnings on, warnings as errors, both versions of patch | clean |
| `checkpatch.pl --strict`, both versions | one complaint, "Missing Signed-off-by": only a human may add it |
| tag line | names commit that made workers share one queue, as kernel rules ask |
| says AI helped, says not tested on hardware | yes, both in message |

Not done: no run on Intel hardware, no Intel CI, no IGT.

## H. Photos, each checked three times

Data = every word and number against source or log. Arrows = every arrow against code path. Look = opened after drawing.

| photo | data | arrows | look |
|---|---|---|---|
| 01 logic | A, B, C as in test `default_pair_of_workers` | A to worker 0, B to worker 1, C into queue, poke to busy worker 0, none to worker 1 (claims 4, 5) | ok |
| 02 data and code | turn 2, 2 % 2 = 0. Address `0x1_0080_0000`, asid 7 from test. PENDING and RUNNING are what `work_busy()` reports. Code lines copied | purple: code to turn to worker 0. Red: `queue_work` to PENDING of worker 0. tail at C, head after C | fixed: arrows first pointed at wrong worker |
| 03 fix | code copied from patch | skip worker with awake 1, poke worker with awake 0 | ok |
| 04 trick | 1 to 7 answered then stuck, 543 / 541 / 549 with fix, from first run | big arrow points to more workers | fixed: numbers overlapped |
| 05 time | 403.9, 0.43, 380.3 and 409.6, 0.41, 0.48 ms from first run, bars drawn to scale (B and C with fix are too thin for scale) | none | ok |
| 06 busy rule | names from `workqueue.c` and `workqueue_internal.h` | `current_work` from thread to work, parked on `scheduled` of busy thread (claim 15) | fixed: call stack missed a function, and a made-up "RUNNING" field is gone |
| 07 bytes | positions confirmed by compiling and printing them | each pointer to what it points at, `private` is GuC (`X/xe_guc_pagefault.c:167`) | fixed: short names replaced by real ones, `ops` now horizontal |
| 08 one block | 16 pieces of 64K, 15 put back, 323 and 101 ms with 4 workers | top: one worker takes all. Bottom: four share | fixed: arrows spread |
| 09 sleep race | flag changes only under queue lock | C is added after flag went to 0, poke, kernel runs it again (claims 14, 15) | ok |
| 10 two programs | 10 s and 30 s (claim 11), one queue (claim 1) | poke goes to busy worker, none to sleeper | fixed: long arrow crossed a worker |
