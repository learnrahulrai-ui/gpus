# Objections and answers

Words, so this file stands alone:

- **GPU cache** (PPC, L2): GPU writes land there and reach RAM later. **Unsaved** data is still only there. **Flush** pushes it out.
- **Entry**: a line of a page table. Says which page of RAM is behind a GPU address.
- **Queued map**: asked for, not run yet. Entry still shows what was there before.
- **List** (page reclaim list): pages which GuC, GPU's small helper processor, has to flush when memory is unmapped. Made while unmap is planned.
- **Placeholder**: a map with no buffer behind it (NULL mapping).
- **Bug in one line**: driver takes a not yet written entry for an empty one, so list can name old pages, and unsaved data of really unmapped pages stays in GPU cache after their memory was given back.

Claim numbers point into `2-FACT-CHECK.md`.

## "There is no bug"

**1. We already handle entries which are not written yet.**
Only if they read as zero (claim 5). They read as zero only if nothing was mapped there before. Otherwise entry still names an older buffer, a placeholder or scratch (claims 6, 7).

**2. This is an academic case.**
Same words were used when guard was added (claim 16), and guard was added anyway, for this same race. It just does not catch it. Interface allows it: map with an in-fence, then unmap without waiting.

**3. Unmap waits for that map, so order is right.**
Order of page table updates is right. List is not: it was made earlier, while unmap was planned, and nobody makes it again.

**4. Somebody flushes later anyway.**
On chips which flush whole cache after each job, yes. This feature exists because this platform does not (claims 1, 8, 13).

**5. Real programs do not do this.**
True for those I read. Mesa's Vulkan driver keeps an extra mapping for each buffer, and its removal flushes right pages (claims 18, 19). Compute runtime waits after each map (claim 20). Neither does so for this reason, so nothing keeps it that way.

**6. Why did our test not find it?**
It waits after every map (claim 17). Model shows same thing: with nothing waiting, driver is right (`DriverNothingWaits`).

## "Your evidence is weak"

**7. No hardware.**
Correct, and commit message says so. Bug is in which pages driver puts on its list. That part is driver's own code, run for real. Stand-ins only play cache and GuC, with rules taken from driver's own comments.

**8. Show me on hardware without your test.**
Turn on `CONFIG_DRM_XE_DEBUG_VM` and look at `PRL add entry` lines while a map is queued over another buffer: addresses belong to older buffer. For a queued 2M map over 4K pages, `CONFIG_DRM_XE_DEBUG` makes assert at `xe_pt.c:1800` fire.

**9. Send reproducer.**
Available on request, privately. Kernel rules ask for that when AI helped to find a bug (`Documentation/process/security-bugs.rst`).

## "Your fix is wrong"

**10. Why not wait for queued map?**
`VM_BIND` is asynchronous by contract. Waiting there would hold lock of whole address space for as long as some unrelated GPU job runs, and stall every other request for it.

**11. Why not make list when unmap runs?**
List is needed after page table was changed, when TLB is invalidated. Old entries can be overwritten by then. It would also have to happen where driver must not wait or allocate freely.

**12. Why not take pages from buffer instead of page table?**
Possible, and exact. But list needs page sizes as page table uses them, so it needs a new walk for every kind of memory. Fix here is small and uses fallback which driver already has. Better idea is welcome as follow-up.

**13. You flush whole cache too often now.**
Only if an update of same address range is still waiting. Then list could not be trusted anyway. Nothing waiting: list is used as before. Model checks that (`ListIsUsedWhenNothingWaits`), test counts it (13507 of 20772 flushes in random mixes, which queue on purpose).

**14. Lookup costs time.**
Same lookup is done in same ioctl a moment later, when dependencies are collected (claim 9).

**15. That tree can miss an update.**
Every update is stored there, or waited for on spot (claim 10). Updates of same request are not stored yet, so patch looks at `tile_staged` too (claim 11).

**16. Range in tree is wider than this address.**
Can be, since it covers a whole request. Result is a whole flush where a list would have done. Safe side.

**17. Zero check is not needed any more.**
It is. Entries are also zeroed directly when a buffer is moved (`xe_pt_zap_ptes()`), with nothing waiting in tree.

**18. What about SVM ranges and userptr?**
SVM ranges never use a list (`pt_op->prl = NULL` in `unbind_range_prepare()`). Userptr mappings go through patched function like any other.

## "Your process is wrong"

**19. AI wrote this.**
AI helped with search, test, fix and message, and message says so. Sign-off is a human's, who read it and answers for it.

**20. Is it a security bug?**
That is for human who sends it, and for maintainers, to say. It goes to public list either way: kernel rules say that a bug found with help of AI must be treated as public.
