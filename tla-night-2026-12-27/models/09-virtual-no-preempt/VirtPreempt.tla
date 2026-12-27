---------------------------- MODULE VirtPreempt ----------------------------
(***************************************************************************)
(* i915 execlists: does a waiting request of higher priority than the     *)
(* running one make the engine switch at the next dequeue?                *)
(* Source: Linux a79543c10b20, drivers/gpu/drm/i915.                      *)
(* Model/source only, not run on hardware.                                *)
(*                                                                         *)
(* Actors (each its own process / action family):                          *)
(*  NativeSubmit  execlists_submit_request -> queue_request + submit_queue *)
(*                gt/intel_execlists_submission.c:2540-2593                *)
(*  VeSubmit      virtual_submit_request         :3884-3920                *)
(*  VeTasklet     virtual_submission_tasklet     :3799-3882                *)
(*  Dequeue(e)    execlists_submission_tasklet -> execlists_dequeue +      *)
(*                start_timeslice  :2420-2477, 1270-1615, 1205-1229        *)
(*                need_preempt :303-353                                    *)
(*  Timer(e)      timeslice timer expiry -> tasklet  :2530-2533            *)
(*  Complete(e)   running request finishes -> CSB -> tasklet               *)
(* "L" = a long low-priority native request already running on each      *)
(* sibling (never completes inside the model).                            *)
(***************************************************************************)
EXTENDS Integers, FiniteSets

CONSTANTS Sibs,          \* physical siblings of the virtual engine
          WithVirt,      \* a virtual request R exists
          WithNative,    \* a native request N exists (submitted to sibling 1)
          Busy,          \* siblings start busy running L
          Timeslice,     \* engine->props.timeslice_duration_ms > 0
          FixVeHint,     \* FIX: ve tasklet also raises sibling queue_priority_hint
          NoSubmitHint,  \* ABLATION: submit_queue kicks but does not raise hint
          NoGate,        \* ABLATION: need_preempt without hint gate (:330)
          NoVeKick,      \* ABLATION: ve tasklet does not kick sibling tasklet (:3873-3874)
          LPrio, RPrio, NPrio  \* rq->sched.attr.priority of L, R, N

MinP == -100000         \* stands for INT_MIN
\* real priority values, usable from cfg as  LPrio <- PrioNeg512
PrioNeg512 == -512      \* user context lowered below default (no privilege needed)
PrioZero == 0           \* I915_CONTEXT_DEFAULT_PRIORITY  include/uapi/drm/i915_drm.h:2010
PrioMax == 1023         \* I915_CONTEXT_MAX_USER_PRIORITY include/uapi/drm/i915_drm.h:2009
NoNode == -999999
Prio(r) == CASE r = "L" -> LPrio
             [] r = "R" -> RPrio
             [] r = "N" -> NPrio
Max(a, b) == IF a > b THEN a ELSE b
QPrio(q) == IF q = {} THEN MinP ELSE CHOOSE p \in {Prio(r) : r \in q} : \A r \in q : Prio(r) <= p
Top(q) == CHOOSE r \in q : \A s \in q : Prio(s) <= Prio(r)

VARIABLES run, queue, hint, nodeP, timer, tk, vslot, vhint, vtk, rstate, nstate, bad

vars == <<run, queue, hint, nodeP, timer, tk, vslot, vhint, vtk, rstate, nstate, bad>>

Init ==
  /\ run = [e \in Sibs |-> IF Busy THEN "L" ELSE "none"]
  /\ queue = [e \in Sibs |-> {}]
  /\ hint = [e \in Sibs |-> MinP]        \* :1589 after last dequeue, empty queue
  /\ nodeP = [e \in Sibs |-> NoNode]
  /\ timer = [e \in Sibs |-> "off"]
  /\ tk = [e \in Sibs |-> FALSE]
  /\ vslot = "none" /\ vhint = MinP /\ vtk = FALSE
  /\ rstate = IF WithVirt THEN "new" ELSE "none"
  /\ nstate = IF WithNative THEN "new" ELSE "none"
  /\ bad = FALSE

