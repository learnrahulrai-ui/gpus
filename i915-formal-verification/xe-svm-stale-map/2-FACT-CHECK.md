# Facts

Checked on 25 December 2026 against drm-xe-next `18907c2ba144` (24 December). Same code in Linus' tree `a79543c10b20` and in drm-tip `4b9c67380a72`, also of 24 December, and in released Linux 7.4 (there `xe_vm.c` lines 3230 and 4211, `xe_pt.c` lines 853 and 1619).

## Source, line by line

`xe_*.c` are in `drivers/gpu/drm/xe`, `drm_gpusvm.c` is in `drivers/gpu/drm`.

| Nr | Fact | Where |
|---|---|---|
| 1 | Each bind call starts with lock of whole VM held for write | `xe_vm.c:4175` |
| 2 | If it only prefetches, that lock is lowered to read | `xe_vm.c:4326` to `4328` |
| 3 | Page fault worker holds that lock for read too, so they run side by side | `xe_pagefault.c:303` |
| 4 | Prefetch looks up and maps pages under `range->lock`, and drops it when that function returns | `xe_vm.c:3298`, `3330` |
| 5 | Then it prepares entries, without `range->lock` | `xe_vm.c:4339`, `3702`; `xe_pt.c:2216`, `835` |
| 6 | Before it writes them it asks `xe_svm_range_pages_valid()` | `xe_pt.c:1619` |
| 7 | That only looks at 2 flags: does range have mapped pages at all? | `xe_svm.h:101`, `drm_gpusvm.c:1463` |
| 8 | When Linux takes a page back, all of it runs with `notifier_lock` held for write | `drm_gpusvm.c:452` |
| 9 | GPU page tables are emptied and `tile_invalidated` is set only if range is already bound | `xe_svm.c:178`, `199` |
| 10 | Pages are unmapped in any case | `xe_svm.c:220`, `drm_gpusvm.c:1291` |
| 11 | Fault worker takes `range->lock` and maps pages before it needs VM's reservation lock, which prefetch holds | `xe_svm.c:1327`, `1384`, `1420` |
| 12 | For fault worker, xe checks that `range->lock` is held when it binds | `xe_vm.c:1036` |
| 13 | Binding a range does not flush GPU's copies of old entries. A comment says why: they were already flushed when entries were emptied | `xe_pt.c:2216` to `2256`, comment at `2181` |
| 14 | Prefetch and worker hold `notifier_lock` for read from question to written entry. For write only in a debug build | `xe_pt.c:1503` to `1517`, `1660`, `2924` |
| 15 | At end, `tile_invalidated` is cleared without asking. Fine, because of question before | `xe_pt.c:2664` |
| 16 | While entries are prepared, xe reads its list of page addresses without a lock. Fault worker frees that list | `xe_pt.c:844`, lock dropped at `855`, read after that; `drm_gpusvm.c:1491`, `1324` |
| 17 | What `range->lock` is for | comment at `xe_svm.h:43` |

History: `range->lock` came with 941bcc1a4bbf, lowering of VM lock with 53e76bde11df, all on 6 August 2026 in same series. Before that a prefetch had whole VM for itself.

## Model

`SvmBind.tla`, 10 setups, output in `results.txt`, `./run.sh` repeats it. Left out: more ranges, more tiles, device memory, garbage collector, waiting for earlier GPU work, GPU's copies of entries. Up to 5 pages may come and go behind an address. `Reaches` must fail: it shows that model really binds again after a page was taken back, so "holds" is not empty.

## Runs of xe's own code

User Mode Linux with SMP, lock checker (lockdep) on, xe with a pretend device: no interrupts, no GuC, system memory only. Real code: `xe_vm_bind_ioctl()`, page fault queue and worker, `drm_gpusvm`, Linux memory management with `madvise(MADV_DONTNEED)`. Simple model: a GPU which walks page tables and keeps copies until xe asks for a flush.

