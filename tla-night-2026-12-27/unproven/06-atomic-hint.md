# 06 xe atomic hint kept twice: page tables read mapping copy, GPU fault handler reads buffer copy

Source: Linux master a79543c10b20 (paths under drivers/gpu/drm/xe/). Model and source only, not run on hardware. Status after hostile review 2026-12-27: UNPROVEN, do not count (compute-runtime documents and avoids it).

## Answer
- `DRM_IOCTL_XE_MADVISE` type ATOMIC writes hint into mapping (`vma->attr.atomic_access`) and into buffer (`bo->attr.atomic_access`). Page-table builder reads mapping copy (xe_pt.c:713-741); GPU fault handler reads buffer copy (xe_vm.c:4938-4939); buffer copy is never reset. A later or second mapping of same buffer, whose own hint is UNDEFINED, gets its GPU atomics failed (CPU hint left on buffer) or faulting in a loop (DEVICE hint on BMG, VRAM full).
- Proven by source reading plus TLC: 1 mapping per buffer holds; 2 mappings, or unbind and bind again, break HintHonoured; fault handler reading mapping copy holds.

## What author wanted to guarantee
Terms: VMA = driver record of 1 GPU mapping (address range in 1 VM); BO = buffer object; AE bit = atomic-enable bit in GPU page table entry (PTE); NACK = fault handler returns error, GPU gets failed fault reply.
- uAPI (include/uapi/drm/xe_drm.h:2188-2189): madvise sets "memory attributes for a virtual address range in a VM". ATOMIC values (:2283-2288): 0 UNDEFINED "Support GPU atomic operations for normal(bo) allocator", 1 DEVICE, 2 GLOBAL, 3 CPU "Support CPU atomic only, no GPU atomics supported".
- d6db171167f (2025-08-21) "svm ranges migration policy on atomic access": AE bit follows hint of this VMA (xe_pt.c:715, 727, 730).
- 293032eec4b (2025-08-21) "Update the bo_atomic_access based on user-provided input and determine the migration to smem during a CPU fault"; v5: "NACK atomic fault with DRM_XE_ATOMIC_CPU". Buffer copy exists for CPU fault on mmap, which has no VMA (`should_migrate_to_smem`, xe_bo.c:2167-2177). Same commit switched GPU fault handler from `vma->attr` to buffer copy. Field doc: "type of atomic access bo needs" (xe_bo_types.h:94).
- Hidden belief: 1 BO = 1 VMA = 1 hint. Same tree already rejects that belief for purgeable hints: per-BO holder counters across all VMAs (23fb2ea56cb, 2026-05-06). Atomic hint got no such treatment.

## Problem statement
1. VM_BIND MAP: new VMA gets `atomic_access = DRM_XE_ATOMIC_UNDEFINED` (xe_vm.c:2952-2961). Buffer copy untouched.
2. MADVISE ATOMIC on range: for each VMA in range, write VMA copy (xe_vm_madvise.c:148-153); write BO copy (:155-161); if BO in VRAM and value CPU or GLOBAL, drop CPU mmap (:163-167). Only writer of BO copy is :161.
3. VM_BIND UNMAP frees VMA; BO copy stays.
4. QUERY_MEM_RANGE_ATTRS reports VMA copy (xe_vm.c:2324).
5. GPU atomic with no PTE or PTE without AE -> page fault -> `xe_pagefault_handle_vma` -> `xe_vma_need_vram_for_atomic` (xe_pagefault.c:160) reads BO copy: 3 -> `-EACCES` -> NACK (xe_pagefault.c:160-163); 1 -> 0 on BMG (`has_device_atomics_on_smem`, xe_pci.c:1091-1092); 0 or 2 -> 1 = migrate to VRAM (xe_pagefault.c:144-145). Then PTE rebuilt with AE from VMA copy.

## Worked example
Setup: BMG (discrete). Fault-mode VM (`DRM_XE_VM_CREATE_FLAG_FAULT_MODE`). BO X = 2 MiB = 2097152 bytes, placement VRAM0 + SYSTEM. GPU address 0x40000000.