(* --- native submission: queue_request + submit_queue + __execlists_kick --- *)
NativeSubmit ==
  /\ nstate = "new"
  /\ nstate' = "sub"
  /\ LET e == CHOOSE x \in Sibs : \A y \in Sibs : x <= y IN
     /\ queue' = [queue EXCEPT ![e] = @ \cup {"N"}]
     /\ IF Prio("N") > hint[e]                      \* :2555
        THEN /\ hint' = IF NoSubmitHint THEN hint ELSE [hint EXCEPT ![e] = Prio("N")]  \* :2558
             /\ tk' = [tk EXCEPT ![e] = TRUE]       \* :2588-2589
        ELSE UNCHANGED <<hint, tk>>
  /\ UNCHANGED <<run, nodeP, timer, vslot, vhint, vtk, rstate, bad>>

(* --- virtual_submit_request: ve->request = rq, ve hint = rq_prio --- *)
VeSubmit ==
  /\ rstate = "new"
  /\ rstate' = "ve"
  /\ vslot' = "R"
  /\ vhint' = Prio("R")                             \* :3909
  /\ vtk' = TRUE                                    \* :3915
  /\ UNCHANGED <<run, queue, hint, nodeP, timer, tk, nstate, bad>>

(* --- virtual_submission_tasklet: insert node with prio = ve hint into   *)
(*     every sibling tree; kick sibling if first && prio > sibling hint. *)
(*     Only one virtual engine here, so node is always first.            *)
VeTasklet ==
  /\ vtk
  /\ vtk' = FALSE
  /\ IF vslot = "R"
     THEN /\ nodeP' = [e \in Sibs |-> vhint]                         \* :3877 node->prio = prio
          /\ tk' = [e \in Sibs |-> IF ~NoVeKick /\ vhint > hint[e] THEN TRUE ELSE tk[e]] \* :3873-3874
          /\ hint' = [e \in Sibs |-> IF FixVeHint THEN Max(hint[e], vhint) ELSE hint[e]]
     ELSE UNCHANGED <<nodeP, tk, hint>>
  /\ UNCHANGED <<run, queue, timer, vslot, vhint, rstate, nstate, bad>>

NeedsTS(e, q, np) == q # {} \/ np # NoNode               \* :1151-1184
NeedPreempt(e, last) ==                                    \* :303-353
  LET lp == Max(Prio(last), -1)
      vp == IF nodeP[e] = NoNode THEN MinP ELSE nodeP[e]   \* virtual_prio(): node prio
  IN IF ~NoGate /\ hint[e] <= lp THEN FALSE                 \* :330-331
     ELSE Max(vp, QPrio(queue[e])) > lp                     \* :351-352

