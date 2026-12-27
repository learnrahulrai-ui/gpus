# 34 xe CPU-address mirror: merge of neighbour VMAs drops MADVISE_AUTORESET; advice of a freed malloc() buffer stays on next buffer at same address

Model and source only, Linux master a79543c10b20 (checked against Linux master only; drm-xe-next, drm-tip not readable here) and compute-runtime f1fc720dee (github, 2026-12-27). Not run on hardware.

## Answer
- When VM_BIND maps a CPU-address-mirror range, xe widens it over neighbouring mirror VMAs that hold default attributes (xe_vm.c:2550-2553, :5138-5155) and gives whole widened VMA only flags of this 1 bind (:2622-2625, :2963-2966). Neighbours lose `XE_VMA_MADV_AUTORESET`, though user never re-bound them.
- compute-runtime frees every host-USM buffer with [UNMAP, MAP CPU_ADDR_MIRROR] and no AUTORESET flag (ioctl_helper_xe.cpp:1869-1880). After 1 such free, whole 128 TiB mirror loses AUTORESET. Later zeMemAdvise on a malloc() buffer is no longer reset by munmap (xe_svm.c:369-372); next buffer at same address inherits old advice. TLC: `NoStaleAdvice` breaks in 9 states.

## What authors wanted
- 59a2d3f38ab (2025-10-15, uAPI): "make the UMD explicitly choose this behaviour". xe_drm.h:1053-1060: madvise values "are reset to the values that were present immediately after the VM_BIND. The reset GPU virtual address range is the intersection of the range bound using VM_BIND and the virtual CPU address space range unmapped."
- 0ae006dc48f (2025-11-25): MAP mirror "checks adjacent cpu_addr_mirror VMAs with default attributes and expands the mapping range ... ensures that bo_unmap operations ideally target the same area". Written for compute-runtime's BO-unmap pattern; flags not compared.
- compute-runtime comment ioctl_helper_xe.cpp:1870: "Use of MAP on unbind required for restoring the address space to the system allocator". Its belief: MAP touches only freed hole.
- Contrast: CPU mm merges 2 VMAs only if flags and mempolicy are equal (mm/vma.c:107-119).

## Problem statement
Terms: VMA = 1 GPU VA range with 1 set of flags and attributes. Mirror VMA = range whose pages follow CPU process pages, filled by GPU page faults. AUTORESET = `XE_VMA_MADV_AUTORESET` (xe_vm_types.h:54).
1. compute-runtime on BMG (`useSharedSystemUsm` true, product_helper_bmg.cpp:39-41): DRM_IOCTL_XE_VM_CREATE flags LR_MODE|FAULT_MODE (ioctl_helper_xe.cpp:1352-1355), then DRM_IOCTL_XE_VM_BIND MAP addr 0, range = CPU VA size, flags CPU_ADDR_MIRROR|MADVISE_AUTORESET (drm_neo.cpp:2132-2150, :2422-2427).
2. zeMemAllocHost: VM_BIND MAP BO inside mirror. xe REMAPs mirror; prev and next keep flags (xe_vm.c:3005).
3. zeMemFree: `changeBufferObjectBinding` builds flags only when binding (drm_neo.cpp:1896, :1909, :1939), so unbind sends VM_BIND num_binds 2: UNMAP hole, MAP hole flags CPU_ADDR_MIRROR (ioctl_helper_xe.cpp:1828, :1869-1880). xe handles op 1 then op 2 (xe_vm.c:4231-4250). For op 2 `xe_vm_find_cpu_addr_mirror_vma_range` pulls prev and next in (`is_cpu_addr_vma_with_default_attr`, :5117-5121, checks attributes, not flags). New VMA gets default attributes and op flags only (:2952-2966).
4. App: malloc, zeCommandListAppendMemAdvise SET_SYSTEM_MEMORY_PREFERRED_LOCATION (cmdlist_hw.inl:1924-1949) -> DRM_IOCTL_XE_MADVISE PREFERRED_LOC (ioctl_helper_xe.cpp:1005-1045). Split piece copies parent flags (xe_vm.c:5014-5031): no AUTORESET.
5. free() -> munmap -> MMU_NOTIFY_UNMAP queues SVM range to garbage collector (xe_svm.c:215-224, :140-155). `xe_svm_range_set_default_attr` returns at :369-372 ("Skipping madvise reset").
6. Next malloc gets same address. GPU fault runs collector (:1308), then `xe_vma_resolve_pagemap` reads stale `devmem_fd` (:1314-1315, :1776-1777): no VRAM.