| Step | Actor | Action | VMA copy | BO copy | Result |
|---|---|---|---|---|---|
| 1 | app | VM_BIND MAP X at 0x40000000, 2097152 bytes -> VMA A | 0 | 0 | ok |
| 2 | app | MADVISE 0x40000000..0x40200000 (0x40000000 + 0x200000 = 0x40200000), ATOMIC, val 3 | A: 0 -> 3 | 0 -> 3 | A zapped, CPU mmap dropped |
| 3 | app | VM_BIND UNMAP 0x40000000 | A freed | 3 | ok |
| 4 | app | VM_BIND MAP X at 0x40000000 -> VMA B | B: 0 | 3 | ok |
| 5 | app | QUERY_MEM_RANGE_ATTRS at 0x40000000 | reports 0 | 3 | app reads "UNDEFINED" |
| 6 | GPU | atomic add at 0x40000010; no PTE yet (fault mode binds on first touch) | 0 | 3 | page fault, atomic |
| 7 | fault handler | `xe_vma_need_vram_for_atomic(B)` reads BO copy 3 | 0 | 3 | returns -13 (`-EACCES`), NACK, job fails |

Same request decided from B's own copy 0: BMG is discrete, value 0 -> return 1 -> `xe_bo_migrate` to VRAM -> PTE with AE (xe_pt.c:715: 0 is not 3) -> atomic completes.

Second effect, BMG, VRAM with 0 bytes free: hint 1 (DEVICE) through VMA A sets BO copy 1; X evicted to SYSTEM; GPU atomic through VMA B (copy 0): B's system PTE has no AE (xe_pt.c:739-740: discrete, LR, 2 placements); fault handler reads BO copy 1 -> returns 0 -> validate, not migrate; TTM keeps X in SYSTEM (no free VRAM) -> PTE again without AE -> ack -> GPU retries -> same fault. Round 1, 2, 3, ... until VRAM frees. LR jobs have no timeout (xe_guc_submit.c:2155-2158). With BO copy 0 same fault returns 1 and `xe_bo_migrate` forces room.

Other routes to 2 VMAs of 1 BO: same BO bound at 2 addresses; same BO in 2 VMs; second process importing BO by dma-buf on same device gets same BO (xe_dma_buf.c:398-401), so process 1's CPU hint fails process 2's atomics.

## What TLC says
Model `models/06-atomic-hint/AtomicHint.tla`, `sh run.sh` (about 2 min). Actors: Madvise, Bind/Rebind, Cpu (mmap fault), Evict/Press (VRAM pressure), GpuStart/GpuAccess, Service (fault handler). Invariant HintHonoured: GPU atomic outcome matches hint of VMA used. Property Progress: issued GPU access completes. PVC = no smem atomics (PVC not bound by xe at a79543c10b20, xe_pci.c:380, :542-564; PVC rows are model-only); BMG = smem atomics. Re-run 2026-12-27:

| Config | Meaning | Result | States gen/distinct |
|---|---|---|---|
| Single_PVC / _BMG | 1 VMA, all hints | hold | 8621/2578, 8913/2680 |
| TwoNoHint_* | 2 VMAs, no madvise | hold | 2481/937 |
| TwoHintAGpuA_* | 2 VMAs, hint and GPU both via A | hold | 8621/2578, 8913/2680 |
| TwoHintAGpuB_PVC / _BMG | hint via A, GPU via B | HintHonoured broken | 1213/423 each |
| Rebind_PVC / _BMG | 1 VMA at a time, CPU hint, rebind (example above) | HintHonoured broken | 1019/475, 975/458 |
| TwoHintAGpuB_Live_BMG, Rebind_Live_BMG | liveness | Progress broken | 7433/2041, 11567/4413 |
| TwoHintAGpuB_Live_PVC, Rebind_Live_PVC | liveness | hold | 6871/1804, 11353/4293 |
| Two_Inv_* / Two_Live_* | hints and GPU via both | broken | 5181-5398 / 227917-250041 |
| Fix_Two_* / Fix_Rebind_* | fault handler reads VMA copy | hold | 205859-216371, 45642-46977 |

Ablation on 1 VMA (where all holds):

| Removed | Config | Result |
|---|---|---|
| madvise writes BO copy (:161) | Abl_NoBoWrite_* | Progress broken (8717/2378) |
| madvise zaps PTEs | Abl_NoZap_* | HintHonoured broken (2438/745, 2573/771) |
| fault handler NACK for CPU | Abl_NoNack_* | Progress broken (8805/2496, 8513/2394) |
| VRAM pressure | Abl_NoPressure_Rebind_Live_BMG, _TwoHintAGpuB_Live_BMG | hold (loop needs full VRAM) |

