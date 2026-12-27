---------------------------- MODULE ParUfence ----------------------------
(* xe parallel (multi-LRC) exec queue: user fence written by ring vs job fence.
   Source: Linux master a79543c10b20. Model and source only.
   Actors, each its own process:
     KMD    : DRM_IOCTL_XE_EXEC -> xe_sched_job_arm + run_job -> emit_job for every
              LRC (xe_ring_ops.c:669-679) -> wq_item_append (xe_guc_submit.c:1147).
     GuC    : consumes 1 work-queue item, hands new ring tails of ALL LRCs of set
              to hardware at once (set is scheduled as 1 unit).
     Eng[e] : engine instance running LRC e; executes its own ring in order:
              store start seqno, BB_START, (user fence store), seqno store, user irq
              (__emit_job_gen12_video, xe_ring_ops.c:405-454).
     User   : waits either DRM_IOCTL_XE_WAIT_USER_FENCE (op GTE, Target) or the
              out-syncobj (drm sched finished fence = dma_fence_chain of LRC fences,
              xe_sched_job.c:301-322), then reads results of ALL batches of job Target.
   Job k writes user fence value k at 1 address (timeline-counter use).          *)
EXTENDS Naturals, FiniteSets

CONSTANTS W,           \* queue width (number of LRCs): 1 or 2
          NJ,          \* number of execs on queue
          Target,      \* user waits for job Target
          WaitOn,      \* "ufence" or "syncobj"
          ChainAll,    \* TRUE: job fence = chain of all LRC fences (source)
          FixJoin,     \* TRUE: LRC 0 waits for siblings' batch end before user-fence
                       \*       store; siblings emit no user-fence store (i915 style)
          UfBeforeBB,  \* ablation: user-fence store placed before batch end
          JoinWait,    \* with FixJoin: LRC 0 really waits (ablation sets FALSE)
          GangBoundary \* TRUE: GuC hands job k to set only after every LRC wrote seqno k-1

Eng == 0..(W-1)

VARIABLES sub,      \* jobs submitted by KMD (WQ items written)
          cons,     \* WQ items consumed by GuC = highest job whose tails hardware holds
          pc,       \* per engine: "idle" | "bb" | "post" | "seq"
          cur,      \* per engine: job being executed
          done,     \* per engine: last job whose batch finished
          seq,      \* per engine: last seqno written (LRC hw fence)
          uf,       \* user-fence memory value
          woke,     \* user returned from wait
          snap      \* done[] seen by user at return

vars == <<sub, cons, pc, cur, done, seq, uf, woke, snap>>

Init == /\ sub = 0 /\ cons = 0
        /\ pc = [e \in Eng |-> "idle"] /\ cur = [e \in Eng |-> 0]
        /\ done = [e \in Eng |-> 0] /\ seq = [e \in Eng |-> 0]
        /\ uf = 0 /\ woke = FALSE /\ snap = [e \in Eng |-> 0]

ChainSignalled(k) == IF ChainAll THEN \A e \in Eng : seq[e] >= k ELSE seq[0] >= k

\* ---- KMD: exec ioctl + run_job (emit all rings, append WQ item) ----
KmdSubmit == /\ sub < NJ
             /\ sub' = sub + 1
             /\ UNCHANGED <<cons, pc, cur, done, seq, uf, woke, snap>>

\* ---- GuC: consume next WQ item, give tails of all LRCs at once ----
GucConsume == /\ cons < sub
              /\ GangBoundary => \A e \in Eng : seq[e] >= cons
              /\ cons' = cons + 1
              /\ UNCHANGED <<sub, pc, cur, done, seq, uf, woke, snap>>

\* ---- Engine e: its own ring, in order ----
EngStart(e) == /\ pc[e] = "idle" /\ seq[e] < cons
               /\ cur' = [cur EXCEPT ![e] = seq[e] + 1]
               /\ pc' = [pc EXCEPT ![e] = "bb"]
               /\ uf' = IF UfBeforeBB /\ ~FixJoin THEN seq[e] + 1 ELSE uf
               /\ UNCHANGED <<sub, cons, done, seq, woke, snap>>

EngBatchEnd(e) == /\ pc[e] = "bb"
                  /\ done' = [done EXCEPT ![e] = cur[e]]
                  /\ pc' = [pc EXCEPT ![e] = "post"]
                  /\ UNCHANGED <<sub, cons, cur, seq, uf, woke, snap>>

EngUfence(e) == /\ pc[e] = "post"
                /\ FixJoin /\ JoinWait /\ e = 0 => \A f \in Eng : done[f] >= cur[0]   \* join wait
                /\ uf' = IF FixJoin /\ e # 0 THEN uf
                         ELSE IF UfBeforeBB /\ ~FixJoin THEN uf ELSE cur[e]
                /\ pc' = [pc EXCEPT ![e] = "seq"]
                /\ UNCHANGED <<sub, cons, cur, done, seq, woke, snap>>

EngSeqno(e) == /\ pc[e] = "seq"
               /\ seq' = [seq EXCEPT ![e] = cur[e]]
               /\ pc' = [pc EXCEPT ![e] = "idle"]
               /\ UNCHANGED <<sub, cons, cur, done, uf, woke, snap>>

\* ---- User: wait, then consume results of every batch of job Target ----
UserWake == /\ ~woke
            /\ IF WaitOn = "ufence" THEN uf >= Target ELSE ChainSignalled(Target)
            /\ woke' = TRUE /\ snap' = done
            /\ UNCHANGED <<sub, cons, pc, cur, done, seq, uf>>

Next == \/ KmdSubmit \/ GucConsume \/ UserWake
        \/ \E e \in Eng : EngStart(e) \/ EngBatchEnd(e) \/ EngUfence(e) \/ EngSeqno(e)

Spec == Init /\ [][Next]_vars

\* User returned => every LRC finished batch of job Target.
UserSeesAllDone == woke => \A e \in Eng : snap[e] >= Target
\* Job fences complete in order (chain of job 2 never before chain of job 1).
JobFenceInOrder == \A k \in 1..NJ : ChainSignalled(k) => \A j \in 1..k : ChainSignalled(j)
\* Job fence never signals before every LRC finished its batch.
JobFenceAfterAll == \A k \in 1..NJ : ChainSignalled(k) => \A e \in Eng : done[e] >= k
\* User-fence value never goes backward (timeline counter use).
UfMonotone == [][uf' >= uf]_uf
TypeOK == /\ sub \in 0..NJ /\ cons \in 0..NJ /\ uf \in 0..NJ
=============================================================================
