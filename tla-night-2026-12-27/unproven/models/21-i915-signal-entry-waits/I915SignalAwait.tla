-------------------------- MODULE I915SignalAwait --------------------------
(* i915 execbuf timeline-fences extension: an entry with only
   I915_EXEC_FENCE_SIGNAL still fetches syncobj's current fence
   (gem/i915_gem_execbuffer.c:2869-2880), keeps it when point is not yet on
   timeline (dma-fence-chain.c:96-98 returns -EINVAL before touching fence),
   stores it (:2928-2929), and await_fence_array awaits every stored fence
   (:3025-3031).  uAPI: SIGNAL = "Return request completion fence as output",
   WAIT = "Wait for the input fence" (include/uapi/drm/i915_drm.h:1334-1338).
   Model/source only, Linux a79543c10b20.
   Actors: ClientA : execbuf on render engine, signals T point 1
           ClientB : execbuf on copy engine, signals T point 2 (SIGNAL only)
           GpuA, GpuB : engines run request when awaited fences done      *)
EXTENDS Naturals, FiniteSets

CONSTANTS MODE
\* "Timeline": real timeline extension path
\* "Legacy"  : I915_EXEC_FENCE_ARRAY path, fence fetched only with WAIT (:2988-2995)
\* "Xe"      : xe_sync_entry_parse, signal entry fetches no fence (xe_sync.c:171-177)
\* "TimelineFix": timeline path storing fence only for WAIT entries

VARIABLES tHead,    \* request whose chain node is T's head ("none", "A")
          aSub, bSub, bAwait, aDone, bStart, bDone,
          bAfterA   \* B's execbuf came after A's
vars == <<tHead, aSub, bSub, bAwait, aDone, bStart, bDone, bAfterA>>

Init == /\ tHead = "none" /\ aSub = FALSE /\ bSub = FALSE /\ bAwait = {}
        /\ aDone = FALSE /\ bStart = FALSE /\ bDone = FALSE /\ bAfterA = FALSE

\* execbuf A: point 1 added after request A queued (signal_fence_array :3037-3062)
SubmitA == /\ ~aSub /\ aSub' = TRUE /\ tHead' = "A"
           /\ UNCHANGED <<bSub, bAwait, aDone, bStart, bDone, bAfterA>>

\* execbuf B: parse timeline entry (handle T, point 2, flags SIGNAL)
SubmitB == /\ ~bSub /\ bSub' = TRUE
           /\ bAwait' = IF MODE = "Timeline" /\ tHead = "A" /\ ~aDone
                        THEN {"A"} ELSE {}
           /\ bAfterA' = aSub
           /\ UNCHANGED <<tHead, aSub, aDone, bStart, bDone>>

GpuA == /\ aSub /\ ~aDone /\ aDone' = TRUE
        /\ UNCHANGED <<tHead, aSub, bSub, bAwait, bStart, bDone, bAfterA>>

GpuBStart == /\ bSub /\ ~bStart /\ ("A" \in bAwait => aDone) /\ bStart' = TRUE
             /\ UNCHANGED <<tHead, aSub, bSub, bAwait, aDone, bDone, bAfterA>>
GpuBEnd == /\ bStart /\ ~bDone /\ bDone' = TRUE
           /\ UNCHANGED <<tHead, aSub, bSub, bAwait, aDone, bStart, bAfterA>>

Done == aDone /\ bDone /\ UNCHANGED vars

Next == SubmitA \/ SubmitB \/ GpuA \/ GpuBStart \/ GpuBEnd \/ Done
Spec == Init /\ [][Next]_vars

\* uAPI promise: a request waits only on fences of WAIT entries (B has none)
AwaitOnlyWait == bAwait = {}
\* Witness: when B's execbuf follows A's, B's batch never runs while A's is
\* unfinished.  Holding = forced serialization; output-only entry should
\* allow a violation.
NeverOverlap == bAfterA => ~(bStart /\ ~bDone /\ ~aDone)
=============================================================================
