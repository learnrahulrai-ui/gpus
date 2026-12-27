---------------------------- MODULE AutoresetMerge ----------------------------
(***************************************************************************)
(* xe CPU-address-mirror VMAs, MADVISE_AUTORESET flag, and merge of        *)
(* neighbouring default-attribute mirror VMAs on VM_BIND MAP mirror.       *)
(* Linux master a79543c10b20, compute-runtime f1fc720dee.                  *)
(*                                                                         *)
(* GPU VA is cut into 4 slots of 2 MiB: 0,1,2,3.                           *)
(*   slot 1 = host-USM BO of compute-runtime (thread T1)                   *)
(*   slot 3 = app malloc() buffer advised by zeMemAdvise (thread T2)       *)
(* Each slot carries: vid (VMA id; equal vid = same VMA), kind, ar         *)
(* (XE_VMA_MADV_AUTORESET), attr (preferred location: def / sys).          *)
(*                                                                         *)
(* Actors, each its own process:                                           *)
(*   T1  compute-runtime BO bind/unbind (drm_neo.cpp, ioctl_helper_xe.cpp) *)
(*   T2  app: malloc, zeMemAdvise, GPU use, free, malloc again, GPU use    *)
(*   GC  xe SVM garbage collector worker (xe_svm.c:405-464)                *)
(* Kernel bind/madvise code runs inside T1/T2 ioctl steps (vm->lock held  *)
(* for write, so each ioctl is 1 atomic step).                             *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS
  Merge,              \* xe_vm.c:2550-2553 extend MAP mirror range to neighbours
  MergeChecksFlags,   \* FIX: merge only neighbours with same AUTORESET flag
  UmdHoleAR,          \* compute-runtime passes MADVISE_AUTORESET on hole MAP
  RemapKeepsFlags,    \* xe_vm.c:3005 prev/next keep XE_VMA_CREATE_MASK flags
  MadvMapKeepsFlags,  \* xe_vm.c:5014-5031 advised piece keeps parent flags
  Autoreset,          \* xe_svm.c:369-372 + reset of attrs on unmap
  WithBoFree,         \* T1 frees its host-USM BO (zeMemFree)
  WithAdvise          \* T2 calls zeMemAdvise SET_SYSTEM_MEMORY_PREFERRED_LOCATION

Slots == 0..3
B == 1      \* BO slot
R == 3      \* malloc slot

VARIABLES vid, kind, ar, attr, nextId,
          t1pc, t2pc, svm, gcPending, placement2

vars == <<vid, kind, ar, attr, nextId, t1pc, t2pc, svm, gcPending, placement2>>

Min(S) == CHOOSE x \in S : \A y \in S : x <= y
Max(S) == CHOOSE x \in S : \A y \in S : x >= y

VmaOf(s) == {t \in Slots : vid[t] = vid[s]}
Lo(s) == Min(VmaOf(s))
Hi(s) == Max(VmaOf(s))
Range(a, b) == {s \in Slots : a <= s /\ s <= b}

IsDefMirror(s) == kind[s] = "mirror" /\ attr[s] = "def"

\* xe_vm_find_cpu_addr_mirror_vma_range (xe_vm.c:5138-5155),
\* is_cpu_addr_vma_with_default_attr (:5117-5121). Flags are NOT compared.
\* With fix: neighbour must also carry flag f.
MergeOK(s, f) == IsDefMirror(s) /\ (MergeChecksFlags => ar[s] = f)
ExtLo(a, f) == IF a > 0 /\ MergeOK(a - 1, f) THEN Lo(a - 1) ELSE a
ExtHi(b, f) == IF b < 3 /\ MergeOK(b + 1, f) THEN Hi(b + 1) ELSE b

\* Give every slot of set S a new VMA id (one id for all of S)
Renumber(S, id) == [s \in Slots |-> IF s \in S THEN id ELSE vid[s]]

Init ==
  \* after DRM_IOCTL_XE_VM_CREATE (LR|FAULT) and VM_BIND MAP [0,4) with
  \* CPU_ADDR_MIRROR|MADVISE_AUTORESET (drm_neo.cpp:2132-2150, :2422-2427)
  /\ vid = [s \in Slots |-> 0]
  /\ kind = [s \in Slots |-> "mirror"]
  /\ ar = [s \in Slots |-> TRUE]
  /\ attr = [s \in Slots |-> "def"]
  /\ nextId = 1
  /\ t1pc = "bindBo"
  /\ t2pc = "malloc1"
  /\ svm = FALSE
  /\ gcPending = FALSE
  /\ placement2 = "none"

(* ---------------- T1: compute-runtime host-USM BO ------------------- *)
\* VM_BIND MAP BO at slot 1: REMAP of mirror VMA (xe_vm.c:2977-3047, flags :3005)
T1Bind ==
  /\ t1pc = "bindBo"
  /\ LET old == VmaOf(B)
         prev == {s \in old : s < B}
         next == {s \in old : s > B}
         keep(s) == IF RemapKeepsFlags THEN ar[s] ELSE FALSE
     IN /\ vid' = [s \in Slots |-> IF s = B THEN nextId
                                   ELSE IF s \in prev THEN nextId + 1
                                   ELSE IF s \in next THEN nextId + 2
                                   ELSE vid[s]]
        /\ kind' = [kind EXCEPT ![B] = "bo"]
        /\ ar' = [s \in Slots |-> IF s = B THEN FALSE
                                  ELSE IF s \in old THEN keep(s) ELSE ar[s]]
  /\ nextId' = nextId + 3
  /\ t1pc' = IF WithBoFree THEN "unbindBo" ELSE "done"
  /\ UNCHANGED <<attr, t2pc, svm, gcPending, placement2>>

