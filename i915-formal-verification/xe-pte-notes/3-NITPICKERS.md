# Objections and answers

Words, so this file stands alone:

- **Page table**: says which page of memory is behind each GPU address. A line in it is an **entry**.
- **TLB**: GPU's own store of entries which it used before. It looks there first. A **flush** makes it forget them.
- **Mapping** (VMA): driver's record of what is at a GPU address. It carries two marks: "written" (`tile_present`) and "erased" (`tile_invalidated`). Driver decides by these marks and never looks into page tables.
- **Fault mode**: address space where GPU jobs run on while driver moves memory, and where GPU asks driver to fill missing entries (**page fault**).
- **Hint**: `MADVISE` ioctl. **Eviction**: memory is short, pages of a buffer go to somebody else.
- **Bug in one line**: marks and page tables get out of step in six places. Worst: after a hint on a part of a buffer, whole buffer is marked "erased", but GPU was told to forget only that part. Eviction trusts that mark and skips flush.

Claim numbers point into `2-FACT-CHECK.md`.

## "There is no bug"

**1. GPU jobs are finished before memory is moved.**
Not in fault mode. Driver's own documentation: "dma fences are not allowed when VM is in fault mode" (`xe_vm_doc.h:316`). So eviction cannot wait for jobs. A flush is all that protects next owner of a page.

**2. Eviction flushes anyway.**
Only for what it has just erased (claims 7, 8). After a hint it finds mark "erased", erases nothing, flushes nothing. In my run: 1 flush during eviction without a hint, 0 after a hint.

**3. GPU will not keep an old entry that long.**
Nothing promises that. If it were true, no flush would be needed anywhere in this driver.

**4. Hardware rounds a flush up, so rest is covered.**
Rounded up to next power of two, yes. For a hint on 64K of a 256K buffer that is still 64K. My stand-in GPU uses same rounding as driver (section D of fact check).

**5. Mark "erased" only means that entries are gone. You read too much into it.**
Then eviction reads too much into it as well, because it skips flush by it. Driver's documentation of that mark names "TLB invalidation paths" as its writers (claim 3).

**6. Hints are for shared memory, not for buffers.**
Code handles buffers on purpose: it stores atomic mode in buffer (`xe_vm_madvise.c:161`), and erases entries of mappings with buffers. If it was not wanted, ioctl would have to refuse it.

**7. Nobody gives hints without page faults, so patch 2 is academic.**
First versions refused exactly that. Check was dropped on purpose, so that others can use it (claims 28, 29).

**8. After a hint, program has to map its buffer again.**
Interface does not say so, and ioctl reports success. After an eviction, driver brings entries back by itself. Same mechanism is used here.

**9. A hint on a sparse mapping does nothing.**
That is what was said in review too (claim 32), and it is how it should be. But a hint on a part of it cuts its record, and new record does not know that entries were written (claims 17 to 19).

**10. Nobody uses a mirror together with scratch pages.**
Then nobody is hurt by refusing it. Today it is accepted, and program gets zeros instead of its data, without any error.

**11. Real programs do none of this.**
True today for those I read (claims 36 to 38). An interface which silently damages memory is no safer because its first user is still missing.

## "Your evidence is weak"

**12. No hardware.**
Correct, and every commit message says so. All six are decisions of driver: what it marks, what it skips, when it flushes. That code ran for real. Stand-in GPU only does four simple things, listed in section D of fact check.

**13. Your stand-in GPU may be wrong.**
Patch 1 does not depend on it: driver sends no flush at all, that can be counted. Patches 2, 3, 4 and 6 show in page tables themselves: entries are missing, or old ones are still there. Patch 5: no page fault can come where an entry exists, driver's own commit says so (claim 34).

**14. Send reproducer.**
Available on request, privately. Kernel rules ask for that when AI helped to find a bug (`Documentation/process/security-bugs.rst`).

## "Your fix is wrong"

**15. Patch 1: why not cut buffer mappings at borders of a hint?**
GPUVM decided not to (claim 4), and atomic mode belongs to whole buffer anyway. It would also need page table updates for every hint.

**16. Patch 1: why not leave flush to eviction?**
Then driver needs a third mark, "erased, but GPU may still know it", and every place which reads marks has to learn it. Flushing at once keeps single meaning which everybody already relies on.

**17. Patch 1: you flush more than before.**
Only if more was erased than hinted. Range grows only to borders of mappings which were really erased.

**18. Patch 2: why use evict list, buffer was not evicted?**
That list means "bring entries of this buffer back before next job". Buffer still has its memory, so nothing is moved, only entries are written. For memory of program (userptr), driver's other list is used, as after an invalidation.

**19. Patch 2: why not write entries at once, in ioctl?**
Needs memory and locks of a full bind, and may be for nothing if another hint follows. Driver already does this work before next job.

**20. Patch 3: why is mark copied in `new_vma()`, and not next to `tile_present`?**
Buffer is not locked there any more. An eviction could mark new record first, and copying would wipe that out. Reversed order in between is safe: "erased" without "written" is never read as "valid".

**21. Patch 4 changes shared GPUVM code.**
xe is only user of this function. Texts of earlier versions said "non-GEM object VMA", merged one says "sparse VMA's". In code it never made a difference between mirror and sparse mapping.

**22. Patch 4: somebody may want settings for a part of a sparse mapping, before a buffer comes.**
Would not work today either: a new mapping starts with default settings (`xe_vm.c`, `vm_bind_ioctl_ops_parse()`, `default_attr`).

**23. Patch 5 breaks user space.**
It refuses what never worked. Prefetching works for a while, until program frees that memory. Intel's compute runtime does not use this combination (claim 37). An Intel test does, without any GPU access, and will be skipped (claim 39). If you prefer to support it: filler entries have to go for whole mirror, and removed ranges have to stay empty.

**24. Patch 6: this was fixed in 2024.**
Made rare, not fixed: a guess of 1G is taken, and a cut which fits to 1G is still skipped (claims 24, 25, 35).

**25. Patch 6 writes entries more often.**
Only if none were written. In fault mode it is still skipped, page faults do it. Except with scratch pages, where no page fault would come.

## "Your process is wrong"

**26. Six patches at once?**
They share a cause: marks and page tables out of step. Each stands on its own, except that patch 2 needs patch 1. Take any subset. If only one is wanted, it is patch 1.

**27. AI wrote this.**
AI helped with search, test, fixes and messages, and messages say so. Sign-off is a human's, who read it and answers for it.

**28. Is patch 1 a security bug?**
GPU job of one program can write into memory of another. What to call that is for human who sends it, and for maintainers, to say. It goes to public list either way: kernel rules say that a bug found with help of AI must be treated as public.