**With a hook** (waits between "entries prepared" and "write"): 5 cases, table in `1-BUG-AND-FIX.md`. xe today fails 2 of 5, with repair 5 of 5 pass. In failing case:

    pages mapped: before 1, after Linux took them back 0, after fault worker 1
    page 0: program has page 0x17c7 (before: 0x7e0c7), page tables led to 0x7e0c7
    right after prefetch wrote its entries: 16 of 16 lead to a page the program no longer has
    page 0, after all is done: program wrote 0x2000, GPU reads 0x1000 (from TLB)

Case "Linux takes pages back" without a page fault gives -61 (ENODATA) inside and writes nothing: xe's own question works as long as nobody maps again.

**Without a waiting hook.** Program drops a buffer and prefetches it again, changes memory here and there, and a free GPU thread reads each place right after. After each prefetch, still under its locks, entries just written are compared with xe's own list of pages for that range.

| Driver | ranges in buffer | seconds | updates written | ranges looked at | wrong |
|---|---|---|---|---|---|
| xe today | 96 | 25 | 52 | 4825 | 3 ranges, 48 pages, seen at update 14 |
| xe today | 96 | 90 | 163 | 14900 | 4 ranges, 64 pages, seen at update 5 |
| xe today | 64 | 60 | 182 | 10939 | 2 ranges, 32 pages, seen at update 12 |
| with repair | 96 | 25 | 47 | 4351 | 0 |
| with repair | 96 | 90 | 148 | 13496 | 0 |
| with repair | 64 | 60 | 202 | 12251 | 0 |

**More checks of repair.** Same range asked for 3 times within 1 call: works, all locks are given back. My older random tests of shared memory, prefetch and hints give same result with and without it.

Lock checker reported nothing about xe. In each free run, with and without repair, it reported User Mode Linux itself (`flush_tlb_mm()` walks memory areas without a lock).

Early tries of this free run found nothing: with 1 CPU, and with a GPU which touched random places. In those all pretend GPU threads were stuck behind that same prefetch.

## Repair

68 lines, 2 files. Applies to `18907c2ba144`. `checkpatch.pl --strict`: only "Missing Signed-off-by", which a human adds. Built for x86 with `W=1` and warnings as errors: no warning

Can holding many `range->lock`s end in a deadlock? Everybody else holds 1 at a time and never waits for another while holding it, and there is only 1 prefetch per VM at a time (facts 1 and 2). Order is as documented: before VM's reservation lock.

## Known already?

**Yes. Correction of 25 December, evening:** [drm/xe: Bind prefetched SVM ranges under the range lock](https://lists.freedesktop.org/archives/intel-xe/2026-December/156309.html), Matthew Brost, 22 December 2026, 02:08 UTC. Same cause, same `Fixes:` commit (53e76bde11df), plus 65d3bfa42c14. Not merged on 25 December (newest commit of drm-xe-next is still `18907c2ba144`). My search before had missed it: I believed that list archive cannot be read by programs, and did not try again. It can. `tools/patch-mail/known.py` does that search now. Older search:


- Git history of drm-xe-next since 6 August searched for later changes at this place: none.
- Web search and parts of review threads (versions 4, 6, 8, 9 of that series, on a mirror; list archive itself blocks programs): nobody mentions it in what I could read. I could not read all of it. Look at https://lore.kernel.org/intel-xe/ before sending.

## Not done

- Not run on a real GPU.
- Device memory not tested, only system memory. Same code decides there, so I expect same result.
- Speed of a prefetch with this repair was not measured. Page faults on ranges of a running prefetch now wait until its entries are written.
- Test is not in this repository. Kernel rules (`Documentation/process/security-bugs.rst`) ask to keep it private and to say that it exists.

## My mistakes of 24 December

My page of that day said "current xe is correct here". Wrong, and its reasons were wrong too:

- It said that prefetch and worker hold `notifier_lock` for write. For read (fact 14).
- It said that a sequence number is compared before entries are written. No: 2 flags are (fact 7). Sequence number is compared earlier, right after lookup (`drm_gpusvm.c:1878`).
- Its model had a variable for that lock which never changed. So it proved nothing about any lock.
- It did not look at prefetch at all.
