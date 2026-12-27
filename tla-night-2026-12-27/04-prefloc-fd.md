# 04 madvise PREFERRED_LOC: "unchanged" test compares fd number, not memory that (fd, region) names

Model and source only, Linux master a79543c10b20. Not run on hardware.

## Answer
- `madvise_preferred_mem_loc` (xe_vm_madvise.c:110-113) decides "attribute unchanged, skip" when stored `devmem_fd` number and migration policy equal new ones. Since region_instance was added (dff547e137b, Dec 2025), 1 fd number names several memories. A second madvise asking for another memory returns 0 and changes nothing; GPU faults and prefetch keep placing data in old memory.
- Proven by source and TLC (PrefLoc.tla: StoredIsAsked breaks in 3 states; 1 device with 1 region holds; no-skip ablation holds).

## Terms
- madvise: DRM_IOCTL_XE_MADVISE, sets memory attributes on a GPU address range (xe_drm.h:2188-2189).
- PREFERRED_LOC: attribute "where pages of this range should live". Arguments: `devmem_fd` (fd of an xe device file, or 0 = local VRAM of faulting tile, -1 = system memory), `region_instance` ("desired device VRAM instance of device indicated by devmem_fd", xe_drm.h:2264-2270), `migration_policy`.
- pagemap (`struct drm_pagemap`): driver object for 1 VRAM region of 1 device; SVM fault code migrates pages into it.
- CPU-address-mirror VMA: mapping where GPU uses CPU addresses and pages move on GPU fault (SVM). Only such VMAs take this attribute (:112).
- PVC: Xe GPU with 2 tiles, each with own VRAM (`max_remote_tiles = 1`, xe_pci.c:391); region_instance 1 = tile 0 VRAM, 2 = tile 1 VRAM (`tile_id = region_instance - 1`, xe_svm.c:2124).

## What author wanted to guarantee
- 002f817d61c (Aug 2025) "drm/xe/madvise: Skip vma invalidation if mem attr are unchanged": "If a VMA within ... madvise input range already has ... same memory attribute as ... requested by ... user, skip PTE zapping for that VMA". At that time `region_instance` was a must-be-zero pad, so fd number plus policy was whole attribute.
- dff547e137b (Dec 2025) "Use device file descriptors and regions to represent pagemaps": attribute became (device behind fd, region). `xe_madvise_details_init` resolves pair to a pagemap (xe_vm_madvise.c:455-473), stored as `loc->dpagemap` (:121-124). Skip test (:110-111) kept comparing fd number only. 4be5f2bc811 (1 commit earlier, same author) only renamed variables in that test.
- Readers use pagemap, not fd: fault path `xe_vma_resolve_pagemap` returns `loc->dpagemap` first (xe_svm.c:1766-1772, called :1314-1315); prefetch with CONSULT_MEM_ADVISE_PREF_LOC calls it too (xe_vm.c:2658).

## Problem statement
1. Process opens PVC render node, gets fd 5. Creates fault-mode VM and a CPU-address-mirror VMA. New VMA attribute: devmem_fd 0, policy 0, dpagemap none (xe_svm.c:348-349).
2. madvise(range, PREFERRED_LOC, devmem_fd 5, region_instance 1, policy 0). Args check passes (:366-383). `xe_madvise_details_init`: fd 5 > 0, `xe_drm_pagemap_from_fd(5, 1)` -> `xe_devmem_open` -> tile 0 VRAM pagemap; owner check passes (same device, xe_svm.c:894-895). `madvise_preferred_mem_loc`: stored fd 0 is not 5 -> store fd 5, policy 0, dpagemap = tile 0 VRAM, zap PTEs.
3. madvise(same range, devmem_fd 5, region_instance 2, policy 0). details->dpagemap = tile 1 VRAM. Test: stored fd 5 == 5 and policy 0 == 0 -> `skip_invalidation = true` (:113). dpagemap stays tile 0 VRAM. ioctl returns 0. details' reference to tile 1 pagemap dropped (:478-480).
4. GPU job on tile 1 touches range, faults; `xe_vma_resolve_pagemap` returns tile 0 VRAM; pages go to tile 0.
5. Query ioctl reports devmem_fd 5, policy 0 (xe_vm.c:2326-2328) after step 2 and after step 3 alike: user cannot see which memory is stored.

