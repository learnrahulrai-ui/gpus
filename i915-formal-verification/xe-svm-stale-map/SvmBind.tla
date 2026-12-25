-------------------------------- MODULE SvmBind --------------------------------
(*
  How xe binds shared virtual memory (SVM), and what keeps a GPU from using a
  page which Linux has already taken back.

  Source: drm-xe-next of December 2026, drivers/gpu/drm.  Every line number is
  in 2-FACT-CHECK.md.

  Three kinds of actors change the same address range:

    Linux      drm_gpusvm_notifier_invalidate() -> xe_svm_invalidate().  Runs
               when a page is taken back (unmap, migration, copy on write).  All
               of it runs with notifier_lock held for write, so it is one step.
    fault      a worker which answers a GPU page fault
               (__xe_svm_handle_pagefault()).
    prefetch   a VM_BIND ioctl which only prefetches (prefetch_ranges(), then
               vm_bind_ioctl_ops_execute()).

  A fault worker and a prefetch do the same steps:

    note     note the notifier's sequence number, mmu_interval_read_begin()
    read     find out which page is behind the address, hmm_range_fault()
    map      under notifier_lock: if the number moved, start again; else map the
             page for the GPU and write its address into range->pages
    stage    under notifier_lock: are the pages mapped?  copy the address from
             range->pages into new page table entries, xe_pt_stage_bind()
    ask      under notifier_lock: ask again, xe_pt_svm_userptr_pre_commit()
    write    write the entries into the GPU page tables
    mark     set tile_present, clear tile_invalidated, drop the locks

  Both hold vm->lock for read, so they can run at the same time.  From "stage" to
  "mark" both hold the VM's reservation lock.  The difference: a fault worker
  holds range->lock from "note" to "mark", a prefetch only from "note" to "map".

  Left out: more ranges, more tiles, the garbage collector, waiting for earlier
  GPU work, the GPU itself and its TLB.
*)
EXTENDS Naturals

CONSTANTS
  Faults, Prefetches,   \* sets of actors
  PrefetchKeepsRange,   \* does a prefetch hold range->lock until "mark"?
  SeqCheck,             \* does "map" compare the sequence number?
  Ask,                  \* what "ask" asks:  "mapped"  are the pages mapped?
                        \*                   "bit"     is tile_invalidated clear?
                        \*                   "same"    mapped, and not mapped anew
                        \*                             since "stage"?
                        \*                   "nothing"
  KeepLock,             \* is notifier_lock held from "ask" until "mark"?
  MaxPage               \* how many pages Linux may put behind the address

Workers == Faults \cup Prefetches

ASSUME /\ {PrefetchKeepsRange, SeqCheck, KeepLock} \subseteq BOOLEAN
       /\ Ask \in {"mapped", "bit", "same", "nothing"}
       /\ MaxPage \in Nat \ {0} /\ "nobody" \notin Workers

VARIABLES
  cpu,          \* number of the page which is behind the address now
  seq,          \* the notifier's sequence number
  mapped,       \* are the range's pages mapped for the GPU?  (has_dma_mapping)
  page,         \* page whose address is in range->pages
  times,        \* how often the range's pages were mapped (not in the driver)
  gpu,          \* page which the GPU page tables point at, 0 = none
  present,      \* tile_present
  invalidated,  \* tile_invalidated
  range,        \* who holds range->lock
  resv,         \* who holds the VM's reservation lock
  pc, saw, noted, staged, stagedAt,   \* per actor
  reading                             \* per actor: holds notifier_lock (read)?

shared == <<cpu, seq, mapped, page, times, gpu, present, invalidated>>
vars == <<shared, range, resv, pc, saw, noted, staged, stagedAt, reading>>

Init == /\ cpu = 1 /\ seq = 0 /\ mapped = FALSE /\ page = 0 /\ times = 0
        /\ gpu = 0 /\ present = FALSE /\ invalidated = FALSE
        /\ range = "nobody" /\ resv = "nobody"
        /\ pc = [w \in Workers |-> "note"]
        /\ saw = [w \in Workers |-> 0] /\ noted = [w \in Workers |-> 0]
        /\ staged = [w \in Workers |-> 0] /\ stagedAt = [w \in Workers |-> 0]
        /\ reading = [w \in Workers |-> FALSE]

TypeOK == /\ cpu \in 1..MaxPage /\ seq \in 0..MaxPage /\ mapped \in BOOLEAN
          /\ page \in 0..MaxPage /\ times \in Nat /\ gpu \in 0..MaxPage
          /\ present \in BOOLEAN /\ invalidated \in BOOLEAN
          /\ range \in Workers \cup {"nobody"} /\ resv \in Workers \cup {"nobody"}
          /\ pc \in [Workers -> {"note", "read", "map", "stage", "ask", "write", "mark"}]
          /\ reading \in [Workers -> BOOLEAN]

