------------------------------ MODULE Judges ------------------------------
(***************************************************************************)
(* Who may push whose buffers out of video memory?                         *)
(*                                                                         *)
(* Programs sit in a tree of cgroups.  Each cgroup may have a hard          *)
(* protection (dmem.min) and a soft one (dmem.low).  Video memory is too    *)
(* small for all buffers.  Before each job a program asks for its buffers   *)
(* which are outside of video memory.  If there is no room, TTM may push    *)
(* out a buffer of somebody else, but only on behalf of a protected         *)
(* program, and only a buffer of an unprotected one.                        *)
(*                                                                         *)
(* The model starts from every tree with up to two inner cgroups, and from  *)
(* every choice of protections in the given sets.  The arithmetic is the    *)
(* one of effective_protection() in mm/page_counter.c.                      *)
(***************************************************************************)
EXTENDS Integers, FiniteSets

CONSTANTS
    Programs,       \* cgroups with programs, the leaves of the tree
    Want,           \* buffers of each program
    Room,           \* buffers which fit into video memory
    LowLeaf, LowInner, MinLeaf, MinInner,   \* possible settings, in buffers
    Shortcut,       \* TRUE: "root as common ancestor means no protection"
    SameJudge,      \* TRUE: evictor is judged below the common ancestor, too
    OwnToo,         \* TRUE: a program protected by dmem.min may push out its own buffers, as in Linux 7.4
    Force           \* TRUE: programs may also insist on video memory

Inner  == {"a", "b"}
Groups == Inner \cup Programs
Size   == 12        \* bytes of a buffer, to keep rounding small

VARIABLES
    parent, low, min,   \* the tree and its settings, these never change
    have,               \* buffers of each program in video memory
    lost                \* how the last buffer was lost
vars == <<parent, low, min, have, lost>>

Min(x, y) == IF x < y THEN x ELSE y

RECURSIVE Sum(_, _)
Sum(f, T) == IF T = {} THEN 0
             ELSE LET x == CHOOSE x \in T : TRUE IN f[x] + Sum(f, T \ {x})

RECURSIVE Path(_)               \* a cgroup and all its ancestors
Path(g) == IF g = "root" THEN {"root"} ELSE {g} \cup Path(parent[g])

Depth(g) == Cardinality(Path(g))
CommonAncestor(g, h) ==
    CHOOSE c \in Path(g) \cap Path(h) :
        \A d \in Path(g) \cap Path(h) : Depth(d) <= Depth(c)

(* charge[p]: what program p is charged for, in bytes *)
Usage(charge, g) == Sum(charge, {p \in Programs : g \in Path(p)})

ChildrenProtected(charge, set, g) ==
    LET kids == {k \in Groups : parent[k] = g}
    IN  Sum([k \in kids |-> Min(Usage(charge, k), Size * set[k])], kids)

RECURSIVE Effective(_, _, _, _)
Effective(charge, set, root, g) ==
    IF parent[g] = root THEN Size * set[g]
    ELSE LET usage  == Usage(charge, g)
             pusage == Usage(charge, parent[g])
             pe     == Effective(charge, set, root, parent[g])
             sib    == ChildrenProtected(charge, set, parent[g])
             prot   == Min(usage, Size * set[g])
         IN  IF sib > pe THEN (prot * pe) \div sib
             ELSE IF pe > sib /\ pusage > sib /\ usage > prot
             THEN prot + ((pe - sib) * Min(usage - prot, pusage - sib))
                         \div (pusage - sib)
             ELSE prot

(* dmem_cgroup_below_min() and dmem_cgroup_below_low() *)
Below(charge, set, root, g) ==
    root # g /\ Usage(charge, g) <= Effective(charge, set, root, g)

(* dmem_cgroup_state_evict_valuable() *)
EvictValuable(charge, root, victim, tryLow) ==
    \/ root = victim
    \/ Shortcut /\ root = "root"
    \/ /\ ~Below(charge, min, root, victim)
       /\ tryLow \/ ~Below(charge, low, root, victim)

(* Is p protected enough to take a buffer from victim?  Only asked if TTM   *)
(* evicts because of p's protection, and not because p insists on it.       *)
EvictorProtected(charge, root, p, tryLow) ==
    \/ Below(charge, min, root, p)
    \/ ~tryLow /\ Below(charge, low, root, p)

Victims(charge, p, insists, mayTryLow, tryLow) ==
    {v \in Programs :
        LET ca == CommonAncestor(v, p) IN
        /\ have[v] > 0
        /\ IF insists THEN TRUE
           ELSE IF SameJudge THEN IF v = p THEN OwnToo /\ mayTryLow
                                  ELSE EvictorProtected(charge, ca, p, tryLow)
           ELSE mayTryLow \/ v # p
        /\ EvictValuable(charge, ca, v, tryLow)}

Used == Sum(have, Programs)

(* A buffer of victim leaves, a buffer of p takes its place. *)
Swap(p, victim, charge, insists) ==
    /\ have' = [have EXCEPT ![victim] = @ - 1, ![p] = @ + 1]
    /\ LET ca == CommonAncestor(victim, p) IN
       lost' = IF p = victim THEN "own"
               ELSE IF Below(charge, min, ca, victim) THEN "hard protected"
               ELSE IF /\ Below(charge, low, ca, victim)
                       /\ ~insists /\ ~Below(charge, min, ca, p)
                    THEN "soft protected"
               ELSE "unprotected"

Ask(p, insists) ==
    LET charge    == [q \in Programs |-> Size * (have[q] + IF q = p THEN 1 ELSE 0)]
        byMin     == Below(charge, min, "root", p)
        byLow     == Below(charge, low, "root", p)
        mayTryLow == insists \/ byMin
        first     == Victims(charge, p, insists, mayTryLow, FALSE)
        second    == Victims(charge, p, insists, mayTryLow, TRUE)
    IN  /\ have[p] < Want
        /\ IF Used < Room
           THEN have' = [have EXCEPT ![p] = @ + 1] /\ lost' = "nothing"
           ELSE /\ insists \/ byMin \/ byLow
                /\ \/ \E v \in first : Swap(p, v, charge, insists)
                   \/ /\ first = {} /\ mayTryLow
                      /\ \E v \in second : Swap(p, v, charge, insists)
        /\ UNCHANGED <<parent, low, min>>

Init ==
    /\ parent \in {f \in [Groups -> Inner \cup {"root"}] :
                     f["a"] = "root" /\ f["b"] \in {"root", "a"}}
    /\ low \in {f \in [Groups -> LowLeaf \cup LowInner] :
                  /\ \A g \in Inner : f[g] \in LowInner
                  /\ \A g \in Programs : f[g] \in LowLeaf}
    /\ min \in {f \in [Groups -> MinLeaf \cup MinInner] :
                  /\ \A g \in Inner : f[g] \in MinInner
                  /\ \A g \in Programs : f[g] \in MinLeaf}
    /\ have = [p \in Programs |-> 0]
    /\ lost = "nothing"

Next == \E p \in Programs : Ask(p, FALSE) \/ (Force /\ Ask(p, TRUE))
Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
(* Nobody asks for anything new, so buffers have to come to rest. *)
NoEndlessFight == <>[][FALSE]_have

(* The promises of dmem.min and dmem.low. *)
HardPromiseHolds == lost # "hard protected"
SoftPromiseHolds == lost # "soft protected"
============================================================================
