# Intel's own repair, tested

Matthew Brost at Intel, who wrote this code, posted a repair on 22 December 2026: [drm/xe: Bind prefetched SVM ranges under the range lock](https://lists.freedesktop.org/archives/intel-xe/2026-December/156309.html). It came 3 days before my patch, for same bug. It is version 1 and not in Linux yet. They wrote that a new version follows, with another patch before it.

Words are explained in `1-BUG-AND-FIX.md`.

## Is it right?

Yes, for this bug. Their prefetch keeps `range->lock` from lookup until entries are written, range by range. In my TLA+ model that is setup `RepairKeepRange`, which holds. My patch keeps many ranges locked at a time, theirs only 1. Theirs is better.

I ran it with my test: xe's own code, pretend device, no hardware.

| Case | xe of 24 December | with their repair |
|---|---|---|
| Linux takes pages back, then page fault, while entries are ready but not written | 16 of 16 entries wrong | ok |
| same, while entries are being prepared | 1 of 16 wrong | ok |
| 3 easier cases | ok | ok |
| same range several times in 1 call | ok | ok |
| nothing waits, 4 CPUs, 90 seconds | 4 of 14900 ranges wrong | 0 of 24560 |

Control: their repair with `range->lock` given back just before entries are prepared. Then those cases fail again, 16 of 16 and 1 of 16. So this test does see a difference.

Their code writes entries at another place, so test was changed to look there as well. Changed test still finds bug in xe without repair.

## What their mail does not say

It speaks of a use after free: list of page addresses is freed while prefetch reads it. That is something which a memory checker can see.

There is another effect, which no checker sees. If fault worker has already mapped new pages, question "is range mapped?" gets a yes, and entries for old pages are written. Fault worker corrects them later, but does not tell GPU to forget copies. In test, GPU still read old data after everything was done. Silent wrong data is worth a sentence in text of a repair which goes to stable kernels.

## What was looked at and is fine

Same idea for ordinary program memory (userptr) would also go wrong if page faults ran beside such a prefetch. They do not: xe keeps VM lock for write when a userptr is prefetched (`xe_vm.c:2655`). Tested, 4 cases ok.

## Next step

Tell them. Text and steps: `AGENT-INSTRUCTIONS.txt`. A tested patch is something a maintainer can use right away.
