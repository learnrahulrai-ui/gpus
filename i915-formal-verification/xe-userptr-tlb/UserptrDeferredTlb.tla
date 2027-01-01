------------------------ MODULE UserptrDeferredTlb ------------------------
(***************************************************************************)
(* xe userptr MMU-notifier invalidation in fault mode, for one userptr     *)
(* VMA that several invalidations hit at the same time (for example two    *)
(* threads calling munmap() or madvise(MADV_DONTNEED) on different pages   *)
(* of it: the interval notifier covers the whole VMA, so both reach it).   *)
(*                                                                         *)
(* Models drivers/gpu/drm/xe/xe_userptr.c at drm-xe-next 4c07419defdb,     *)
(* which contains f7093ebf612f "drm/xe/userptr: Defer Waiting for TLB      *)
(* invalidation to the second pass if possible". FIX = TRUE adds a wait    *)
(* for userptr->inval_batch in the fallback branch of                      *)
(* xe_vma_userptr_do_inval(), the change under review (v1). SKIP = TRUE    *)
(* is v2: after that wait, xe_vm_invalidate_vma() is not called at all.    *)
(*                                                                         *)
(* No bug is written into this spec. Each action copies the conditions of *)
(* one piece of C code:                                                    *)
(*                                                                         *)
(*   xe_vma_userptr_invalidate_start() + _pass1()     Start                *)
(*   xe_vma_userptr_do_inval()                        DoInval, Unmap       *)
(*   fix: xe_tlb_inval_batch_wait(&inval_batch)       WaitBatch            *)
(*   xe_vm_invalidate_vma()                           Sync, SyncWait       *)
(*   xe_vma_userptr_invalidate_finish()               Finish               *)
(*   xe_vma_userptr_complete_tlb_inval()              Complete             *)
(*   GuC answers a TLB invalidation                   TlbDone              *)
(*                                                                         *)
(* xe_pt_zap_ptes() reports work only for tiles in                         *)
(* tile_present & ~tile_invalidated, and xe_vm_invalidate_vma_submit()     *)
(* sets tile_invalidated. Both are folded into ptes: "present" until the   *)
(* first zap, "zapped" after it. A TLB invalidation is submitted only when *)
(* the zap reported work (tile_mask != 0); otherwise the batch stays empty *)
(* and waiting on it returns at once.                                      *)
(*                                                                         *)
(* tlbStale is ghost state: the GPU may still translate to the pages. It   *)
(* is TRUE while the userptr is bound and the GPU runs (fault mode has no  *)
(* preempt fences). It turns FALSE only when a TLB invalidation that was   *)
(* submitted after the zap completes. Nothing re-binds the userptr while   *)
(* an invalidation is in progress: mmu_interval_read_begin() waits for     *)
(* mn_itree_inv_end(), which runs after every finish pass.                 *)
(*                                                                         *)
(* fence waits on the VM's dma-resv (bind/unbind fences in fault mode) do  *)
(* not change any state below, so they are not modelled; Start picks       *)
(* "all signaled" or not freely.                                           *)
(***************************************************************************)
EXTENDS FiniteSets

CONSTANTS Inv,     \* concurrent invalidations reaching this userptr
          FIX,     \* TRUE: the change under review is applied
          SKIP,    \* TRUE (v2): no xe_vm_invalidate_vma() after the wait
          ONLYWAIT, \* TRUE: review proposal of 28 Dec 2026, the busy branch is only
                   \*   xe_assert(tlb_inval_submitted); wait for inval_batch
          NoOne,   \* model value: lock is free
          Batch    \* model value: TLB invalidation in userptr->inval_batch

ASSUME NoOne \notin Inv /\ Batch \notin Inv /\ FIX \in BOOLEAN
ASSUME SKIP \in BOOLEAN /\ ONLYWAIT \in BOOLEAN

VARIABLES
  lock,          \* holder of vm->svm.gpusvm.notifier_lock for write, or NoOne
  finishInuse,   \* userptr->finish_inuse
  tlbSubmitted,  \* userptr->tlb_inval_submitted
  ptes,          \* "present" or "zapped", see above
  tlbStale,      \* ghost: GPU may still translate to the pages
  inflight,      \* TLB invalidations submitted, not yet answered:
                 \*   Batch = userptr->inval_batch, t = on-stack batch of t
  mapped,        \* pages still DMA-mapped (drm_gpusvm_unmap_pages not run)
  pc,            \* per invalidation, see PCs
  deferred,      \* per invalidation: do_inval() runs with is_deferred
  assertsHold    \* ghost: every xe_assert() reached so far held

vars == <<lock, finishInuse, tlbSubmitted, ptes, tlbStale, inflight,
          mapped, pc, deferred, assertsHold>>

PCs == {"start",     \* invalidate_start not yet called
        "doinval",   \* inside xe_vma_userptr_do_inval(), lock held
        "waitbatch", \* fix only: waiting on userptr->inval_batch, lock held
        "sync",      \* about to call xe_vm_invalidate_vma(), lock held
        "syncwait",  \* xe_vm_invalidate_vma() waiting on its batch, lock held
        "unmap",     \* about to unmap pages, lock held
        "returned",  \* invalidate_start returned &userptr->finish
        "complete",  \* in xe_vma_userptr_complete_tlb_inval(), lock held
        "done"}      \* every pass returned: core lets its caller free pages

TypeOK ==
  /\ lock \in Inv \cup {NoOne}
  /\ finishInuse \in BOOLEAN /\ tlbSubmitted \in BOOLEAN
  /\ ptes \in {"present", "zapped"}
  /\ tlbStale \in BOOLEAN /\ mapped \in BOOLEAN
  /\ inflight \subseteq Inv \cup {Batch}
  /\ pc \in [Inv -> PCs] /\ deferred \in [Inv -> BOOLEAN]
  /\ assertsHold \in BOOLEAN

Init ==
  /\ lock = NoOne
  /\ finishInuse = FALSE /\ tlbSubmitted = FALSE
  /\ ptes = "present" /\ tlbStale = TRUE
  /\ inflight = {} /\ mapped = TRUE
  /\ pc = [t \in Inv |-> "start"] /\ deferred = [t \in Inv |-> FALSE]
  /\ assertsHold = TRUE

Goto(t, where) == pc' = [pc EXCEPT ![t] = where]

(* invalidate_start: down_write; pass1: "if (signaled || finish_inuse)    *)
(* return do_inval(vm, uvma, false); finish_inuse = true; return &finish" *)
Start(t) ==
  /\ pc[t] = "start" /\ lock = NoOne
  /\ \E signaled \in BOOLEAN :
       IF signaled \/ finishInuse
       THEN /\ lock' = t /\ Goto(t, "doinval")
            /\ deferred' = [deferred EXCEPT ![t] = FALSE]
            /\ UNCHANGED finishInuse
       ELSE /\ finishInuse' = TRUE /\ Goto(t, "returned")
            /\ UNCHANGED <<lock, deferred>>
  /\ UNCHANGED <<tlbSubmitted, ptes, tlbStale, inflight, mapped, assertsHold>>

(* do_inval, fault mode with initial_bind. Free finish: zap, submit into  *)
(* inval_batch without waiting, return &finish. Busy finish: fall back to *)
(* xe_vm_invalidate_vma(); with FIX, first wait on inval_batch if         *)
(* tlb_inval_submitted.                                                   *)
DoInval(t) ==
  /\ pc[t] = "doinval" /\ lock = t
  /\ IF ~finishInuse
     THEN /\ assertsHold' = (assertsHold /\ ~deferred[t] /\ ~tlbSubmitted)
          /\ finishInuse' = TRUE /\ tlbSubmitted' = TRUE
          /\ ptes' = "zapped"
          /\ inflight' = IF ptes = "present" THEN inflight \cup {Batch}
                                             ELSE inflight
          /\ lock' = NoOne /\ Goto(t, "returned")
     ELSE /\ assertsHold' = (assertsHold /\
                             (deferred[t] => ~tlbSubmitted) /\
                             (ONLYWAIT => tlbSubmitted))
          /\ Goto(t, IF ONLYWAIT \/ (FIX /\ tlbSubmitted) THEN "waitbatch" ELSE "sync")
          /\ UNCHANGED <<finishInuse, tlbSubmitted, ptes, inflight, lock>>
  /\ UNCHANGED <<tlbStale, mapped, deferred>>

(* FIX: xe_tlb_inval_batch_wait(&userptr->inval_batch); v1 then calls     *)
(* xe_vm_invalidate_vma(), v2 (SKIP) goes straight to unmapping           *)
WaitBatch(t) ==
  /\ pc[t] = "waitbatch" /\ lock = t /\ Batch \notin inflight
  /\ Goto(t, IF SKIP \/ ONLYWAIT THEN "unmap" ELSE "sync")
  /\ UNCHANGED <<lock, finishInuse, tlbSubmitted, ptes, tlbStale, inflight,
                 mapped, deferred, assertsHold>>

(* xe_vm_invalidate_vma(): zap; submit only if the zap reported work *)
Sync(t) ==
  /\ pc[t] = "sync" /\ lock = t
  /\ ptes' = "zapped"
  /\ IF ptes = "present"
     THEN inflight' = inflight \cup {t} /\ Goto(t, "syncwait")
     ELSE UNCHANGED inflight /\ Goto(t, "unmap")
  /\ UNCHANGED <<lock, finishInuse, tlbSubmitted, tlbStale, mapped,
                 deferred, assertsHold>>

SyncWait(t) ==
  /\ pc[t] = "syncwait" /\ lock = t /\ t \notin inflight
  /\ Goto(t, "unmap")
  /\ UNCHANGED <<lock, finishInuse, tlbSubmitted, ptes, tlbStale, inflight,
                 mapped, deferred, assertsHold>>

(* end of do_inval: "if (is_deferred) finish_inuse = false;"             *)
(* drm_gpusvm_unmap_pages(); return NULL; then up_write                   *)
Unmap(t) ==
  /\ pc[t] = "unmap" /\ lock = t
  /\ finishInuse' = IF deferred[t] THEN FALSE ELSE finishInuse
  /\ mapped' = FALSE /\ lock' = NoOne /\ Goto(t, "done")
  /\ UNCHANGED <<tlbSubmitted, ptes, tlbStale, inflight, deferred,
                 assertsHold>>

(* invalidate_finish: down_write; tlb_inval_submitted ? complete_tlb_inval *)
(* : do_inval(vm, uvma, true)                                             *)
Finish(t) ==
  /\ pc[t] = "returned" /\ lock = NoOne
  /\ lock' = t
  /\ IF tlbSubmitted
     THEN Goto(t, "complete") /\ UNCHANGED deferred
     ELSE Goto(t, "doinval") /\ deferred' = [deferred EXCEPT ![t] = TRUE]
  /\ UNCHANGED <<finishInuse, tlbSubmitted, ptes, tlbStale, inflight,
                 mapped, assertsHold>>

(* complete_tlb_inval: wait inval_batch; clear both flags; unmap *)
Complete(t) ==
  /\ pc[t] = "complete" /\ lock = t /\ Batch \notin inflight
  /\ assertsHold' = (assertsHold /\ finishInuse /\ tlbSubmitted)
  /\ finishInuse' = FALSE /\ tlbSubmitted' = FALSE
  /\ mapped' = FALSE /\ lock' = NoOne /\ Goto(t, "done")
  /\ UNCHANGED <<ptes, tlbStale, inflight, deferred>>

(* GuC answers a TLB invalidation that was submitted after the zap *)
TlbDone ==
  /\ \E i \in inflight : inflight' = inflight \ {i}
  /\ tlbStale' = FALSE
  /\ UNCHANGED <<lock, finishInuse, tlbSubmitted, ptes, mapped, pc,
                 deferred, assertsHold>>

AllDone == \A t \in Inv : pc[t] = "done"

Next ==
  \/ \E t \in Inv : \/ Start(t) \/ DoInval(t) \/ WaitBatch(t) \/ Sync(t)
                    \/ SyncWait(t) \/ Unmap(t) \/ Finish(t) \/ Complete(t)
  \/ TlbDone
  \/ (AllDone /\ inflight = {} /\ UNCHANGED vars)

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

-----------------------------------------------------------------------------
(* Once every pass of an invalidation has returned, the core lets its     *)
(* caller free or migrate the pages: the GPU must not reach them any more. *)
ReturnedMeansUnreachable ==
  \A t \in Inv : pc[t] = "done" => (ptes = "zapped" /\ ~tlbStale)

(* Pages are DMA-unmapped only once the GPU cannot reach them. *)
UnmappedMeansUnreachable == ~mapped => ~tlbStale

AssertsHold == assertsHold

(* Every invalidation returns, so the fix adds no deadlock. *)
AllReturn == <>AllDone
=============================================================================