Second path, 2 GPUs with PCIe peer access (owner check allows, xe_svm.c:889-898): fd 5 opened on card A, madvise(fd 5, region 1) stores card A VRAM. Process closes fd 5, opens card B; kernel hands lowest free number, 5 again. madvise(fd 5, region 1): skipped, data keeps going to card A.

## Worked example
Range 0x7f0000000000 .. 0x7f0000200000, 2097152 bytes = 512 pages of 4096 bytes. Fault-mode VM on PVC, queue on tile 1.

| step | call | stored fd | stored pagemap | asked pagemap | skip? |
|---|---|---|---|---|---|
| 1 | VMA created | 0 | none | - | - |
| 2 | madvise(fd 5, region 1) | 0 -> 5 | none -> tile 0 VRAM | tile 0 VRAM | no (0 is not 5) |
| 3 | madvise(fd 5, region 2) | 5 -> 5 | tile 0 VRAM -> tile 0 VRAM | tile 1 VRAM | yes (5 == 5, 0 == 0) |
| 4 | tile 1 GPU fault on 512 pages | 5 | tile 0 VRAM | - | pages to tile 0 |

After step 4: 512 of 512 pages in tile 0 VRAM, 0 of 512 in tile 1 VRAM, opposite of last successful madvise. Program must pass fd 6 (a second open of same node) or go through region 1 -> -1 -> 2 to get tile 1.

## What TLC says
Model `models/04-prefloc-fd/PrefLoc.tla` (hunt-E). Actors: Files (close fd 5, reopen on another device; lowest free number), Madvise (fd 5, region r; skip test as source, or compare pagemap, or no skip), Fault (places data by stored pagemap). Invariant StoredIsAsked: after madvise returns 0, stored pagemap = pagemap its arguments name. Re-run `sh run.sh`, results.txt:

| config | setting | result | states gen / distinct |
|---|---|---|---|
| PL_OneDevOneRegion | 1 device, region 1 only | holds | 21 / 10 |
| PL_TwoRegions | 1 device, regions 1 and 2 | broken, 3 states | 10 / 8 |
| PL_FdReuse | 2 devices, fd 5 reopened | broken, 4 states | 39 / 23 |
| PL_Fix_TwoRegions | compare pagemap | holds | 56 / 20 |
| PL_Fix_FdReuse | compare pagemap | holds | 78 / 30 |
| PL_Abl_NoSkip_Both | no skip at all, both cases | holds | 198 / 68 |

Trace PL_TwoRegions: Madvise(1) stores (d1, 1); Madvise(2) asks (d1, 2), stored stays (d1, 1). Each actor alone (1 device, 1 region) holds; removing skip test removes fault, so skip test is sole cause.

## Already fixed or reported?
- a79543c10b20: `git log -G "loc->devmem_fd =="` since 2025-06 shows only 4be5f2bc811 (rename). No later change to xe_vm_madvise.c:110-111 in 23 non-merge xe_vm_madvise.c commits after dff547e137b read by title.
- WebSearch titles: madvise series 2025 ("Skip vma invalidation if mem attr are unchanged" v4-v7), dff547e137b. Nothing on region or fd reuse in skip test.
- Not checked (blocked): lore, intel-xe bodies, patchwork, drm-xe-next, drm-tip, gitlab issues.

## Fix idea and limits
- Compare `details->dpagemap == loc->dpagemap` together with fd and policy (pagemap pointer names device and region; for fd 0 and -1 both are none).
- Not proven: how many programs madvise 1 range twice with 1 fd; PVC SVM use in field; cost of tile 0 vs tile 1 placement. Narrow, 1-line fix, so close to "grep-findable"; kept because it is a decision (fd names memory) that went stale when region_instance arrived.