## Worked example
Defaults: CPU VA size 2^47 = 140737488355328 bytes = 0x800000000000 (drm_neo.cpp:2397, :2407); BMG GPU VA 48 bits (xe_pci.c:453), 2^48 > 2^47 so mirror allowed (drm_neo.cpp:2399). DRM_XE_PREFERRED_LOC_DEFAULT_DEVICE 0, DEFAULT_SYSTEM -1 (xe_drm.h:2248-2249). Flag CPU_ADDR_MIRROR 0x20, MADVISE_AUTORESET 0x40 (xe_drm.h:1182-1183).

| step | who, call | VMAs after (start..end, AUTORESET) |
|---|---|---|
| 1 | compute-runtime VM_BIND MAP 0x0, range 0x800000000000, flags 0x60 | M 0x0..0x800000000000, 1 |
| 2 | zeMemAllocHost 2097152 bytes: VM_BIND MAP BO 0x7f0000000000, range 0x200000 | P 0x0..0x7f0000000000, 1; BO; N 0x7f0000200000..0x800000000000, 1 |
| 3 | zeMemFree: VM_BIND [UNMAP 0x7f0000000000+0x200000, MAP same, flags 0x20] | xe widens 0x7f0000000000 -> 0x0 and 0x7f0000200000 -> 0x800000000000; 1 VMA 0x0..0x800000000000, 0 |
| 4 | malloc(67108864) = 0x7e0000000000; MADVISE start 0x7e0000000000 range 0x4000000 devmem_fd -1 | A 0x7e0000000000..0x7e0004000000, 0, fd -1; rest 0 |
| 5 | GPU kernel reads 64 MiB | SVM ranges in system RAM (fits advice) |
| 6 | free(): munmap 0x7e0000000000, 67108864 bytes | collector: A has 0, skip; fd stays -1 |
| 7 | malloc(67108864) = 0x7e0000000000 again, no advice | A still fd -1 |
| 8 | GPU kernel reads new buffer | placement system RAM; expected fd 0 -> VRAM of BMG |

Same order without step 3 (or with flags 0x60 in step 3): step 6 resets A to fd 0, step 8 migrates 64 MiB to VRAM.
Cost on BMG B580 (spec-sheet numbers, not measured): 67108864 bytes / 15.75 GB/s (PCIe 4.0 x8) = 4261 us per pass; 67108864 / 456 GB/s (VRAM) = 147 us; 4261 - 147 = 4114 us lost per pass.
With zeDeviceSetMemAtomicAccessAttributeExp host atomics instead (DRM_XE_ATOMIC_CPU, ioctl_helper_xe.cpp:1469, drm_memory_manager.cpp:368-386), every GPU atomic on new buffer faults with -EACCES (xe_vm.c:4953-4954, xe_svm.c:1479-1483); fault not resolved (error path, not modelled).

## What TLC says
Model writeups/models/34-autoreset-merge/AutoresetMerge.tla. 4 slots of GPU VA (0, BO slot 1, 2, malloc slot 3). Processes: T1 compute-runtime (bind, unbind), T2 app (malloc, advise, GPU use, free, malloc, GPU use), GC worker. Kernel ioctl code inside each ioctl step (vm->lock write). Invariants: `VmaWellFormed`, `AutoresetKept` (uAPI sentence), `NoStaleAdvice` (harm).

| config | result | states |
|---|---|---|
| Source_Harm | NoStaleAdvice violated | 51 distinct, depth 9 |
| Source_Doc | AutoresetKept violated | 7 |
| Alone_NoBoFree (no zeMemFree) | holds | 28 |
| Alone_NoMerge (UMD alone, no widening) | holds | 60 |
| Alone_UmdPassesAR (widening alone, UMD sends 0x60) | holds | 45 |
| Fix_MergeChecksFlags | holds | 60 |
| Abl_Fix_NoAutoreset | violated | 33 |
| Abl_Fix_NoRemapFlags (:3005 removed) | violated | 50 |
| Abl_Fix_NoMadvFlags (:5031 removed) | violated | 35 |
| Abl_Fix_NoFlagCheck (= source) | violated | 51 |

