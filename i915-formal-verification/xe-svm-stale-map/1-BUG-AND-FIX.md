# Prefetch writes old pages into GPU page tables

**State on 25 December 2026: known at Intel.** Matthew Brost, who wrote this code, posted a [repair](https://lists.freedesktop.org/archives/intel-xe/2026-December/156309.html) on 22 December. I found same bug on 24 and 25 December without knowing that mail. **Do not send patch of this folder.** Useful now: `4-TEST-OF-INTELS-REPAIR.md`, a test of their repair, and `AGENT-INSTRUCTIONS.txt`, how to tell them.

Not run on Intel hardware. Found with a TLA+ model, then confirmed by running xe's own code for a pretend device. Found and written with help of an AI coding assistant.

In released Linux 7.4, in Linus' tree, drm-tip and drm-xe-next of 24 December 2026.

## Words

- **Page**: a small piece of memory behind an address. Linux may take it back at any time and put another page there: after `madvise`, after a fork, when it moves memory around.
- **GPU page tables**: where a GPU looks up which page is behind an address.
- **Shared virtual memory (SVM)**: CPU code and GPU code of a program use same addresses. Driver xe keeps GPU page tables in step with Linux.
- **Range**: a run of such addresses which xe handles as a unit.
- **Page fault**: GPU finds nothing in its page tables and asks xe. A worker in xe looks up which page is there and fills page tables.
- **Prefetch**: program asks xe to fill page tables ahead of time.
- **Mapped**: xe has prepared pages of a range for its GPU. When Linux takes a page back, xe marks that range "not mapped".
- **`range->lock`**: a lock on a range. Who holds it works alone on that range.

## What goes wrong, with numbers

Page 1 is behind an address. Prefetch and page fault worker serve that same address.

| Step | Who | What | Linux has | range is | prefetch prepared | GPU page tables |
|---|---|---|---|---|---|---|
| 1 | prefetch | looks up page, maps it, drops `range->lock` | 1 | mapped (page 1) | - | empty |
| 2 | prefetch | prepares its entry | 1 | mapped (page 1) | 1 | empty |
| 3 | Linux | takes page 1 back, puts page 2 there | 2 | not mapped | 1 | empty |
| 4 | fault worker | takes `range->lock`, looks up page, maps it | 2 | mapped (page 2) | 1 | empty |
| 5 | prefetch | asks: "is range mapped?" Answer: yes | 2 | mapped (page 2) | 1 | empty |
| 6 | prefetch | writes its entry | 2 | mapped (page 2) | 1 | **1** |

Check: Linux has page 2, GPU goes to page 1. Is 1 = 2? No. That is this bug.

Answer in step 5 is true, but it is about page 2. Prefetch wanted to know about page 1.

Fault worker writes an entry for page 2 soon after. But it does not tell GPU to forget old entries, because xe expects that an entry of a range is always removed before a new entry comes. GPU keeps copies of entries it has used, so it can stay on page 1.

What a program sees: GPU reads old numbers. What GPU writes is lost, or lands in memory which Linux has given to somebody else. No crash, no message. (If an IOMMU translates addresses for that GPU, access to page 1 fails instead, because Linux has removed it there.)

## What was in engineers' heads: 2 true beliefs which do not fit together

**Older belief.** A comment in xe, where entries are prepared (`xe_pt.c`):

> Note, when unlocking the resource cursor dma addresses may become stale, but the bind will be aborted anyway at commit time.

True when it was written. Back then a prefetch held lock of whole VM alone. Nobody else could map that range again. "Not mapped" stayed "not mapped" until prefetch asked.

**Newer belief.** Commit 53e76bde11df, 6 August 2026:

> Prefetch-only VM bind IOCTLs do not modify VMAs or use userptr pages. Downgrade vm->lock to read mode once setup is complete.

True as well. But since then page fault workers run beside a prefetch, and a worker can turn "not mapped" into "mapped" again.

`range->lock` was added in that same series for this purpose. xe's own description says that it protects "fault handler, garbage collector, and prefetch critical sections, ensuring only one thread operates on a range at a time". Fault worker holds it from lookup to written entry, and xe even checks that. Prefetch holds it only while it looks up and maps pages, and works without it when it prepares and writes entries. Nothing checks that.

## How TLA+ found it

I was repairing a mistake in my own model of 24 December. New model gives each actor exactly those locks which it holds in xe. TLC then tries every order of steps.

| Setup | Result |
|---|---|
| 2 page fault workers | holds, 36430 states |
| prefetch alone | holds, 1411 states |
| **prefetch and page fault worker, as in xe today** | **broken, path above** |
| prefetch keeps `range->lock` until entries are written | holds, 36430 states |
| prefetch asks "still same mapping?" instead of "mapped?" | holds, 62429 states |

Each part is right alone. Only together they fail. That is why tests of each part do not see it.

Model also shows what protects 2 fault workers. Take any of these away and TLC finds a path to an old page: comparing sequence number after lookup; asking again before writing; asking about "mapped" and not about `tile_invalidated`, which looks as good but stays clear before a range was bound; keeping `notifier_lock` from question to written entry.

## Confirmed with xe's own code

Linux can run as an ordinary program (User Mode Linux). There I used xe's real prefetch call, its real page fault worker and Linux' real memory code, for a pretend device with a simple model of a GPU.

**With a hook which starts other actors at right moment:**

| Case | xe today | with repair |
|---|---|---|
| prefetch alone | ok | ok |
| page fault while entries are ready but not written | ok | ok |
| Linux takes pages back at that moment | ok, xe notices | ok |
| Linux takes pages back, then page fault | **16 of 16 entries lead to old pages** | ok |
| same, but while entries are still being prepared | **1 of 16** | ok |

After everything was done: program wrote `0x2000`, GPU still read `0x1000`.

**Without any hook which waits:** see `2-FACT-CHECK.md` for all runs. Prefetch, page faults and memory changes just run side by side on 4 pretend CPUs. xe today wrote wrong entries within seconds. With repair: none.

## My repair (Intel has its own, use theirs)

Prefetch takes `range->lock` of all its ranges again before it prepares entries, and keeps them until entries are written. Fault worker already works like that. Patch: `0001-drm-xe-Hold-range-lock-of-prefetched-ranges-until-th.patch`, 68 lines.

Why not only ask a better question? Because there is another problem at same place: xe reads its list of page addresses without a lock while it prepares entries, and fault worker frees that list before it maps new pages.

## Who is hit

Chips with GPU page faults (Lunar Lake, Battlemage and newer, also Ponte Vecchio), programs which use shared memory and prefetch while GPU already works on same memory, at a moment when Linux changes pages there. Rare and silent.

Run model yourself: `./run.sh` (Java 11 or newer, about 10 seconds).
