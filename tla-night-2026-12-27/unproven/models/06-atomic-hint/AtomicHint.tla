---------------------------- MODULE AtomicHint ----------------------------
(***************************************************************************)
(* xe: one atomic-access hint, stored in 2 places, read by 3 readers.      *)
(* Source: Linux master a79543c10b20, drivers/gpu/drm/xe/.                 *)
(*                                                                         *)
(* Actors (each its own set of actions):                                   *)
(*  Madvise(v)  - xe_vm_madvise_ioctl -> madvise_atomic                    *)
(*                (xe_vm_madvise.c:129-169, zap :276-316): writes          *)
(*                vma->attr.atomic_access of VMAs in range AND             *)
(*                bo->attr.atomic_access of their BO; zaps PTEs of VMAs    *)
(*                in range only.                                           *)
(*  Rebind(v)   - VM_BIND UNMAP + MAP of same BO: new VMA gets             *)
(*                atomic_access = UNDEFINED (xe_vm.c:2952-2961); BO attr   *)
(*                untouched.                                               *)
(*  Cpu         - CPU page fault on BO mmap, xe_bo_fault_migrate           *)
(*                (xe_bo.c:2198-2214): reads BO attr (should_migrate_to_   *)
(*                smem, :2167-2177), moves BO to system memory.            *)
(*  Evict       - TTM moves BO to system memory (memory pressure).         *)
(*  Gpu(v)      - GPU atomic access through VMA v: succeeds iff PTE has    *)
(*                AE bit (driver's own assumption, xe_pt.c:733-737),       *)
(*                else raises atomic page fault.                           *)
(*  Service(v)  - xe_pagefault_handle_vma (xe_pagefault.c:148-249):        *)
(*                xe_vma_need_vram_for_atomic (xe_vm.c:4936-4961) reads    *)
(*                BO attr for BO VMAs; <0 -> NACK; 1 -> migrate to VRAM;   *)
(*                rebind PTE whose AE bit comes from VMA attr              *)
(*                (xe_pt.c:713-741, :866-870); ack -> GPU replays.         *)
(*                                                                         *)
(* Fixed setting: discrete GPU, LR fault-mode VM, BO with VRAM+SYSTEM      *)
(* placements, platform has AE PTE bit (Xe2/PVC, xe_pci.c:94,112).         *)
(* SmemAtomics = has_device_atomics_on_smem (TRUE except PVC,              *)
(* xe_pci.c:1091-1092).                                                    *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS
  Mapped0,      \* VMAs of the BO that exist at start, subset of {"A","B"}
  GpuVmas,      \* VMAs through which GPU does 1 atomic access
  AdvA, AdvB,   \* values madvise may write through VMA A / VMA B
  MaxAdvise, MaxCpu, MaxEvict, MaxRebind, MaxPress,
  Pressure,     \* FALSE: VRAM always has free space (no other BO competes)
  SmemAtomics,
  IGPU,         \* integrated GPU: BO lives in system memory only
  FixVmaAttr,   \* hypothetical fix: fault handler reads VMA attr
  AblNoBoWrite, \* ablation: madvise does not write BO attr
  AblNoZap,     \* ablation: madvise does not zap PTEs in range
  AblNoNack     \* ablation: fault handler does not NACK CPU mode

VMAs == {"A", "B"}
Vals == {"UNDEF", "DEVICE", "GLOBAL", "CPU"}
Adv(v) == IF v = "A" THEN AdvA ELSE AdvB

VARIABLES vattr, battr, place, pte, mapped, cpuMapped, gpu, seen,
          nAdv, nCpu, nEvict, nRebind, vramFull, nPress
vars == <<vattr, battr, place, pte, mapped, cpuMapped, gpu, seen,
          nAdv, nCpu, nEvict, nRebind, vramFull, nPress>>
others == <<vramFull, nPress>>

(* AE bit when VMA v is bound and BO sits in placement pl.               *)
(* xe_atomic_for_vram / xe_atomic_for_system, LR VM, multi-placement BO. *)
PteForA(a, pl) ==
  IF IGPU THEN (IF ~SmemAtomics \/ a = "CPU" THEN "noAE" ELSE "AE")
  ELSE IF pl = "VRAM"
    THEN IF a = "CPU" THEN "noAE" ELSE "AE"
    ELSE IF ~SmemAtomics \/ a = "CPU" THEN "noAE"
         ELSE IF a = "DEVICE" THEN "AE" ELSE "noAE"
PteFor(v, pl) == PteForA(vattr[v], pl)

(* xe_vma_need_vram_for_atomic for a BO VMA, atomic access, dGPU.       *)
(* "nack" = returns -EACCES, "vram" = returns 1, "stay" = returns 0.     *)
NeedVram(v) ==
  LET a == IF FixVmaAttr THEN vattr[v] ELSE battr IN
  IF IGPU THEN "stay"                        \* xe_vm.c:4941-4942
  ELSE IF a = "DEVICE" THEN (IF SmemAtomics THEN "stay" ELSE "vram")
  ELSE IF a = "CPU" THEN (IF AblNoNack THEN "vram" ELSE "nack")
  ELSE "vram"

ZapAll == [w \in VMAs |-> "none"]

Init ==
  /\ vattr = [v \in VMAs |-> "UNDEF"]
  /\ battr = "UNDEF"
  /\ place \in (IF IGPU THEN {"SMEM"} ELSE {"VRAM", "SMEM"})
  /\ pte = [v \in VMAs |-> "none"]
  /\ mapped = [v \in VMAs |-> v \in Mapped0]
  /\ cpuMapped = FALSE
  /\ gpu = [v \in VMAs |-> "idle"]
  /\ seen = [v \in VMAs |-> "UNDEF"]
  /\ nAdv = 0 /\ nCpu = 0 /\ nEvict = 0 /\ nRebind = 0
  /\ vramFull \in (IF Pressure THEN BOOLEAN ELSE {FALSE}) /\ nPress = 0

(* ---- actor: madvise ioctl, holds vm->lock for write + BO resv ---- *)
Madvise(v, val) ==
  /\ mapped[v] /\ nAdv < MaxAdvise /\ val \in Adv(v)
  /\ LET changed == vattr[v] /= val \/ (battr /= val /\ ~AblNoBoWrite) IN
     /\ vattr' = [vattr EXCEPT ![v] = val]
     /\ battr' = IF AblNoBoWrite THEN battr ELSE val
     /\ pte' = IF changed /\ ~AblNoZap THEN [pte EXCEPT ![v] = "none"] ELSE pte
     (* madvise_atomic :163-167: drop CPU mmap so next CPU access migrates *)
     /\ cpuMapped' = IF place = "VRAM" /\ ~AblNoBoWrite /\ val \in {"CPU", "GLOBAL"}
                      THEN FALSE ELSE cpuMapped
  /\ nAdv' = nAdv + 1
  /\ UNCHANGED <<place, mapped, gpu, seen, nCpu, nEvict, nRebind>> /\ UNCHANGED others

(* ---- actor: user unbinds VMA v and binds same BO again ---- *)
Rebind(v) ==
  /\ mapped[v] /\ nRebind < MaxRebind
  /\ gpu[v] \in {"idle", "ok", "nack"}
  /\ vattr' = [vattr EXCEPT ![v] = "UNDEF"]
  (* faulting VM: MAP deferred to fault handler, or IMMEDIATE flag *)
  (* (include/uapi/drm/xe_drm.h:1034-1037)                         *)
  /\ \E x \in {"none", PteForA("UNDEF", place)} : pte' = [pte EXCEPT ![v] = x]
  /\ gpu' = [gpu EXCEPT ![v] = "idle"]
  /\ nRebind' = nRebind + 1
  /\ UNCHANGED <<battr, place, mapped, cpuMapped, seen, nAdv, nCpu, nEvict>> /\ UNCHANGED others

(* ---- actor: CPU touches BO through mmap ---- *)
Cpu ==
  /\ nCpu < MaxCpu /\ ~cpuMapped
  /\ nCpu' = nCpu + 1
  /\ IF place = "VRAM" /\ battr \in {"GLOBAL", "CPU"}
       THEN /\ place' = "SMEM" /\ pte' = ZapAll
       ELSE UNCHANGED <<place, pte>>
  /\ cpuMapped' = TRUE
  /\ UNCHANGED <<vattr, battr, mapped, gpu, seen, nAdv, nEvict, nRebind>> /\ UNCHANGED others

(* ---- actor: TTM eviction to system memory ---- *)
Evict ==
  /\ nEvict < MaxEvict /\ place = "VRAM"
  /\ place' = "SMEM" /\ pte' = ZapAll /\ cpuMapped' = FALSE
  /\ nEvict' = nEvict + 1
  /\ vramFull' = Pressure          \* evictor took the space
  /\ UNCHANGED <<vattr, battr, mapped, gpu, seen, nAdv, nCpu, nRebind, nPress>>

(* ---- actor: rest of the system frees or fills VRAM ---- *)
Press ==
  /\ nPress < MaxPress /\ Pressure
  /\ vramFull' = ~vramFull /\ nPress' = nPress + 1
  /\ UNCHANGED <<vattr, battr, place, pte, mapped, cpuMapped, gpu, seen,
                 nAdv, nCpu, nEvict, nRebind>>

(* ---- actor: GPU thread doing 1 atomic access through VMA v ---- *)
GpuStart(v) ==
  /\ v \in GpuVmas /\ mapped[v] /\ gpu[v] = "idle"
  /\ gpu' = [gpu EXCEPT ![v] = "issued"]
  /\ UNCHANGED <<vattr, battr, place, pte, mapped, cpuMapped, seen,
                 nAdv, nCpu, nEvict, nRebind>> /\ UNCHANGED others

GpuAccess(v) ==
  /\ gpu[v] = "issued"
  /\ IF pte[v] = "AE"
       THEN /\ gpu' = [gpu EXCEPT ![v] = "ok"]
            /\ seen' = [seen EXCEPT ![v] = vattr[v]]
       ELSE /\ gpu' = [gpu EXCEPT ![v] = "faulted"]
            /\ UNCHANGED seen
  /\ UNCHANGED <<vattr, battr, place, pte, mapped, cpuMapped,
                 nAdv, nCpu, nEvict, nRebind>> /\ UNCHANGED others

(* ---- actor: page fault worker, holds vm->lock for read ---- *)
Service(v) ==
  /\ gpu[v] = "faulted"
  /\ LET nv == NeedVram(v) IN
     IF nv = "nack"
       THEN /\ gpu' = [gpu EXCEPT ![v] = "nack"]
            /\ seen' = [seen EXCEPT ![v] = vattr[v]]
            /\ UNCHANGED <<place, pte, cpuMapped>>
       (* "vram": xe_bo_migrate to VRAM placement, evicts others if needed.  *)
       (* "stay": xe_bo_validate with BO placement (VRAM desired, TT         *)
       (* fallback, xe_bo.c:191-200): TTM moves BO back to VRAM only if      *)
       (* VRAM has free space (ttm_bo_validate first pass does not evict,    *)
       (* second pass accepts TT fallback: ttm_bo.c:1090-1115, 519-590).     *)
       ELSE LET np == IF nv = "vram" THEN "VRAM"
                      ELSE IF place = "SMEM" /\ ~vramFull /\ ~IGPU THEN "VRAM" ELSE place
                moved == np /= place IN
            /\ place' = np
            /\ pte' = [w \in VMAs |-> IF w = v THEN PteFor(v, np)
                                      ELSE IF moved THEN "none" ELSE pte[w]]
            /\ cpuMapped' = IF moved THEN FALSE ELSE cpuMapped
            /\ gpu' = [gpu EXCEPT ![v] = "issued"]   \* ack, GPU replays
            /\ UNCHANGED seen
  /\ UNCHANGED <<vattr, battr, mapped, nAdv, nCpu, nEvict, nRebind>> /\ UNCHANGED others

Next ==
  \/ \E v \in VMAs, val \in Vals : Madvise(v, val)
  \/ \E v \in VMAs : Rebind(v) \/ GpuStart(v) \/ GpuAccess(v) \/ Service(v)
  \/ Cpu \/ Evict \/ Press

Fair == \A v \in VMAs : WF_vars(GpuStart(v)) /\ WF_vars(GpuAccess(v)) /\ WF_vars(Service(v))
Spec == Init /\ [][Next]_vars /\ Fair

TypeOK ==
  /\ vattr \in [VMAs -> Vals] /\ battr \in Vals
  /\ place \in {"VRAM", "SMEM"}
  /\ pte \in [VMAs -> {"none", "noAE", "AE"}]
  /\ gpu \in [VMAs -> {"idle", "issued", "faulted", "ok", "nack"}]

(* Promise of uAPI doc (include/uapi/drm/xe_drm.h:2186-2190, 2283-2288):   *)
(* hint is per virtual range; CPU = "no GPU atomics supported", others     *)
(* support GPU atomics. A NACK is right only under CPU hint of that VMA,   *)
(* a success only without it.                                              *)
HintHonoured ==
  \A v \in VMAs :
    /\ gpu[v] = "nack" => seen[v] = "CPU"
    /\ gpu[v] = "ok"   => seen[v] /= "CPU"

(* Each GPU atomic access ends: success or NACK (commit 293032eec4b v5:    *)
(* "NACK atomic fault with DRM_XE_ATOMIC_CPU"). No endless fault loop.     *)
Progress == \A v \in VMAs : (gpu[v] \in {"issued", "faulted"}) ~> (gpu[v] \in {"ok", "nack"})
=============================================================================
