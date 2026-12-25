# Fact check

Every claim can be opened and checked by hand. Line numbers: drm-xe-next `98209c0af1b6`. `X` means `drivers/gpu/drm/xe`.

## A. Claims about driver code

| # | claim | where | what it says |
|---|---|---|---|
| 1 | on this platform GPU does not save its whole cache at end of a job while video engine is off, so driver must flush before memory goes back | `X/xe_device.c`, comment in `xe_device_is_l2_flush_optimized()` | "we now need to somehow flush non-XA before freeing system memory pages, otherwise dirty cachelines could be flushed after the free (like if Media suddenly turns on and does a full flush)" |
| 2 | platform is Nova Lake P | `X/xe_pci.c:516`, `:522` | `nvlp_desc` has `.has_page_reclaim_hw_assist = true` |
| 3 | list is started while unmap is planned | `X/xe_pt.c:2291` | `pt_op->prl = …`, inside `unbind_op_prepare()` |
| 4 | pages come from page table memory | `X/xe_pt.c:1888`, `:1821` | entry is read and handed to `add_pte_to_prl()` |
| 5 | guard knows only about empty entries | `X/xe_pt.c:1789` to `:1797` | "pte may not be written yet due to racy conditions", then `if (!pte)` |
| 6 | a placeholder entry is not zero | `X/xe_vm.c:1615`, `X/regs/xe_gtt_defs.h:37` | `pte \|= XE_PTE_NULL;`, address stays zero |
| 7 | with scratch pages, an address with nothing mapped is not zero either | `X/xe_pt.c:71` to `:79` | `if (!xe_vm_has_scratch(vm)) return 0;`, otherwise an entry with `XE_PTE_NULL` set |
| 8 | if there is a list, whole cache is not flushed | `X/xe_guc_tlb_inval.c:208` | `need_flush = !prl_sa && …` |
| 9 | driver knows about updates which did not finish | `X/xe_pt.c:2890`, `:1446` | each update puts its fence into `vm->rftree`, next update waits for fences found there |
| 10 | `vm->rftree` cannot miss one | `X/xe_pt.c:2890` to `:2893` | if fence cannot be stored, driver waits for it on spot |
| 11 | several maps and unmaps in one request are not in that tree yet, but are marked | `X/xe_pt.c:2207`, `:2608` | `vma->tile_staged` is set while map is planned and cleared after it was handed over |
| 12 | debug check fires when entry is a pointer to a table | `X/xe_pt.c:1800` | `xe_tile_assert(… level == 0 \|\| pte & (XE_PDE_PS_2M \| XE_PDPE_PS_1G))` |
| 13 | nothing else flushes before memory goes back | search for `xe_device_l2_flush` and `xe_device_td_flush` | first is called when VRAM is set up, and by display code only on chips which need workaround 16023588340. Second returns at once on this platform |

## B. What engineers wrote

| # | words | link |
|---|---|---|
| 14 | "this pte read of 0x0 is not a cleared PTE but an unwritten value to pte" | [109466](https://lists.freedesktop.org/archives/intel-xe/2026-January/109466.html) |
| 15 | "The original bind has dependecies which are unmet so the GPU job for the bind has yet to be executed and an unbind is pipelined behind that job." | [109584](https://lists.freedesktop.org/archives/intel-xe/2026-January/109584.html) |
| 16 | "IMO both are really academic cases (i.e., very unlikely to occur in real workloads, IGTs likely can hit these cases though). So maybe if a empty PTE is found, we abort the PRL walk and fall back to a full cache invalidation?" | same mail |

So a queued map was known and was meant to be handled. What nobody wrote down: "not written yet" and "empty" are different things.

**Was it reported before?** I found no report. Read: every mail about page reclaim on intel-xe and igt-dev from November 2025 to 23 December 2026. That problem is only ever discussed as "empty entry". Not read: Intel's internal trackers.

## C. Claims about programs

| # | claim | where |
|---|---|---|
| 17 | Intel's test for this feature waits for every map and unmap | igt-gpu-tools `tests/intel/xe_page_reclaim.c`, commit 1061b48: uses `xe_vm_bind_sync()` and `xe_vm_unbind_sync()`, or waits for its sync object right after each request |
| 18 | Mesa's Vulkan driver queues maps over placeholders | Mesa 26.3.2, `src/intel/vulkan/xe/anv_kmd_backend.c:222`, `src/intel/vulkan/anv_sparse.c` |
| 19 | and also keeps a permanent mapping for each buffer | same version, `src/intel/vulkan/anv_allocator.c:1767`, `:1995`, `:2087` |
| 20 | Intel's compute runtime waits after each map | compute-runtime 26.27, `shared/source/os_interface/linux/xe/ioctl_helper_xe.cpp`, `xeVmBind()`: passes a fence to be signalled, then waits for it |

## D. What was run

Kernel built from same tree as User Mode Linux with lock checking, memory checking and xe debug checks on. Driver's own code: from operations which `VM_BIND` creates, over page table planning, scheduler, dependencies and range fences, to TLB invalidation request. Stand-ins: GPU, its cache, GuC, copy engine. Page tables are real memory, read by stand-in GPU like hardware would walk them.

| check | driver as is | with fix |
|---|---|---|
| 12 fixed cases | 7 pass, 5 fail | 12 pass |
| random mixes, nothing queued | clean | clean |
| random mixes, some or most requests queued | buffers with unsaved pages, driver's own debug check fires many times | clean |
| all random runs with fix | | 21 runs of 6 setups, 19232 buffers given back, 0 with unsaved pages, no kernel warning |
| flushes which used a list | | 13507 of 20772 |
| driver's own self-tests (`xe_*` suites) | | same outcome as without fix |
| x86 build, extra warnings on, warnings as errors | | clean |
| `checkpatch.pl --strict` | | only "Missing Signed-off-by", which a human has to add |

What stand-in cache assumes, all taken from claims 1 and 8: a GPU write stays in cache until flushed; whole flush empties it; list flush empties only pages on list; anything left may be written to RAM at any later time.

## E. Not done

1. No run on a real Nova Lake P. I have none.
2. No measurement of how often a real program gets into this.
3. If an IOMMU translates GPU addresses, a late write may hit a stale or reused bus address instead of a physical page. Not checked.
