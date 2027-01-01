----------------------------- MODULE FaultWake -----------------------------
(***************************************************************************)
(* Wake-up logic of xe page-fault handling: several workers, one shared    *)
(* queue. Mirrors drivers/gpu/drm/xe/xe_pagefault.c at drm-xe-next         *)
(* 98209c0af1b6. No bug is written in; every action copies one piece of C: *)
(*                                                                         *)
(*   xe_pagefault_handler(), interrupt side          Arrive                *)
(*   queue_work() on a worker's own work item        Poke                  *)
(*   workqueue core runs a pending work item         Run                   *)
(*   xe_pagefault_queue_pop() under queue lock       Pop                   *)
(*   xe_pagefault_service(), then answers            Finish                *)
(*                                                                         *)
(* Workqueue rule (Documentation/core-api/workqueue.rst, "Non-reentrance   *)
(* Conditions"; __queue_work() and assign_work() in kernel/workqueue.c):   *)
(* one work item never runs on two threads at once. Queueing it while it   *)
(* runs makes it pending; it runs again only after current run returns.    *)
(*                                                                         *)
(* FIX = "none"  driver as is: poke worker number (turn mod Workers)       *)
(* FIX = "busy"  tempting fix: skip workers which work_busy() calls busy   *)
(* FIX = "all"   blunt fix: poke every worker for every fault              *)
(* FIX = "cache" version 2, proposed by Matthew Brost: go on by turn, but    *)
(*               skip a worker whose cache.start is valid, that is a worker *)
(*               between Pop and Finish; poke another when a worker leaves  *)
(*               faults behind                                              *)
(* FIX = "flag"  version 1 of patch: a flag under queue lock says whether a      *)
(*               worker will look at queue again; poke one that will not,  *)
(*               and poke another when a worker leaves faults behind       *)
(*                                                                         *)
(* Slow is a set of faults whose service may take arbitrarily long, for    *)
(* example userptr repin, which may retry for userptr_repin_timeout_ms.    *)
(* No fairness is assumed for finishing them. All other steps are fair.    *)
(***************************************************************************)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS Workers,   \* number of workers; driver default is 2
          Faults,    \* faults arrive in order 1..Faults, unrelated addresses
          Slow,      \* subset of 1..Faults
          FIX

W == 0..(Workers - 1)

VARIABLES
  next,     \* next fault to arrive
  queue,    \* shared queue
  turn,     \* xe->usm.current_pf_work
  pending,  \* pending[w]: work item w is queued, not yet started
  pc,       \* pc[w]: "off" work function not running
            \*        "pop" running, about to look at queue
            \*        "serve" running, servicing serving[w]
            \*        "leave" running, found queue empty, not returned yet
  serving,  \* serving[w]: fault being serviced, 0 for none
  awake,    \* fix only: pf_work->awake, protected by queue lock
  done      \* faults answered

vars == <<next, queue, turn, pending, pc, serving, awake, done>>

Init ==
  /\ next = 1 /\ queue = <<>> /\ turn = 0
  /\ pending = [w \in W |-> FALSE]
  /\ pc = [w \in W |-> "off"]
  /\ serving = [w \in W |-> 0]
  /\ awake = [w \in W |-> FALSE]
  /\ done = {}

(* xe_pagefault_wake_worker() of fix: first worker that is not awake *)
Sleepers == IF FIX = "flag" THEN {w \in W : ~awake[w]}
            ELSE {w \in W : pc[w] = "off" /\ ~pending[w]}  \* ~work_busy()
First(S) == CHOOSE w \in S : \A v \in S : w <= v

(* cache.start is set in Pop and invalidated in Finish, both under queue lock.
   In Pop own cache is valid already when next worker is chosen: self = {w}  *)
ByTurn(self) ==
  LET idle == {k \in 0..(Workers - 1) : LET v == (turn + k) % Workers IN pc[v] # "serve" /\ v \notin self}
  IN IF idle = {} THEN UNCHANGED <<pending, turn>>   \* turn went full circle
     ELSE LET w == (turn + First(idle)) % Workers IN
          /\ pending' = [pending EXCEPT ![w] = TRUE]
          /\ turn' = (w + 1) % Workers

WakeSleeper ==
  IF Sleepers = {}
  THEN UNCHANGED <<pending, awake>>
  ELSE LET w == First(Sleepers) IN
       /\ awake' = [awake EXCEPT ![w] = TRUE]
       /\ pending' = [pending EXCEPT ![w] = TRUE]

(* Interrupt: fault goes to queue, then somebody is poked *)
Arrive ==
  /\ next <= Faults
  /\ queue' = Append(queue, next)
  /\ next' = next + 1
  /\ CASE FIX = "none" -> /\ pending' = [pending EXCEPT ![turn % Workers] = TRUE]
                          /\ turn' = (turn + 1) % Workers
                          /\ UNCHANGED awake
       [] FIX = "all"  -> /\ pending' = [w \in W |-> TRUE]
                          /\ UNCHANGED <<turn, awake>>
       [] FIX = "cache" -> ByTurn({}) /\ UNCHANGED awake
       [] OTHER        -> WakeSleeper /\ UNCHANGED turn
  /\ UNCHANGED <<pc, serving, done>>

(* Workqueue core: a pending item starts only when it is not running *)
Run(w) ==
  /\ pending[w] /\ pc[w] = "off"
  /\ pending' = [pending EXCEPT ![w] = FALSE]
  /\ pc' = [pc EXCEPT ![w] = "pop"]
  /\ UNCHANGED <<next, queue, turn, serving, awake, done>>

(* Worker looks at queue: takes oldest fault, or work function returns *)
Pop(w) ==
  /\ pc[w] = "pop"
  /\ IF queue = <<>>
     THEN /\ pc' = [pc EXCEPT ![w] = "leave"]
          /\ awake' = [awake EXCEPT ![w] = FALSE]
          /\ UNCHANGED <<queue, serving, pending, turn>>
     ELSE /\ serving' = [serving EXCEPT ![w] = Head(queue)]
          /\ queue' = Tail(queue)
          /\ pc' = [pc EXCEPT ![w] = "serve"]
          /\ CASE FIX \in {"busy", "flag"} /\ Tail(queue) # <<>> -> WakeSleeper /\ UNCHANGED turn
               [] FIX = "cache" /\ Tail(queue) # <<>> -> ByTurn({w}) /\ UNCHANGED awake
               [] OTHER -> UNCHANGED <<pending, awake, turn>>
  /\ UNCHANGED <<next, done>>

(* Work function returns; until here workqueue core still calls it busy *)
Leave(w) ==
  /\ pc[w] = "leave"
  /\ pc' = [pc EXCEPT ![w] = "off"]
  /\ UNCHANGED <<next, queue, turn, pending, serving, awake, done>>

(* Service is over, fault is answered, worker loops *)
Finish(w) ==
  /\ pc[w] = "serve"
  /\ done' = done \cup {serving[w]}
  /\ serving' = [serving EXCEPT ![w] = 0]
  /\ pc' = [pc EXCEPT ![w] = "pop"]
  /\ UNCHANGED <<next, queue, turn, pending, awake>>

Stop == next > Faults /\ done = 1..Faults /\ UNCHANGED vars

Next ==
  \/ Arrive \/ Stop
  \/ \E w \in W : Run(w) \/ Pop(w) \/ Leave(w) \/ Finish(w)

Fairness ==
  /\ WF_vars(Arrive)
  /\ \A w \in W : /\ WF_vars(Run(w)) /\ WF_vars(Pop(w)) /\ WF_vars(Leave(w))
                  /\ WF_vars(Finish(w) /\ serving[w] \notin Slow)

Spec == Init /\ [][Next]_vars /\ Fairness

-----------------------------------------------------------------------------
TypeOK ==
  /\ next \in 1..(Faults + 1) /\ turn \in W
  /\ pending \in [W -> BOOLEAN] /\ awake \in [W -> BOOLEAN]
  /\ pc \in [W -> {"off", "pop", "serve", "leave"}]
  /\ serving \in [W -> 0..Faults] /\ done \subseteq 1..Faults

(* Nobody loses or repeats a fault, with or without fix *)
InQueue == {queue[i] : i \in 1..Len(queue)}
InHand == {serving[w] : w \in W} \ {0}
EachFaultOnce ==
  /\ InQueue \cup InHand \cup done = 1..(next - 1)
  /\ InQueue \cap InHand = {} /\ InQueue \cap done = {} /\ InHand \cap done = {}

(* Written belief: workers pull from one queue, so no head-of-queue        *)
(* blocking. In this state it is false: a fault waits, a worker sleeps,    *)
(* and nobody is on the way to look at queue.                              *)
Asleep(w) == pc[w] = "off" /\ ~pending[w]
OnTheWay(w) == pc[w] = "pop" \/ (pc[w] \in {"off", "leave"} /\ pending[w])
NoFaultWaitsWhileAWorkerSleeps ==
  ~(queue # <<>> /\ (\E w \in W : Asleep(w)) /\ ~(\E w \in W : OnTheWay(w)))

(* A fast fault is answered even if every slow one never finishes,         *)
(* as long as slow ones cannot occupy every worker                         *)
FastFaultsNeedNoHelp ==
  \A f \in (1..Faults) \ Slow : (next > f) ~> (f \in done)
=============================================================================
