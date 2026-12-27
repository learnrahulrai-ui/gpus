----------------------------- MODULE VirtBump -----------------------------
(***************************************************************************)
(* i915 execlists: does a priority bump reach a request wherever it sits? *)
(* Source: Linux a79543c10b20, drivers/gpu/drm/i915.                      *)
(* Model/source only, not run on hardware.                                *)
(*                                                                         *)
(* Actors:                                                                 *)
(*  Sub(v)     i915_request_add -> virtual_submit_request (ve hint=prio)   *)
(*             gt/intel_execlists_submission.c:3884-3920; for a native    *)
(*             request: execlists_submit_request :2569-2593               *)
(*  VeTk(v)    virtual_submission_tasklet :3799-3882 (node prio = ve hint)*)
(*  Bump       i915_schedule -> __i915_schedule  i915_scheduler.c:155-287  *)
(*             native: list_move_tail to new priolist :273-279             *)
(*             any: kick_backend = kick_execlists :3311-3359               *)
(*  Dequeue    execlists_dequeue :1270-1615 on sibling A when it is free  *)
(*  Complete   running request finishes -> CSB -> tasklet                 *)
(* ve1 holds R (prio RP0, bumped to RP1 by a waiter). ve2 streams       *)
(* requests V1..VK at prio VP (another client). A first runs X.         *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, Sequences, TLC

CONSTANTS K,            \* number of V requests streamed by ve2
          NativeR,      \* R is a native request on A instead of a virtual one
          FixKick,      \* FIX: kick_execlists on a virtual engine refreshes ve hint + reruns ve tasklet
          NoListMove,   \* ABLATION: native bump does not move request to new priolist
          WithBump,     \* the bump happens at all
          Cyclic,       \* ve2 keeps submitting forever (V names reused)
          RP0, VP, RP1  \* R's initial prio, V prio, R's prio after bump

MinP == -100000         \* stands for INT_MIN
\* real priority values, usable from cfg as  RP0 <- PrioNeg512
PrioNeg512 == -512      \* user context lowered below default (no privilege needed)
PrioNeg256 == -256
PrioZero == 0           \* I915_CONTEXT_DEFAULT_PRIORITY include/uapi/drm/i915_drm.h:2010
VEs == {"ve1", "ve2"}

VARIABLES prio,      \* true rq->sched.attr.priority of each request
          rstate,    \* R: new | ve | q | run | done
          vnext,     \* next V index to submit on ve2
          vstate,    \* ve2 current V: none | ve | run
          slot,      \* ve->request per ve: request name or "none"
          vhint,     \* ve->base.sched_engine->queue_priority_hint per ve
          vtk,       \* ve tasklet pending per ve
          tree,      \* sibling A's execlists.virtual: set of [ve, p, seq]
          seq,       \* insertion counter (FIFO among equal prio)
          q,         \* A's native priolists: set of [r, p] (p = priolist it sits in)
          run,       \* A's running request
          hint,      \* A's queue_priority_hint
          tk,        \* A's tasklet pending
          bumped,
          bad

vars == <<prio, rstate, vnext, vstate, slot, vhint, vtk, tree, seq, q, run, hint, tk, bumped, bad>>

VName(i) == "V" \o ToString(i)
Reqs == {"R"} \cup {VName(i) : i \in 1..K}

Init ==
  /\ prio = [r \in Reqs |-> IF r = "R" THEN RP0 ELSE VP]
  /\ rstate = "new" /\ vnext = 1 /\ vstate = "none"
  /\ slot = [v \in VEs |-> "none"]
  /\ vhint = [v \in VEs |-> MinP]
  /\ vtk = [v \in VEs |-> FALSE]
  /\ tree = {} /\ seq = 0 /\ q = {}
  /\ run = "X" /\ hint = MinP /\ tk = FALSE
  /\ bumped = FALSE /\ bad = FALSE

(* insertion order only matters relatively: next = 1 + max seq in tree *)
NextSeq(t) == IF t = {} THEN 0 ELSE 1 + (CHOOSE m \in {n.seq : n \in t} : \A n \in t : n.seq <= m)
NodeOf(v) == {n \in tree : n.ve = v}
First(t) == CHOOSE n \in t : \A m \in t : (m.p < n.p) \/ (m.p = n.p /\ m.seq >= n.seq)
QPrio == IF q = {} THEN MinP ELSE CHOOSE p \in {e.p : e \in q} : \A e \in q : e.p <= p
QTop == CHOOSE e \in q : e.p = QPrio /\ \A f \in q : f.p = QPrio => TRUE

(* virtual_submit_request *)
SubVirt(v, r) ==
  /\ slot' = [slot EXCEPT ![v] = r]
  /\ vhint' = [vhint EXCEPT ![v] = prio[r]]           \* :3909
  /\ vtk' = [vtk EXCEPT ![v] = TRUE]                   \* :3915

SubR ==
  /\ rstate = "new"
  /\ IF NativeR
     THEN /\ rstate' = "q"
          /\ q' = q \cup {[r |-> "R", p |-> prio["R"]]}  \* queue_request :2540-2548
          /\ IF prio["R"] > hint THEN hint' = prio["R"] /\ tk' = TRUE ELSE UNCHANGED <<hint, tk>>
          /\ UNCHANGED <<slot, vhint, vtk>>
     ELSE /\ rstate' = "ve" /\ SubVirt("ve1", "R") /\ UNCHANGED <<q, hint, tk>>
  /\ UNCHANGED <<prio, vnext, vstate, tree, seq, run, bumped, bad>>

SubV ==
  /\ vstate = "none" /\ vnext <= K
  /\ vstate' = "ve"
  /\ SubVirt("ve2", VName(vnext))
  /\ UNCHANGED <<prio, rstate, vnext, tree, seq, q, run, hint, tk, bumped, bad>>

(* virtual_submission_tasklet for one sibling A *)
VeTk(v) ==
  /\ vtk[v]
  /\ vtk' = [vtk EXCEPT ![v] = FALSE]
  /\ IF slot[v] = "none" THEN UNCHANGED <<tree, seq, tk>>
     ELSE LET p == vhint[v]
              old == NodeOf(v)
              keep == old # {} /\ LET n == CHOOSE x \in old : TRUE IN
                                   (p = n.p \/ (p > n.p /\ First(tree) = n))   \* :3840-3843
              t1 == IF keep THEN {IF n.ve = v THEN [n EXCEPT !.p = p] ELSE n : n \in tree}
                    ELSE (tree \ old) \cup {[ve |-> v, p |-> p, seq |-> NextSeq(tree \ old)]}
              first == First(t1).ve = v
          IN /\ tree' = t1
             /\ seq' = seq
             /\ tk' = IF first /\ p > hint THEN TRUE ELSE tk         \* :3873-3874
  /\ UNCHANGED <<prio, rstate, vnext, vstate, slot, vhint, q, run, hint, bumped, bad>>

(* i915_schedule raising R to RP1 while R waits (any place) *)
Bump ==
  /\ WithBump /\ ~bumped /\ rstate \in {"ve", "q"}
  /\ bumped' = TRUE
  /\ prio' = [prio EXCEPT !["R"] = RP1]                    \* i915_scheduler.c:260
  /\ IF rstate = "q"
     THEN /\ q' = IF NoListMove THEN q
                  ELSE {IF e.r = "R" THEN [e EXCEPT !.p = RP1] ELSE e : e \in q}  \* :273-279
          \* kick_execlists on A: A is busy with another context -> hint raised (:3321-3355)
          /\ IF RP1 > hint THEN hint' = RP1 /\ tk' = TRUE ELSE UNCHANGED <<hint, tk>>
          /\ UNCHANGED <<vhint, vtk>>
     ELSE \* R sits in ve1->request: kick_execlists(rq->engine = virtual engine).
          \* RP1 > ve hint, but execlists_active(&ve->base.execlists) is always NULL,
          \* so it jumps to unlock without raising hint or kicking (:3329-3332).
          /\ IF FixKick
             THEN /\ vhint' = [vhint EXCEPT !["ve1"] = RP1]
                  /\ vtk' = [vtk EXCEPT !["ve1"] = TRUE]
             ELSE UNCHANGED <<vhint, vtk>>
          /\ UNCHANGED <<q, hint, tk>>
  /\ UNCHANGED <<rstate, vnext, vstate, slot, tree, seq, run, bad>>

(* Waiting requests eligible on A, with true priority *)
Waiting == {slot[v] : v \in {w \in VEs : slot[w] # "none" /\ NodeOf(w) # {}}}
           \cup {e.r : e \in q}

(* A waiter whose own ve tasklet is still pending has not been offered yet *)
(* with its current priority; it is not counted (transient window).       *)
Settled(w) == \A v \in VEs : slot[v] = w => ~vtk[v]
Inversion(c) == \E w \in Waiting \ {c} : prio[w] > prio[c] /\ Settled(w)

Dequeue ==
  /\ tk /\ run = "none"
  /\ LET live == {n \in tree : slot[n.ve] # "none"}        \* first_virtual_engine lazily erases :1021-1044
         vn == First(live)
         vtake == live # {} /\ ~(prio[slot[vn.ve]] < QPrio)   \* :1422
         c == IF vtake THEN slot[vn.ve] ELSE IF q # {} THEN QTop.r ELSE "none"
         q2 == IF ~vtake /\ c # "none" THEN q \ {QTop} ELSE q
     IN /\ bad' = (bad \/ (c # "none" /\ Inversion(c)))
        /\ run' = c
        /\ IF vtake
           THEN /\ tree' = live \ {vn}
                /\ slot' = [slot EXCEPT ![vn.ve] = "none"]
                /\ vhint' = [vhint EXCEPT ![vn.ve] = MinP]
                /\ q' = q
           ELSE /\ tree' = live
                /\ q' = q2
                /\ UNCHANGED <<slot, vhint>>
        /\ rstate' = IF c = "R" THEN "run" ELSE rstate
        /\ vstate' = IF c # "none" /\ c # "R" THEN "run" ELSE vstate
        /\ hint' = IF q2 = {} THEN MinP ELSE CHOOSE p \in {e.p : e \in q2} : \A e \in q2 : e.p <= p  \* :1589
  /\ tk' = FALSE
  /\ UNCHANGED <<prio, vnext, vtk, seq, bumped>>

Complete ==
  /\ run # "none"
  /\ run' = "none"
  /\ tk' = TRUE
  /\ rstate' = IF run = "R" THEN "done" ELSE rstate
  /\ vstate' = IF run \notin {"R", "X"} THEN "none" ELSE vstate
  /\ vnext' = IF run \notin {"R", "X"}
              THEN (IF Cyclic /\ vnext = K THEN 1 ELSE vnext + 1) ELSE vnext
  /\ UNCHANGED <<prio, slot, vhint, vtk, tree, seq, q, hint, bumped, bad>>

Next == SubR \/ SubV \/ Bump \/ Dequeue \/ Complete \/ \E v \in VEs : VeTk(v)
Spec == Init /\ [][Next]_vars
Fair == /\ WF_vars(SubR) /\ WF_vars(SubV) /\ WF_vars(Bump) /\ WF_vars(Dequeue)
        /\ WF_vars(Complete) /\ \A v \in VEs : WF_vars(VeTk(v))
LSpec == Spec /\ Fair
RRuns == <>(rstate \in {"run", "done"})

NoInversion == ~bad
=============================================================================
