# Fact check

Every claim can be opened and checked by hand. Line numbers: drm-xe-next `98209c0af1b6`. `X` means `drivers/gpu/drm/xe`, `D` means `drivers/gpu/drm`.

Words: a **mapping** (VMA) is driver's record of what is at a GPU address. An **entry** is a line of a page table. **TLB** is GPU's own store of entries which it used before, a **flush** makes it forget them. A **hint** is a `MADVISE` ioctl. **Fault mode** is an address space where GPU may ask driver to fill missing entries. More in `1-BUG-AND-FIX.md`, section 1.

## A. Claims about driver code

| # | claim | where | what it says |
|---|---|---|---|
| 1 | driver keeps marks "written" and "erased" for each mapping | `X/xe_vm_types.h:161`, `:149` | `tile_present`, `tile_invalidated` |
| 2 | it decides by them, without looking into page tables | `X/xe_vm.h:444`, `X/xe_pt.c:1046` | "valid" is `tile_present & ~tile_invalidated` |
| 3 | mark "erased" is documented as belonging to a flush | `X/xe_vm.h:435` | "The READ_ONCEs pair with WRITE_ONCEs in either the TLB invalidation paths (xe_vm.c, xe_svm.c) or the binding paths (xe_pt.c)." |

**Patch 1, hint on a part of a buffer**

| # | claim | where | what it says |
|---|---|---|---|
| 4 | a mapping with a buffer is never cut by a hint | `D/drm_gpuvm.c:2857` | `if (madvise && obj) continue;` |
| 5 | entries of whole mapping are erased, and it is marked | `X/xe_vm_madvise.c:301`, `:308` | `xe_pt_zap_ptes(tile, vma)`, then `tile_invalidated` is set |
| 6 | flush covers only range of ioctl | `X/xe_vm_madvise.c:329`, `:726` | `start, end` are `madvise_range.addr` and `madvise_range.addr + args->range` |
| 7 | eviction erases only what mark says is there | `X/xe_pt.c:1046`, `:1053` | nothing to erase: returns false |
| 8 | and flushes only what it has just erased | `X/xe_vm.c:4688` to `:4696` | `tile_mask` comes from `xe_pt_zap_ptes()` |

**Patch 2, hint without page faults**

| # | claim | where | what it says |
|---|---|---|---|
| 9 | hint code puts nothing on a list | `X/xe_vm_madvise.c:276` to `:313` | erase, mark, nothing else |
| 10 | before a job, driver writes only entries of mappings on its lists | `X/xe_exec.c:115`, `X/xe_vm.c:409`, `:880` | `xe_vm_validate_rebind()`, `xe_vm_rebind()` |
| 11 | its documentation names two reasons for that, and a hint is not among them | `X/xe_exec.c:54` | "we still have to rebind userptrs in the VM that have been invalidated since the last exec, likewise we also have to rebind BOs that have been evicted by the kernel" |
| 12 | eviction does put a buffer on such a list | `X/xe_bo.c:807` | `drm_gpuvm_bo_evict(vm_bo, true);` |
| 13 | hint "purgeable" erases nothing | `X/xe_vm_madvise.c:348` | `return args->type != DRM_XE_VMA_ATTR_PURGEABLE_STATE;` |

**Patch 3, leftover of a cut mapping**

| # | claim | where | what it says |
|---|---|---|---|
| 14 | leftovers get mark "written" only | `X/xe_vm.c:2877`, `:2886` | `tile_present` is copied, `tile_invalidated` is not |
| 15 | page fault worker believes marks | `X/xe_pagefault.c:178` to `:184` | "Check if VMA is valid, opportunistic check only", then `return 0;` |

**Patch 4, hint on a part of a sparse mapping**

