----------------------------- MODULE Verdicts -----------------------------
(***************************************************************************)
(* Several programs look for a victim at the same time.  How much of a      *)
(* group is protected depends on the group from which one looks, and the    *)
(* kernel writes the answer into the group itself, before it reads it back. *)
(*                                                                         *)
(* Tree:   root --- P (hard protected) --- one, two (no own protection)     *)
(*          \------ S (hard protected)                                      *)
(*                                                                         *)
(* Seen from the root, one and two are protected by what P gives them.      *)
(* Seen from P, they are not: they may take memory from each other.         *)
(***************************************************************************)
EXTENDS Naturals

CONSTANT Private        \* TRUE: whoever asks keeps the answer for itself

Askers  == {"one", "two", "S"}
Victims == {"one", "two"}

(* The nearest group which asker and victim have in common. *)
From(a, v) == IF a = "S" THEN "root" ELSE "P"

(* dmem_cgroup_calculate_protection(): is all of v protected, seen from r?  *)
Answer(r, v) == r = "root"

VARIABLES
    note,       \* note[v]: the answer which is written into group v
    own,        \* own[a]:  the answer which asker a keeps for itself
    step,       \* what asker a does next
    victim,     \* the victim which asker a looks at
    taken       \* pairs <<asker, victim>> of buffers which were thrown out
vars == <<note, own, step, victim, taken>>

Init ==
    /\ note = [v \in Victims |-> TRUE]
    /\ own = [a \in Askers |-> TRUE]
    /\ step = [a \in Askers |-> "look"]
    /\ victim \in [Askers -> Victims]
    /\ taken = {}

Look(a) ==
    /\ step[a] = "look"
    /\ \E v \in Victims \ {a} : victim' = [victim EXCEPT ![a] = v]
    /\ step' = [step EXCEPT ![a] = "calculate"]
    /\ UNCHANGED <<note, own, taken>>

Calculate(a) ==
    /\ step[a] = "calculate"
    /\ LET answer == Answer(From(a, victim[a]), victim[a]) IN
       /\ note' = IF Private THEN note ELSE [note EXCEPT ![victim[a]] = answer]
       /\ own' = [own EXCEPT ![a] = answer]
    /\ step' = [step EXCEPT ![a] = "read"]
    /\ UNCHANGED <<victim, taken>>

Read(a) ==
    /\ step[a] = "read"
    /\ LET protected == IF Private THEN own[a] ELSE note[victim[a]] IN
       taken' = IF protected THEN taken ELSE taken \cup {<<a, victim[a]>>}
    /\ step' = [step EXCEPT ![a] = "look"]
    /\ UNCHANGED <<note, own, victim>>

Next == \E a \in Askers : Look(a) \/ Calculate(a) \/ Read(a)
Spec == Init /\ [][Next]_vars

(* P is hard protected: nobody outside of it may take anything from it. *)
HardPromiseHolds == \A v \in Victims : <<"S", v>> \notin taken

(* Inside of P they may still take memory from each other. *)
NeverTakesFromSibling == <<"one", "two">> \notin taken
============================================================================