\* zeMemFree: VM_BIND array [UNMAP slot 1, MAP slot 1 CPU_ADDR_MIRROR]
\* flags of MAP = CPU_ADDR_MIRROR only (ioctl_helper_xe.cpp:1869-1880,
\* changeBufferObjectBinding sets flags only when bind, drm_neo.cpp:1909-1926)
\* kernel: ops created/parsed 1 by 1 (xe_vm.c:4231-4250); MAP mirror range
\* extended (xe_vm.c:2550-2553); new VMA flags = op flags only
\* (xe_vm.c:2622-2625, :2963-2966), attrs default (:2952-2961)
T1Unbind ==
  /\ t1pc = "unbindBo"
  /\ LET f == UmdHoleAR
         lo == IF Merge THEN ExtLo(B, f) ELSE B
         hi == IF Merge THEN ExtHi(B, f) ELSE B
         S == Range(lo, hi)
     IN /\ vid' = Renumber(S, nextId)
        /\ kind' = [s \in Slots |-> IF s \in S THEN "mirror" ELSE kind[s]]
        /\ ar' = [s \in Slots |-> IF s \in S THEN f ELSE ar[s]]
        /\ attr' = [s \in Slots |-> IF s \in S THEN "def" ELSE attr[s]]
  /\ nextId' = nextId + 1
  /\ t1pc' = "done"
  /\ UNCHANGED <<t2pc, svm, gcPending, placement2>>

(* ---------------- GC: xe_svm_range_set_default_attr ------------------ *)
\* xe_svm.c:359-403 for the range at slot R
GcBody(v, k, a, t, n) ==
  \* returns new <<vid, ar, attr, nextId>>
  IF ~Autoreset \/ ~a[R] THEN <<v, a, t, n>>                \* :369-372
  ELSE
    LET vma == {s \in Slots : v[s] = v[R]}
        hasDef == t[R] = "def"
        t1 == IF ~hasDef /\ vma = {R} THEN [t EXCEPT ![R] = "def"] ELSE t
        st0 == IF hasDef THEN Min(vma) ELSE R
        en0 == IF hasDef THEN Max(vma) ELSE R
        mok(s) == k[s] = "mirror" /\ t1[s] = "def" /\
                  (MergeChecksFlags => a[s] = a[R])
        lowv(s) == Min({x \in Slots : v[x] = v[s]})
        highv(s) == Max({x \in Slots : v[x] = v[s]})
        st == IF st0 > 0 /\ mok(st0 - 1) THEN lowv(st0 - 1) ELSE st0
        en == IF en0 < 3 /\ mok(en0 + 1) THEN highv(en0 + 1) ELSE en0
        S == Range(st, en)
        \* xe_vm_alloc_vma non-madvise: MAP takes flags of last
        \* UNMAP/REMAP op = VMA holding highest slot of S (xe_vm.c:4995-5011)
        lastAr == a[en]
    IN IF vma = S /\ hasDef THEN <<v, a, t1, n>>            \* :388-389
       ELSE <<[s \in Slots |-> IF s \in S THEN n ELSE v[s]],
              [s \in Slots |-> IF s \in S THEN lastAr ELSE a[s]],
              [s \in Slots |-> IF s \in S THEN "def" ELSE t1[s]],
              n + 1>>

GcStep ==
  /\ gcPending
  /\ LET r == GcBody(vid, kind, ar, attr, nextId)
     IN /\ vid' = r[1] /\ ar' = r[2] /\ attr' = r[3] /\ nextId' = r[4]
  /\ gcPending' = FALSE
  /\ UNCHANGED <<kind, t1pc, t2pc, svm, placement2>>

