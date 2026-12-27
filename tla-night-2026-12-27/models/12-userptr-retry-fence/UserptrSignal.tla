--------------------------- MODULE UserptrSignal ---------------------------
(***************************************************************************)
(* execbuf with a userptr object and an out-syncobj (binary or timeline    *)
(* point N) vs the mmu notifier vs a waiter on that syncobj point.         *)
(* Source at a79543c10b20, drivers/gpu/drm/i915:                           *)
(*  gem/i915_gem_userptr.c:61-67   notifier only bumps the sequence        *)
(*  gem/i915_gem_userptr.c:228-306 submit_init (sequence snapshot, pin)    *)
(*  gem/i915_gem_userptr.c:308-317 submit_done: "We collided with the mmu  *)
(*                                  notifier, need to retry" -> -EAGAIN     *)
(*  gem/i915_gem_execbuffer.c:2164-2193 eb_move_to_gpu: -EAGAIN goes to    *)
(*      err_skip, i915_request_set_error_once(rq, -EAGAIN)                  *)
(*  gem/i915_gem_execbuffer.c:2437-2456 eb_submit: batch start emitted only *)
(*      if (!err) -> request carries no batch                               *)
(*  i915_request.c:542-552 fatal_error(-EAGAIN) == false: not skipped,     *)
(*      request queued and its fence signals (with error -EAGAIN)           *)
(*  gem/i915_gem_execbuffer.c:3497-3506 eb_requests_add, then              *)
(*      signal_fence_array() for EVERY err value                            *)
(*  gem/i915_gem_execbuffer.c:3037-3064 signal_fence_array: add_point /     *)
(*      replace_fence with the empty request's fence                        *)
(*  gem/i915_gem_execbuffer.c:3517-3524 sync_file out-fence: installed only *)
(*      if err == 0 (the other publication channel IS gated)                *)
(*  drm_syncobj.c:344-373 add_point wakes WAIT_FOR_SUBMIT waiters, which    *)
(*      bind to that fence (1024-1044)                                     *)
(* Userspace answer to -EAGAIN: call the same ioctl again (the kernel's     *)
(* own comment "need to retry"; libdrm drmIoctl / mesa intel_ioctl loop).   *)
(***************************************************************************)
EXTENDS Naturals, Sequences

CONSTANTS MaxTry,        \* execbuf attempts by the retry loop
          MaxInval,      \* mmu notifier invalidations (fork, migration, khugepaged ...)
          GateSignal,    \* FALSE = real code; TRUE = publish only when err == 0
          WaitLate       \* waiter starts waiting only after producer's last ioctl returned

VARIABLES mmseq, snap, err, try, ppc, rqs, queue, done, written, point,
          wpc, wfence, bad, ninval

vars == <<mmseq, snap, err, try, ppc, rqs, queue, done, written, point, wpc, wfence, bad, ninval>>

Init == /\ mmseq = 0 /\ snap = 0 /\ err = "ok" /\ try = 1 /\ ppc = "init"
        /\ rqs = [t \in 1..MaxTry |-> [batch |-> FALSE]]
        /\ queue = <<>> /\ done = {} /\ written = FALSE
        /\ point = <<>>           \* fences published at point N, newest last
        /\ wpc = "wait" /\ wfence = 0 /\ bad = FALSE /\ ninval = 0

\* ---- Producer: one execbuf attempt per pass ----
P_init == /\ ppc = "init"                        \* submit_init: mmu_interval_read_begin + pin
          \* retry: sequence changed -> slow path -> i915_gem_object_userptr_unbind
          \* (userptr.c:256 -> 218, UNBIND_ACTIVE -> i915_vma_sync) waits for the
          \* previous attempt's request, which is still active on the object
          /\ (try = 1 \/ (try - 1) \in done)
          /\ snap' = mmseq /\ err' = "ok" /\ ppc' = "build"
          /\ UNCHANGED <<mmseq, try, rqs, queue, done, written, point, wpc, wfence, bad, ninval>>
P_build == /\ ppc = "build"                      \* lock, reserve, create request, move_to_active
           /\ ppc' = "check"
           /\ UNCHANGED <<mmseq, snap, err, try, rqs, queue, done, written, point, wpc, wfence, bad, ninval>>
P_check == /\ ppc = "check"                      \* submit_done: mmu_interval_read_retry
           /\ err' = IF mmseq # snap THEN "EAGAIN" ELSE "ok"
           /\ ppc' = "submit"
           /\ UNCHANGED <<mmseq, snap, try, rqs, queue, done, written, point, wpc, wfence, bad, ninval>>
P_submit == /\ ppc = "submit"                    \* eb_submit: emit_bb_start only if !err
            /\ rqs' = IF err = "ok" THEN [rqs EXCEPT ![try].batch = TRUE] ELSE rqs
            /\ ppc' = "add"
            /\ UNCHANGED <<mmseq, snap, err, try, queue, done, written, point, wpc, wfence, bad, ninval>>
P_add == /\ ppc = "add"                          \* eb_requests_add: queued, not skipped
         /\ queue' = Append(queue, try)
         /\ ppc' = "signal"
         /\ UNCHANGED <<mmseq, snap, err, try, rqs, done, written, point, wpc, wfence, bad, ninval>>
P_signal == /\ ppc = "signal"                    \* signal_fence_array (unconditional)
            /\ point' = IF ~GateSignal \/ err = "ok" THEN Append(point, try) ELSE point
            /\ ppc' = "ret"
            /\ UNCHANGED <<mmseq, snap, err, try, rqs, queue, done, written, wpc, wfence, bad, ninval>>
P_ret == /\ ppc = "ret"                          \* ioctl returns; -EAGAIN -> same ioctl again
         /\ IF err = "EAGAIN" /\ try < MaxTry
            THEN /\ try' = try + 1 /\ ppc' = "init"
            ELSE /\ try' = try /\ ppc' = "end"
         /\ UNCHANGED <<mmseq, snap, err, rqs, queue, done, written, point, wpc, wfence, bad, ninval>>

\* ---- mmu notifier: i915_gem_userptr_invalidate -> mmu_interval_set_seq ----
M_inval == /\ ninval < MaxInval
           /\ mmseq' = mmseq + 1 /\ ninval' = ninval + 1
           /\ UNCHANGED <<snap, err, try, ppc, rqs, queue, done, written, point, wpc, wfence, bad>>

\* ---- GPU: executes queued requests in order ----
G_run == /\ queue # <<>>
         /\ LET r == Head(queue) IN
              /\ done' = done \cup {r}
              /\ written' = (written \/ rqs[r].batch)
         /\ queue' = Tail(queue)
         /\ UNCHANGED <<mmseq, snap, err, try, ppc, rqs, point, wpc, wfence, bad, ninval>>

\* ---- Waiter: SYNCOBJ_(TIMELINE_)WAIT with WAIT_FOR_SUBMIT on point N, then reads ----
W_bind == /\ wpc = "wait" /\ point # <<>>        \* binds to the fence that materialised
          /\ (WaitLate => ppc = "end")
          /\ wfence' = point[Len(point)] /\ wpc' = "sig"
          /\ UNCHANGED <<mmseq, snap, err, try, ppc, rqs, queue, done, written, point, bad, ninval>>
W_read == /\ wpc = "sig" /\ wfence \in done      \* fence signalled -> ioctl returns 0
          /\ bad' = ~written                     \* reads results the batch should have written
          /\ wpc' = "end"
          /\ UNCHANGED <<mmseq, snap, err, try, ppc, rqs, queue, done, written, point, wfence, ninval>>

Done == ppc = "end" /\ queue = <<>> /\ wpc \in {"end", "wait"}
Next == P_init \/ P_build \/ P_check \/ P_submit \/ P_add \/ P_signal \/ P_ret
        \/ M_inval \/ G_run \/ W_bind \/ W_read \/ (Done /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars

\* Promise: a waiter released by the producer's out-syncobj sees the producer's GPU writes
ReadAfterWrite == ~bad
=============================================================================