## Already fixed or reported?
- Master a79543c10b20: readers unchanged since 293032eec4b and d6db171167f (`git log -S'attr.atomic_access'`, `--grep=atomic` since 2025-08-22). Only writer of BO copy still xe_vm_madvise.c:161.
- WebSearch titles: only v2-v5 postings of "drm/xe/bo: Update atomic_access attribute on madvise" (2025). No fix title.
- Not checked (blocked): intel-xe list, patchwork, gitlab issues.

## Fix idea and not proven
- Fix: fault handler decides from faulting VMA's copy (`Fix_*` hold); keep BO copy only for CPU fault. Or: madvise on BO VMA updates and zaps every VMA of that BO, and new VMA inherits BO copy.
- Not proven: any shipped userspace hitting it. Checked 2026-12-27: compute-runtime knows this behaviour and avoids it (see review). GPU behaviour after NACK not modelled. Cross-VM read of BO copy without BO lock (xe_pagefault.c:160) not part of this find.

## Hostile review (2026-12-27)
Verdict: **UNPROVEN, do not count** (items 4, 5). Kernel split is real, but only real userspace that sends ATOMIC madvise on BO mappings already knows it and avoids every harmful value.

1. Code, a79543c10b20, re-read: xe_vm_madvise.c:148-153 VMA copy, :155-161 BO copy (only writer), :163-167 CPU mmap drop; xe_vm.c:4938-4939 fault decision reads BO copy first; :4945-4958 DEVICE -> `!has_device_atomics_on_smem`, CPU -> -EACCES, UNDEFINED / GLOBAL -> 1; xe_pagefault.c:158-163 NACK on <0; xe_pt.c:715-741 AE from VMA copy. drm-xe-next / drm-tip not readable here.
2. Trace Rebind_BMG (6 states):

| TLC step | action | function | file:line |
|---|---|---|---|
| 2 | Madvise(A, CPU) | VMA copy 3, BO copy 3, zap | xe_vm_madvise.c:152, :161 |
| 3 | Rebind(A) | UNMAP + MAP: new VMA copy 0, BO copy stays 3 | xe_vm.c:2952-2961 |
| 4-5 | GpuStart, GpuAccess | GPU atomic, no AE PTE -> fault | xe_pt.c:739-740 |
| 6 | Service | BO copy 3 -> -EACCES -> NACK; VMA hint 0: HintHonoured false | xe_vm.c:4938-4939, :4953-4954; xe_pagefault.c:160-163 |

3. Ablation re-run 2026-12-27: all rows match (counts differ slightly with 2 workers). Fix_* hold. Extra row not in body: iGPU_Single_Live breaks Progress with 1 VMA and CPU hint (fault handler returns 0 on iGPU, xe_vm.c:4941-4942, so atomic refaults); that is a program asking GPU atomics after forbidding them, not this find.
4. Trigger: ioctl order is real, but userspace check kills it. compute-runtime (HEAD f1fc720d) sends ATOMIC madvise on BO VMAs only from `DrmMemoryManager::setAtomicAccess` (drm_memory_manager.cpp:399-425), added by fdf60562 (2026-11-18, "set atomic access attribute on KMD-migrated shared USM on xe"). Its commit text: "the KMD keeps the mode on the BO, and a VMA bound later starts with the default mode, whose page table setup matches only the global one", and it does "not put an allocation back into the reuse cache once its attribute was set, so a later allocation does not inherit the atomic mode the KMD keeps on its BO". It maps host / system to GLOBAL and everything else to UNDEFINED (drm_memory_manager.cpp:423-424). GLOBAL and UNDEFINED give same result in both readers (xe_vm.c:4955-4958; xe_pt.c:730, :739-740), so split is invisible. `setVmBoAdvise` is a no-op (ioctl_helper_xe.cpp:1000-1003). Mesa not checked (gitlab refused). Cross-process dma-buf case needs a CPU or DEVICE hint from some other userspace; none found.
5. Harm only for hand-written ioctl users. Side effect that is real: compute-runtime silently downgrades DEVICE requests to UNDEFINED because of this design; Intel userspace treats it as known KMD behaviour, so not a new find.
6. Second read: no reset of BO copy on unbind (`git log -S attr.atomic_access` since 2025-08: no change after 293032eec4b). Holds as code fact; already known upstream in userspace.
