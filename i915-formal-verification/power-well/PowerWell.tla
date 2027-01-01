---------------- MODULE PowerWell ----------------
\* The proposal's abstract model, unchanged except for TypeOK,
\* which states "reference integrity" (users stays in 0..MaxUsers).
EXTENDS Naturals

CONSTANT MaxUsers

VARIABLES power, users, accessing

vars == <<power, users, accessing>>

TypeOK ==
    /\ power \in BOOLEAN
    /\ users \in 0..MaxUsers
    /\ accessing \in BOOLEAN

Init ==
    /\ power = FALSE
    /\ users = 0
    /\ accessing = FALSE

Acquire ==
    /\ users < MaxUsers
    /\ users' = users + 1
    /\ power' = TRUE
    /\ UNCHANGED accessing

Release ==
    /\ users > 0
    /\ ~accessing
    /\ users' = users - 1
    /\ power' = (users > 1)
    /\ UNCHANGED accessing

BeginAccess ==
    /\ users > 0
    /\ power
    /\ ~accessing
    /\ accessing' = TRUE
    /\ UNCHANGED <<power, users>>

EndAccess ==
    /\ accessing
    /\ accessing' = FALSE
    /\ UNCHANGED <<power, users>>

Next == Acquire \/ Release \/ BeginAccess \/ EndAccess

Spec == Init /\ [][Next]_vars

SafeAccess == accessing => power
PowerConsistency == power = (users > 0)
==================================================