| # | claim | where | what it says |
|---|---|---|---|
| 16 | a sparse mapping has entries of its own | `X/xe_vm.c:1613` to `:1615` | `if (unlikely(xe_vma_is_null(vma) \|\| …)) pte \|= XE_PTE_NULL;` |
| 17 | a hint cuts every mapping which has no buffer | `D/drm_gpuvm.c:2857`, `X/xe_vm.c:5034` | only question asked is `obj` |
| 18 | part of hint gets a new record, and only settings are copied into it | `X/xe_vm.c:5132` | `xe_vma_mem_attr_copy(&vma->attr, &tmp_attr);` |
| 19 | unmap removes entries only if mark says "written" | `X/xe_pt.c:2269` | `if (!((vma->tile_present \| vma->tile_staged) & BIT(tile->id))) return 0;` |

**Patch 5, mirror with scratch pages**

| # | claim | where | what it says |
|---|---|---|---|
| 20 | page faults and scratch pages together are allowed on some chips | `X/xe_vm.c:2235`, `X/xe_pci.c:421`, `:448`, `:467` | `needs_scratch`: Lunar Lake, Battlemage, Panther Lake |
| 21 | filler entries must be removed when something is mapped | `X/xe_vm.c:2511`, `:2643` | `invalidate_on_bind = __xe_vm_needs_clear_scratch_pages(vm, flags);` |
| 22 | for a mirror that step is skipped | `X/xe_pt.c:2391` to `:2395` | `(op->map.vma_flags & XE_VMA_SYSTEM_ALLOCATOR)) break;` |
| 23 | removing a range writes filler entries again | `X/xe_pt.c:2014`, `:64` | `empty = __xe_pt_empty_pte(…)`, which has `XE_PTE_NULL` set if there are scratch pages |

**Patch 6, map and cut in same request**

| # | claim | where | what it says |
|---|---|---|---|
| 24 | page size of a mapping which was never written is guessed | `X/xe_vm.c:2826` | `return SZ_1G;	/* Uninitialized, used max size */` |
| 25 | a cut which fits to it is skipped | `X/xe_vm.c:3034`, `:3064` | `IS_ALIGNED(…, xe_vma_max_pte_size(old))` |
| 26 | by then old record covers only what gets unmapped | `X/xe_vm.c:2892` | "Adjust for partial unbind after removing VMA from VM" |

## B. What engineers wrote