--------------------------------------------------------------------------------
(* Linux takes the page back.  Needs notifier_lock for write.  Page tables are
   zapped and tile_invalidated is set only if the range is already bound (early
   return in xe_svm_range_notifier_event_begin()).  The pages are unmapped in any
   case (xe_svm_range_notifier_event_end()). *)
LinuxTakesPageBack ==
  /\ \A w \in Workers : ~reading[w]
  /\ cpu < MaxPage
  /\ cpu' = cpu + 1 /\ seq' = seq + 1 /\ mapped' = FALSE
  /\ gpu' = IF present THEN 0 ELSE gpu
  /\ invalidated' = (present \/ invalidated)
  /\ UNCHANGED <<page, times, present, range, resv, pc, saw, noted, staged, stagedAt, reading>>

--------------------------------------------------------------------------------
Goto(w, where) == pc' = [pc EXCEPT ![w] = where]
Drop(lock, w)  == IF lock = w THEN "nobody" ELSE lock

Note(w) ==
  /\ pc[w] = "note" /\ range = "nobody" /\ range' = w
  /\ noted' = [noted EXCEPT ![w] = seq] /\ Goto(w, "read")
  /\ UNCHANGED <<shared, resv, saw, staged, stagedAt, reading>>

Read(w) ==
  /\ pc[w] = "read" /\ saw' = [saw EXCEPT ![w] = cpu] /\ Goto(w, "map")
  /\ UNCHANGED <<shared, range, resv, noted, staged, stagedAt, reading>>

Map(w) ==
  /\ pc[w] = "map"
  /\ IF SeqCheck /\ noted[w] # seq
       THEN /\ Goto(w, "note") /\ range' = Drop(range, w)
            /\ UNCHANGED <<mapped, page, times>>
       ELSE /\ Goto(w, "stage")
            /\ IF mapped THEN UNCHANGED <<mapped, page, times>>
                         ELSE mapped' = TRUE /\ page' = saw[w] /\ times' = times + 1
            /\ range' = IF w \in Prefetches /\ ~PrefetchKeepsRange
                          THEN Drop(range, w) ELSE range
  /\ UNCHANGED <<cpu, seq, gpu, present, invalidated, resv, saw, noted, staged, stagedAt, reading>>

(* Give up and start again: drop everything. *)
Again(w) == Goto(w, "note") /\ range' = Drop(range, w) /\ resv' = Drop(resv, w)

Stage(w) ==
  /\ pc[w] = "stage" /\ resv = "nobody"
  /\ IF mapped
       THEN /\ resv' = w /\ Goto(w, "ask") /\ UNCHANGED range
            /\ staged' = [staged EXCEPT ![w] = page]
            /\ stagedAt' = [stagedAt EXCEPT ![w] = times]
       ELSE Again(w) /\ UNCHANGED <<staged, stagedAt>>
  /\ UNCHANGED <<shared, saw, noted, reading>>

Yes(w) == CASE Ask = "mapped"  -> mapped
            [] Ask = "bit"     -> ~invalidated
            [] Ask = "same"    -> mapped /\ stagedAt[w] = times
            [] Ask = "nothing" -> TRUE

AskAgain(w) ==
  /\ pc[w] = "ask"
  /\ IF Yes(w) THEN /\ Goto(w, "write") /\ UNCHANGED <<range, resv>>
                    /\ reading' = [reading EXCEPT ![w] = KeepLock]
               ELSE Again(w) /\ UNCHANGED reading
  /\ UNCHANGED <<shared, saw, noted, staged, stagedAt>>

Write(w) ==
  /\ pc[w] = "write" /\ gpu' = staged[w] /\ Goto(w, "mark")
  /\ UNCHANGED <<cpu, seq, mapped, page, times, present, invalidated,
                 range, resv, saw, noted, staged, stagedAt, reading>>

Mark(w) ==
  /\ pc[w] = "mark" /\ present' = TRUE /\ invalidated' = FALSE /\ Again(w)
  /\ reading' = [reading EXCEPT ![w] = FALSE]
  /\ UNCHANGED <<cpu, seq, mapped, page, times, gpu, saw, noted, staged, stagedAt>>

Next == \/ LinuxTakesPageBack
        \/ \E w \in Workers : \/ Note(w) \/ Read(w) \/ Map(w) \/ Stage(w)
                              \/ AskAgain(w) \/ Write(w) \/ Mark(w)
Spec == Init /\ [][Next]_vars

--------------------------------------------------------------------------------
(* GPU page tables never point at a page which Linux has taken back. *)
NoStalePage == gpu = 0 \/ gpu = cpu

(* The marks never call an old mapping good (xe_vm_has_valid_gpu_mapping()). *)
MarksTellTruth == (present /\ ~invalidated) => gpu = cpu

(* Must be violated.  Shows that the model does bind, and binds again after a page
   was taken back, so "no error" does not come from a model which is stuck. *)
NeverBindsAgain == ~(present /\ ~invalidated /\ gpu = cpu /\ cpu > 2)
================================================================================