## Already fixed or reported?
- git log -S on `xe_vm_find_cpu_addr_mirror_vma_range`, `is_cpu_addr_vma_with_default_attr`, MADVISE_AUTORESET since 2025-06: only adding commits (5b12958b1ff, 4a938d3886d, 0ae006dc48f, dd62fe512d5, 59a2d3f38ab). No fix in master.
- WebSearch titles: dri-devel series titled "Track MADVISE_AUTORESET CPU-only state in struct xe_vma with a dedicated ..." and "Reset madvise-managed VMA attributes when userspace unmaps CPU-only ..." (not merged in master; content not readable here: list mirrors forbidden). Titles point at munmap of ranges GPU never touched, not at merge; overlap not ruled out.

## Fix idea
- Kernel: in `xe_vm_find_cpu_addr_mirror_vma_range` merge only neighbours whose `gpuva.flags & XE_VMA_CREATE_MASK` and `default_pat_index` equal new op's (both callers: xe_vm.c:2551 and xe_svm.c:386; collector path also takes flags of right-most VMA only, :4995-5011).
- compute-runtime: add MADVISE_AUTORESET (`getSharedSystemBindFlags`) to hole MAP at ioctl_helper_xe.cpp:1875.
- Not proven: rate of real apps that zeMemAdvise malloc memory and also free host USM; PAT variant (same PAT in compute-runtime, no harm there).

## Hostile review (2026-12-27)
1. Code lines: quoted above at a79543c10b20; drm-xe-next / drm-tip not readable. OK.
2. Trace to code:

| TLC state | action | function | file:line |
|---|---|---|---|
| 1 | Init | mirror bind 0x60 | drm_neo.cpp:2132-2150; xe_vm.c:2622-2625 |
| 2 | T2Malloc1 | malloc | app |
| 3 | T1Bind | REMAP mirror, prev/next keep flag | xe_vm.c:2977-3047, :3005 |
| 4 | T1Unbind | widen, new VMA flags 0x20 | ioctl_helper_xe.cpp:1869-1880; xe_vm.c:2550-2553, :5138-5155, :2963-2966 |
| 5 | T2Advise | madvise split, copy flags | xe_vm.c:5014-5031, :2992-2996 |
| 6 | T2Gpu1 | SVM fault | xe_svm.c:1300-1317 |
| 7 | T2Free1 | munmap -> collector queue | xe_svm.c:215-224 |
| 8 | T2Malloc2 | malloc same address | app |
| 9 | T2Gpu2 | collector skip, read fd -1 | xe_svm.c:1308, :369-372, :1776-1777 |

3. Ablation: fix holds; removing autoreset, REMAP flag copy, madvise flag copy, or flag check each breaks; each actor alone holds. OK.
4. Trigger: real compute-runtime sequence on BMG with default settings (shared system USM on, xe_query.c:345-347, Kconfig DRM_XE_GPUSVM default y): VM_CREATE LR|FAULT; VM_BIND MAP mirror 0x60; VM_BIND MAP BO; VM_BIND [UNMAP, MAP 0x20]; MADVISE PREFERRED_LOC; munmap; GPU fault. Needs app using zeMemAdvise on malloc memory. OK.
5. Harm: buffer placed in system RAM instead of VRAM (about 4114 us lost per 64 MiB pass, spec-sheet estimate) or GPU atomics refused with stale CPU-atomic hint. Performance or error path; no silent wrong data. Medium.
6. Second read: vm->lock write held, order deterministic, no timing; both callers of widening helper read; collector restores nothing for non-AUTORESET VMA; compute-runtime never re-sends 0x60 after VM create; uAPI note xe_drm.h:1063-1066 asks for explicit reset because free() may skip munmap, here munmap does run. Weak spot: list series above may cover it.
Verdict: SOLID on mechanism and trigger; item 5 is performance (or error path), not wrong data.