(* ---------------- T2: app buffer at slot R -------------------------- *)
T2Malloc1 ==
  /\ t2pc = "malloc1"
  /\ t2pc' = IF WithAdvise THEN "advise" ELSE "gpu1"
  /\ UNCHANGED <<vid, kind, ar, attr, nextId, t1pc, svm, gcPending, placement2>>

\* zeCommandListAppendMemAdvise SET_SYSTEM_MEMORY_PREFERRED_LOCATION
\* -> DRM_IOCTL_XE_MADVISE PREFERRED_LOC DEFAULT_SYSTEM (ioctl_helper_xe.cpp:1005-1045)
\* xe_vm_alloc_madvise_vma splits; piece keeps parent flags (xe_vm.c:5014-5031)
\* SVM mapping of piece zapped (xe_vm.c:2992-2996)
T2Advise ==
  /\ t2pc = "advise"
  /\ LET old == VmaOf(R)
         rest == old \ {R}
         lowp == {s \in rest : s < R}
         highp == {s \in rest : s > R}
         keepR == IF MadvMapKeepsFlags THEN ar[R] ELSE FALSE
         keepO(s) == IF RemapKeepsFlags THEN ar[s] ELSE FALSE
     IN /\ vid' = [s \in Slots |-> IF s = R THEN nextId
                                   ELSE IF s \in lowp THEN nextId + 1
                                   ELSE IF s \in highp THEN nextId + 2
                                   ELSE vid[s]]
        /\ ar' = [s \in Slots |-> IF s = R THEN keepR
                                  ELSE IF s \in rest THEN keepO(s) ELSE ar[s]]
        /\ attr' = [attr EXCEPT ![R] = "sys"]
  /\ nextId' = nextId + 3
  /\ svm' = FALSE
  /\ t2pc' = "gpu1"
  /\ UNCHANGED <<kind, t1pc, gcPending, placement2>>

\* GPU kernel touches buffer: SVM range created by page fault
T2Gpu1 ==
  /\ t2pc = "gpu1"
  /\ svm' = TRUE
  /\ t2pc' = "free1"
  /\ UNCHANGED <<vid, kind, ar, attr, nextId, t1pc, gcPending, placement2>>

\* free() -> munmap: MMU_NOTIFY_UNMAP queues range to GC (xe_svm.c:222-224)
T2Free1 ==
  /\ t2pc = "free1"
  /\ gcPending' = svm
  /\ svm' = FALSE
  /\ t2pc' = "malloc2"
  /\ UNCHANGED <<vid, kind, ar, attr, nextId, t1pc, placement2>>

\* malloc() again; mmap returns same address range (slot R)
T2Malloc2 ==
  /\ t2pc = "malloc2"
  /\ t2pc' = "gpu2"
  /\ UNCHANGED <<vid, kind, ar, attr, nextId, t1pc, svm, gcPending, placement2>>

\* GPU fault on new buffer: fault handler runs GC first (xe_svm.c:1308),
\* then reads vma->attr.preferred_loc to choose placement
T2Gpu2 ==
  /\ t2pc = "gpu2"
  /\ LET r == IF gcPending THEN GcBody(vid, kind, ar, attr, nextId)
              ELSE <<vid, ar, attr, nextId>>
     IN /\ vid' = r[1] /\ ar' = r[2] /\ attr' = r[3] /\ nextId' = r[4]
        /\ placement2' = r[3][R]
  /\ gcPending' = FALSE
  /\ svm' = TRUE
  /\ t2pc' = "done"
  /\ UNCHANGED <<kind, t1pc>>

Next == T1Bind \/ T1Unbind \/ GcStep \/
        T2Malloc1 \/ T2Advise \/ T2Gpu1 \/ T2Free1 \/ T2Malloc2 \/ T2Gpu2 \/
        (t1pc = "done" /\ t2pc = "done" /\ ~gcPending /\ UNCHANGED vars)

Spec == Init /\ [][Next]_vars

(* ---------------- Properties ---------------------------------------- *)
\* Model sanity: each VMA id covers 1 contiguous run with 1 kind/flag/attr
VmaWellFormed ==
  \A s, t \in Slots : vid[s] = vid[t] =>
      /\ kind[s] = kind[t] /\ ar[s] = ar[t] /\ attr[s] = attr[t]
      /\ \A u \in Slots : (Min({s,t}) <= u /\ u <= Max({s,t})) => vid[u] = vid[s]

\* uAPI xe_drm.h:1053-1060: reset applies to range bound with AUTORESET.
\* Slots 0, 2, 3 were bound only by the AUTORESET mirror bind; user never
\* re-bound them. They must still carry the flag.
AutoresetKept == \A s \in Slots \ {B} : kind[s] = "mirror" => ar[s]

\* Harm: buffer from 2nd malloc() was never advised; GPU must see default
NoStaleAdvice == placement2 \in {"none", "def"}
=============================================================================
