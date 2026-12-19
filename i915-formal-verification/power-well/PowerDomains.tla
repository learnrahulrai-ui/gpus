---------------- MODULE PowerDomains ----------------
\* Refinement of PowerWell.tla.
\* Differences from PowerWell:
\*   1. Each thread owns its own state, so "accessing" belongs to a
\*      thread that holds a reference (PowerWell had one global flag).
\*   2. BeginAccess has NO guard on the power state. The invariant
\*      SafeAccess must then follow from the protocol, not from a guard.
\*   3. An asynchronous put: the thread gives up its reference to a
\*      deferred worker, which drops it later. This is the shape of
\*      i915's intel_display_power_put_async(); the correspondence to the
\*      real code is NOT established by this file.
\*   4. BUGGY = TRUE makes the worker switch the well off unconditionally,
\*      a seeded bug that TLC must find.
EXTENDS Naturals, FiniteSets

CONSTANTS Threads, BUGGY

VARIABLES pc, refcount, wellOn, deferred

vars == <<pc, refcount, wellOn, deferred>>

Holders == {t \in Threads : pc[t] \in {"held", "access"}}

TypeOK ==
    /\ pc \in [Threads -> {"idle", "held", "access"}]
    /\ refcount \in 0..(2 * Cardinality(Threads))
    /\ wellOn \in BOOLEAN
    /\ deferred \in 0..Cardinality(Threads)

Init ==
    /\ pc = [t \in Threads |-> "idle"]
    /\ refcount = 0
    /\ wellOn = FALSE
    /\ deferred = 0

Get(t) ==
    /\ pc[t] = "idle"
    /\ pc' = [pc EXCEPT ![t] = "held"]
    /\ refcount' = refcount + 1
    /\ wellOn' = TRUE
    /\ UNCHANGED deferred

BeginAccess(t) ==
    /\ pc[t] = "held"
    /\ pc' = [pc EXCEPT ![t] = "access"]
    /\ UNCHANGED <<refcount, wellOn, deferred>>

EndAccess(t) ==
    /\ pc[t] = "access"
    /\ pc' = [pc EXCEPT ![t] = "held"]
    /\ UNCHANGED <<refcount, wellOn, deferred>>

PutSync(t) ==
    /\ pc[t] = "held"
    /\ pc' = [pc EXCEPT ![t] = "idle"]
    /\ refcount' = refcount - 1
    /\ wellOn' = (refcount - 1 > 0)
    /\ UNCHANGED deferred

PutAsync(t) ==
    /\ pc[t] = "held"
    /\ deferred < Cardinality(Threads)
    /\ pc' = [pc EXCEPT ![t] = "idle"]
    /\ deferred' = deferred + 1
    /\ UNCHANGED <<refcount, wellOn>>

AsyncWork ==
    /\ deferred > 0
    /\ refcount' = refcount - deferred
    /\ deferred' = 0
    /\ wellOn' = IF BUGGY THEN FALSE ELSE (refcount - deferred > 0)
    /\ UNCHANGED pc

Next ==
    \/ \E t \in Threads :
          Get(t) \/ BeginAccess(t) \/ EndAccess(t) \/ PutSync(t) \/ PutAsync(t)
    \/ AsyncWork

Spec == Init /\ [][Next]_vars /\ WF_vars(AsyncWork)

\* Safety
SafeAccess       == \A t \in Threads : pc[t] = "access" => wellOn
PowerConsistency == wellOn = (refcount > 0)
RefcountExact    == refcount = Cardinality(Holders) + deferred

\* Liveness: a deferred put is eventually executed (no leaked reference).
DeferredDrains == (deferred > 0) ~> (deferred = 0)

\* Refinement: this model implements PowerWell's abstract variables.
PW == INSTANCE PowerWell WITH
        MaxUsers  <- 2 * Cardinality(Threads),
        power     <- wellOn,
        users     <- refcount,
        accessing <- \E t \in Threads : pc[t] = "access"
PWSpec == PW!Spec
====================================================
