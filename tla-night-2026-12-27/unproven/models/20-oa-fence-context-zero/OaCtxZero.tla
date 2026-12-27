----------------------------- MODULE OaCtxZero -----------------------------
(* xe OA output fence uses dma-fence context 0 (xe_oa.c:1130), a value
   dma_fence_context_alloc never returns (dma-fence.c:35, :180).  drm_sched
   keeps 1 dependency per context (sched_main.c:681-696); xe exec feeds every
   in-sync leaf fence to it (xe_sync.c:237-262, xe_exec.c:332-333).
   Model/source only, Linux a79543c10b20.
   Actors: Oa[s]   : OA stream s emits config, publishes ofence s to out-syncobj s
           Exec    : exec ioctl with in-syncs = out-syncobjs, adds deps in
                     user's array order, job runs when kept deps signalled
           Sig[s]  : OA delayed work signals ofence s (any order)          *)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS MODE
\* MODE "Real": 2 streams, both ofences context 0 seqno 0 (xe_oa.c:1130)
\* MODE "RealRev": same, exec lists stream 2 first
\* MODE "OneStream": 1 stream
\* MODE "FixUniqueCtx": each ofence gets dma_fence_context_alloc(1)
\* MODE "NoDedup": drm_sched without context dedup (ablation)
\* MODE "SameQueueJobs": 2 job fences of 1 exec queue, context 41, seqno 1, 2,
\*      signalling in seqno order (what dedup was built for)
Streams == IF MODE = "OneStream" THEN {1} ELSE {1, 2}
CTX == CASE MODE = "FixUniqueCtx" -> <<7, 8>>
         [] MODE = "SameQueueJobs" -> <<41, 41>>
         [] OTHER -> <<0, 0>>
SEQ == IF MODE = "SameQueueJobs" THEN <<1, 2>> ELSE <<0, 0>>
DEDUP == MODE # "NoDedup"
ORDER == CASE MODE = "OneStream" -> <<1>>
           [] MODE = "RealRev" -> <<2, 1>>
           [] OTHER -> <<1, 2>>
\* fences of 1 context signal in seqno order (dma-fence.h:39-42 contract)
INORDER == MODE = "SameQueueJobs"

VARIABLES emitted, sig, deps, added, ran
vars == <<emitted, sig, deps, added, ran>>

Init == /\ emitted = {} /\ sig = {} /\ deps = {} /\ added = 0 /\ ran = FALSE

\* OA config ioctl: ofence s exists, published to out-syncobj s
Emit(s) == /\ s \notin emitted /\ emitted' = emitted \cup {s}
           /\ UNCHANGED <<sig, deps, added, ran>>

\* OA delayed work: dma_fence_signal(ofence) (xe_oa.c:1063-1069)
Signal(s) == /\ s \in emitted /\ s \notin sig /\ sig' = sig \cup {s}
             /\ (INORDER => \A t \in Streams : SEQ[t] < SEQ[s] => t \in sig)
             /\ UNCHANGED <<emitted, deps, added, ran>>

Later(a, b) == SEQ[a] > SEQ[b]   \* __dma_fence_is_later, 64-bit seqno

\* xe_sync_entry_add_deps -> drm_sched_job_add_dependency for in-sync i;
\* exec parse needs a fence in every in-syncobj (xe_sync.c:150-157)
AddDep == /\ added < Len(ORDER) /\ emitted = Streams
          /\ LET s == ORDER[added + 1] IN
             /\ IF s \in sig THEN deps' = deps          \* signalled leaf skipped
                ELSE IF DEDUP /\ \E d \in deps : CTX[d] = CTX[s]
                     THEN LET d == CHOOSE d \in deps : CTX[d] = CTX[s] IN
                          deps' = IF Later(s, d) THEN (deps \ {d}) \cup {s} ELSE deps
                     ELSE deps' = deps \cup {s}
          /\ added' = added + 1
          /\ UNCHANGED <<emitted, sig, ran>>

\* drm_sched runs job once every kept dependency signalled
Run == /\ added = Len(ORDER) /\ ~ran /\ deps \subseteq sig /\ ran' = TRUE
       /\ UNCHANGED <<emitted, sig, deps, added>>

Done == /\ ran /\ sig = Streams /\ UNCHANGED vars

Next == \/ \E s \in Streams : Emit(s) \/ Signal(s)
        \/ AddDep \/ Run \/ Done

Spec == Init /\ [][Next]_vars

\* uAPI: out-fence signals after new OA config takes effect; exec waits on
\* all its in-syncs. Job must not start before every in-sync signalled.
JobAfterInputs == ran => Streams \subseteq sig
TypeOK == added \in 0..Len(ORDER)
=============================================================================
