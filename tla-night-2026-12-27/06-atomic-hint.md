# 06 xe atomic hint kept twice: page tables read mapping copy, GPU fault handler reads buffer copy

Source: Linux master a79543c10b20 (paths under drivers/gpu/drm/xe/). Model and source only, not run on hardware. Status: KEPT.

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
Model `models/06-atomic-hint/AtomicHint.tla`, `sh run.sh` (about 2 min). Actors: Madvise, Bind/Rebind, Cpu (mmap fault), Evict/Press (VRAM pressure), GpuStart/GpuAccess, Service (fault handler). Invariant HintHonoured: GPU atomic outcome matches hint of VMA used. Property Progress: issued GPU access completes. PVC = no smem atomics; BMG = smem atomics. Re-run 2026-12-27:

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
- Not proven: how often userspace maps 1 BO twice or rebinds after a CPU hint (Level Zero virtual-memory map/unmap and BO caches are plausible; no userspace source checked). GPU behaviour after NACK not modelled. Cross-VM read of BO copy without BO lock (xe_pagefault.c:160) not part of this find.