| # | when | words | link |
|---|---|---|---|
| 27 | 14 March 2025, first version of hints, cover letter | "invalidate existing PTEs so that the next page fault/prefetch can use the new attributes" | [073572](https://lists.freedesktop.org/archives/intel-xe/2025-March/073572.html) |
| 28 | 14 May 2025, review | "Do we want to restrict this fault mode? Maybe check with Mesa if they see any use cases." | [080878](https://lists.freedesktop.org/archives/intel-xe/2025-May/080878.html) |
| 29 | next version, and in commit ada7486c5668 | "xe_vm_in_fault_mode can't be enabled by Mesa, hence allow ioctl in non fault mode too" | [082457](https://lists.freedesktop.org/archives/intel-xe/2025-May/082457.html) |
| 30 | 30 May 2025, review | "Additionally, you don't set vma->tile_invalidated here — you'll need to do that." | [083055](https://lists.freedesktop.org/archives/intel-xe/2025-May/083055.html) |
| 31 | next version: mark is set, flush still covers range of ioctl | `vma->tile_invalidated \|= BIT(id);` | [085290](https://lists.freedesktop.org/archives/intel-xe/2025-June/085290.html) |
| 32 | 29 July 2025, review | "you can call madvise on NULL mappings but it doesn't actually do anything" | [090344](https://lists.freedesktop.org/archives/intel-xe/2025-July/090344.html) |
| 33 | commit 81d11b9d6625 | "tile_present mask needs to be updated for the newly created vma to properly reflect the state of the vma" | git |
| 34 | commit 5b658b7e89c3 | "If scratch page is not cleared, GPU access of address won't cause page fault because it always hits the existing scratch page mapping." | git |
| 35 | commit 5ad6af5c91e9 | "use the maximum page size which will ensure the previous / next REMAP operations are not incorrectly skipped" | git |

**Was it reported before?** I found no report. Searched: all mails on intel-xe from January 2025 to 23 December 2026 with "madvise" in their subject, and all of 2026 for patches to these places. Not searched: Intel's internal trackers.

Work of others in same corner, not same bugs: "Leave a remap remnant without pages invalidated on a fault-mode VM" (Baoli Zhang, Intel, December 2026, about buffers which were given up by their owner), "Decouple TLB invalidations from GT topology" (Brian Nguyen, Intel, touches lines next to patch 1, so whoever comes later has to rebase).

## C. Claims about programs

| # | claim | where |
|---|---|---|
| 36 | Intel's compute runtime gives no hints for buffers | compute-runtime 26.27.39122.14-1, `shared/source/os_interface/linux/xe/ioctl_helper_xe.cpp:941`: `setVmBoAdvise()` does nothing and returns true. `:946`: hints are given for shared memory only |
| 37 | it uses no scratch pages on Xe2 and later, also not under its debugger | `shared/source/os_interface/linux/drm_neo.cpp:1330`: `configureScratchPagePolicy()`. Product code for Xe2 and later returns true for "disable". Only a debug setting changes that |
| 38 | Mesa gives only hint "purgeable", for whole buffers | Mesa 26.3.2, `src/gallium/drivers/iris/xe/iris_kmd_backend.c:204`: `xe_bo_madvise()`. Its Vulkan driver gives none |
| 39 | an Intel test uses mirror and scratch pages together, GPU accesses nothing there | igt-gpu-tools 366c264, `tests/intel/xe_vm.c:327`: `single-op-map-mirror-over-bound`. With patch 5 it is skipped (`igt_require_f` at `:442`) |

## D. What was run

Kernel built from same tree as User Mode Linux, with lock checking, memory checking and xe debug checks on. Driver's own code: `VM_BIND` and `MADVISE` ioctls, records, page table updates, page fault worker, eviction by shrinker, SVM. Page tables are real memory.

Stand-in GPU, all it does:
1. Looks into its TLB. If it has an entry, it uses that and looks no further.
2. Otherwise walks page tables in memory, and keeps what it found.
3. Empty entry in fault mode: hands a page fault to driver's worker and tries again. Without fault mode: access fails.
4. Forgets only what a flush of driver covers, after same rounding which driver does for real hardware (`X/xe_guc_tlb_inval.c`, `normalize_invalidation_range()`).

| check | driver as is | with all patches |
|---|---|---|
| fixed cases, by patch | every group for patches 1 to 6 has failing cases | all pass |
| each patch alone | | repairs its own group, no other. Patch 2 needs patch 1 |
| random life of an address space, 20 kinds, 8 seeds, 300 steps | not clean | clean |
| shared memory with "forget hints when memory is unmapped", as Intel's compute runtime uses it, 4 seeds | | clean, together with a pending fix of Intel for a known lifetime bug |
| x86 build, extra warnings on, warnings as errors, after each patch | | clean |
| `checkpatch.pl --strict`, each patch | | only "Missing Signed-off-by", which a human has to add |
| model, 11 setups | broken without each patch | holds |

Numbers for first group (hint, eviction, GPU writes): 64K of 256K hinted: 48 old entries used, 48 pages of somebody else damaged, 48 of 64 writes lost. 8M: 2032 old entries, 1281 pages damaged, 2032 of 2048 writes lost. 32M: 4608 old entries, 1451 pages damaged, 4608 of 8192 writes lost. Fewer pages damaged than writes lost, because not every old page had a new owner yet.

Cases which still fail with all patches: a hint about cache setting on a part of a **userptr** mapping (memory of program, mapped by pointer) returns "bad address" to program. Known, nothing gets damaged, not part of this series.

Noise from pretend device, not from these patches: driver warns that nobody holds a power management reference (`X/xe_pm.c:894`), and lock checker reports a cycle through parts which only my pretend device has.

## E. Not done

1. No run on real hardware. I have none.
2. Address spaces with preempt fences (long running jobs without page faults): patch 2 follows from reading there, it was not run.
3. Video memory, and chips with several tiles: not run. Patch 1 matters there too, because moving a buffer to video memory trusts same mark. That is from reading.
4. No measurement of how often a real program gets into any of this. Today probably never, see claims 36 to 38.
