-------------------------------- MODULE SvmBind --------------------------------
(*
  A slice of Intel xe's SVM (shared virtual memory) binding, drivers/gpu/drm/xe.

  Two per-tile bits decide if the GPU has a valid mapping of an address range:
    present      - BIT set once the range is bound into a tile's page tables
    invalidated  - BIT set when an MMU notifier (CPU munmap / migrate) zapped it
  A mapping counts as valid on a tile when  present AND NOT invalidated
  (xe_vm_has_valid_gpu_mapping()).

  Two concurrent paths touch these:
    BIND   (GPU page fault): collect the CPU pages at an mmu seqno, then commit:
           write the GPU PTEs and set present, clear invalidated
           (range_present_and_invalidated_tile() in xe_pt.c).
    NOTIFY (CPU unmap/migrate): zap the GPU PTEs and set invalidated, and bump
           the mmu seqno (xe_svm_range_notifier_event_begin() in xe_svm.c).

  Real code holds gpusvm.notifier_lock in WRITE across the whole commit, taken
  in xe_pt_svm_userptr_pre_commit() (which also re-checks pages_valid under it)
  and released late in xe_pt_update_ops_run().  NOTIFY also needs that lock.
  So the pages_valid re-check and the "clear invalidated" live in one lock hold,
  and no NOTIFY can slip between them.

  SafeDiscipline = TRUE  models that code.
  SafeDiscipline = FALSE models the naive version a reader might expect
  (clear invalidated without the lock spanning the re-check), to show TLC find
  the stale mapping the real discipline prevents.

  Truth we check: gpuData = the data the GPU PTEs point at; cpuData = what the
  CPU currently has there.  A mapping that reads valid must point at live data:
    NoStaleMapping == (present /\ ~invalidated) => gpuData = cpuData
*)
EXTENDS Naturals
CONSTANT SafeDiscipline

VARIABLES
  cpuData,      \* the live content of the page the CPU has mapped (a number); bumped on unmap+remap
  gpuData,      \* what the GPU page tables were last pointed at
  present,      \* BOOLEAN: range bound on the tile
  invalidated,  \* BOOLEAN: notifier has zapped it
  seq,          \* mmu notifier seqno
  lock,         \* "none" | "bind" | "notify" : holder of notifier_lock
  phase,        \* bind phase: "idle" | "collected"
  collectedSeq, \* seqno the in-flight bind collected pages at
  collectedData \* the cpuData the in-flight bind collected (what it will write)

vars == <<cpuData, gpuData, present, invalidated, seq, lock, phase,
          collectedSeq, collectedData>>

Init ==
  /\ cpuData = 1
  /\ gpuData = 0
  /\ present = FALSE
  /\ invalidated = FALSE
  /\ seq = 0
  /\ lock = "none"
  /\ phase = "idle"
  /\ collectedSeq = 0
  /\ collectedData = 0

(* A GPU page fault starts a bind: collect the CPU pages at the current seqno.
   Needs no lock (drm_gpusvm_range_get_pages records the seqno to re-check). *)
BindCollect ==
  /\ phase = "idle"
  /\ phase' = "collected"
  /\ collectedSeq' = seq
  /\ collectedData' = cpuData
  /\ UNCHANGED <<cpuData, gpuData, present, invalidated, seq, lock>>

(* Commit under notifier_lock.  pagesValid == the seqno has not moved since the
   collect, i.e. no notifier fired for this range in between (xe_svm_range_pages_valid).
   Real code (SafeDiscipline) re-checks it under the lock that also covers the
   clear.  The naive version clears regardless. *)
BindCommit ==
  /\ phase = "collected"
  /\ lock = "none"                 \* must acquire notifier_lock (write)
  /\ LET pagesValid == (collectedSeq = seq)
     IN  IF SafeDiscipline /\ ~pagesValid
         THEN  \* retry: drop everything, re-fault
               /\ phase' = "idle"
               /\ UNCHANGED <<cpuData, gpuData, present, invalidated, seq, lock,
                              collectedSeq, collectedData>>
         ELSE  \* write the PTEs to the data we collected, set present, clear invalidated
               /\ gpuData' = collectedData
               /\ present' = TRUE
               /\ invalidated' = FALSE
               /\ phase' = "idle"
               /\ UNCHANGED <<cpuData, seq, lock, collectedSeq, collectedData>>

(* CPU unmaps then remaps the address with new content (munmap/mmap or a
   migrate): the notifier zaps the GPU PTEs and sets invalidated, bumps the
   seqno, and the live content changes.  Under notifier_lock. *)
Notify ==
  /\ lock = "none"
  /\ cpuData' = cpuData + 1        \* address now holds different live data
  /\ seq' = seq + 1
  /\ invalidated' = IF present THEN TRUE ELSE invalidated
  /\ UNCHANGED <<gpuData, present, phase, collectedSeq, collectedData, lock>>

Next == BindCollect \/ BindCommit \/ Notify

Spec == Init /\ [][Next]_vars

(* A mapping that reads valid must point at the live CPU data. *)
NoStaleMapping == (present /\ ~invalidated) => (gpuData = cpuData)

SmallModel == seq <= 3 /\ cpuData <= 4
===============================================================================