(* A dequeue ends with a running request while a higher-priority request *)
(* eligible for this engine waits: the "preempt at next dequeue" promise *)
Missed(e, r2, q2, vs2, np2) ==
  /\ r2 # "none"
  /\ \/ \E w \in q2 : Prio(w) > Max(Prio(r2), -1)
     \/ (vs2 = "R" /\ np2 # NoNode /\ Prio("R") > Max(Prio(r2), -1))

Dequeue(e) ==
  /\ tk[e]
  /\ LET last0 == run[e]
         np == last0 # "none" /\ NeedPreempt(e, last0)
         ts == last0 # "none" /\ ~np /\ Timeslice /\ timer[e] = "expired"
                 /\ NeedsTS(e, queue[e], nodeP[e])              \* timeslice_expired :1186-1198
         unwind == np \/ ts
         q1 == IF unwind THEN queue[e] \cup {last0} ELSE queue[e]   \* __unwind_incomplete_requests / defer_active
         last1 == IF unwind THEN "none" ELSE last0
         tm1 == IF ts THEN "off" ELSE timer[e]                  \* cancel_timer :1371
         \* virtual loop :1410-1484
         stale == nodeP[e] # NoNode /\ vslot = "none"
         haveV == nodeP[e] # NoNode /\ vslot = "R"
         vbreak == haveV /\ Prio("R") < QPrio(q1)              \* :1422
         vret == haveV /\ ~vbreak /\ last1 # "none"              \* :1427-1431 return
         vtake == haveV /\ ~vbreak /\ last1 = "none"
         np1 == IF stale \/ vtake THEN NoNode ELSE nodeP[e]
         last2 == IF vtake THEN "R" ELSE last1
         \* priority queue loop :1486-1569 (single port modelled)
         qtake == ~vret /\ last2 = "none" /\ q1 # {}
         r2 == IF qtake THEN Top(q1) ELSE last2
         q2 == IF qtake THEN q1 \ {Top(q1)} ELSE q1
         h2 == IF vret THEN hint[e] ELSE QPrio(q2)               \* :1589 (skipped on return)
         vs2 == IF vtake THEN "none" ELSE vslot
         \* start_timeslice :1205-1229
         wantTS == Timeslice /\ r2 # "none" /\ NeedsTS(e, q2, np1)
         tm2 == IF ~wantTS THEN "off" ELSE IF tm1 = "off" THEN "armed" ELSE tm1
         retk == wantTS /\ tm1 = "expired"                        \* :1218-1219
     IN /\ run' = [run EXCEPT ![e] = r2]
        /\ queue' = [queue EXCEPT ![e] = q2]
        /\ hint' = [hint EXCEPT ![e] = h2]
        /\ nodeP' = [nodeP EXCEPT ![e] = np1]
        /\ timer' = [timer EXCEPT ![e] = tm2]
        /\ tk' = [tk EXCEPT ![e] = retk]
        /\ vslot' = vs2
        /\ vhint' = IF vtake THEN MinP ELSE vhint                 \* :1443
        /\ rstate' = IF vtake THEN "on" ELSE rstate
        /\ bad' = (bad \/ Missed(e, r2, q2, vs2, np1))
  /\ UNCHANGED <<vtk, nstate>>

TimerFire(e) ==
  /\ timer[e] = "armed"
  /\ timer' = [timer EXCEPT ![e] = "expired"]
  /\ tk' = [tk EXCEPT ![e] = TRUE]
  /\ UNCHANGED <<run, queue, hint, nodeP, vslot, vhint, vtk, rstate, nstate, bad>>

Complete(e) ==   \* R or N finishes; L never finishes (long batch)
  /\ run[e] \in {"R", "N"}
  /\ run' = [run EXCEPT ![e] = "none"]
  /\ tk' = [tk EXCEPT ![e] = TRUE]
  /\ rstate' = IF run[e] = "R" THEN "done" ELSE rstate
  /\ nstate' = IF run[e] = "N" THEN "done" ELSE nstate
  /\ UNCHANGED <<queue, hint, nodeP, timer, vslot, vhint, vtk, bad>>

Next == \/ NativeSubmit \/ VeSubmit \/ VeTasklet
        \/ \E e \in Sibs : Dequeue(e) \/ TimerFire(e) \/ Complete(e)

Fair == /\ WF_vars(NativeSubmit) /\ WF_vars(VeSubmit) /\ WF_vars(VeTasklet)
        /\ \A e \in Sibs : WF_vars(Dequeue(e)) /\ WF_vars(TimerFire(e))
Spec == Init /\ [][Next]_vars /\ Fair

(* Safety: every dequeue honours priority at once (native behaviour). *)
NoMissedPreempt == ~bad
(* Liveness: the high-priority requests eventually run. *)
RRuns == WithVirt => <>(rstate \in {"on", "done"})
NRuns == WithNative => <>(nstate = "done" \/ \E e \in Sibs : run[e] = "N")
=============================================================================
