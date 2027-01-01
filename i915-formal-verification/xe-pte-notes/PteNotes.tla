------------------------------ MODULE PteNotes ------------------------------
(***************************************************************************)
(* What xe writes down about its GPU page tables, and what is true.        *)
(* Follows drivers/gpu/drm/xe at drm-xe-next 98209c0af1b6. No bug is       *)
(* written in; every action copies one piece of C:                         *)
(*                                                                         *)
(*   VM_BIND map                op_prepare(), bind_op_commit()   Map       *)
(*   VM_BIND unmap              vm_bind_ioctl_ops_parse(),                 *)
(*                              xe_vma_op_commit()               Unmap     *)
(*   both in one array          same                             MapAndCut *)
(*   MADVISE atomic or PAT      xe_vm_alloc_madvise_vma(),                 *)
(*                              xe_zap_ptes_in_madvise_range()   Hint      *)
(*   memory pressure            xe_bo_trigger_rebind(),                    *)
(*                              xe_vm_invalidate_vma()           Evict     *)
(*   GPU access, page fault     xe_pagefault_handle_vma()        Gpu       *)
(*   EXEC (VM without faults)   xe_vm_validate_rebind()          JobStart  *)
(*                                                                         *)
(* An address range with two parts, so that something can happen to only a *)
(* part of it. A mapping (VMA) covers a part or all of it. For each part:  *)
(*   map      what a program wants to have there                           *)
(*   pte      what page table really says                                  *)
(*   tlb      what GPU remembers of it                                     *)
(*   written, erased    notes of driver: tile_present, tile_invalidated    *)
(*                                                                         *)
(* Fix* = FALSE is driver as it is. Each one is a patch of its own.        *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS Faults,     \* TRUE: VM in fault mode. FALSE: GPU jobs, no page faults
          Scratch,    \* TRUE: VM has scratch pages
          MaxPages,   \* how often buffer can come back to other pages
          FixFlush,   \* flush everything a hint has erased
          FixMark,    \* leftovers of a cut keep note "erased"
          FixRebind,  \* after a hint, next job writes entries again
          FixSparse,  \* a hint does not cut sparse mappings
          FixMirror,  \* no mirror of program memory together with scratch pages
          FixArray    \* leftovers without entries are written at once

Parts == {1, 2}
Some  == {{1}, {2}, Parts}
Other(p) == 3 - p

Nothing == "nothing"
Buffer  == "buffer"     \* has pages of its own, driver can take them away
Sparse  == "sparse"     \* NULL mapping: reads give zero, writes are dropped
Mirror  == "mirror"     \* memory of program at same address (SVM)

(* Entries in page table and TLB *)
None    == <<"none", 0>>
Filler  == <<"filler", 0>>    \* reads give zero, writes are dropped, no fault
Program == <<"program", 0>>
Pages(n) == <<"pages", n>>    \* pages where buffer lives, or lived
Unknown == <<"unknown", 0>>   \* TLB only

VARIABLES map, one,        \* one: both parts belong to a single VMA
          pte, tlb, written, erased,
          home,            \* pages where buffer lives now, 0: swapped out
          used,            \* pages which were handed out so far
          todo,            \* buffer is on evict list
          running,         \* a job is running (always, in fault mode)
          harm             \* what went wrong

vars  == <<map, one, pte, tlb, written, erased, home, used, todo, running, harm>>

Empty == IF Scratch THEN Filler ELSE None     \* __xe_pt_empty_pte()
Vma(p) == IF one THEN Parts ELSE {p}
Idle  == Faults \/ ~running       \* without faults, binds wait for jobs
Set(f, S, v) == [p \in Parts |-> IF p \in S THEN v ELSE f[p]]
Bufs(m) == {p \in Parts : m[p] = Buffer}
Entry(kind, h) == CASE kind = Buffer -> Pages(h) [] kind = Sparse -> Filler

Init ==
  /\ map = [p \in Parts |-> Nothing] /\ one = FALSE
  /\ pte = [p \in Parts |-> Empty] /\ tlb = [p \in Parts |-> Unknown]
  /\ written = [p \in Parts |-> FALSE] /\ erased = [p \in Parts |-> FALSE]
  /\ home = 0 /\ used = 0 /\ todo = FALSE /\ running = Faults /\ harm = {}

(* Buffer needs pages now *)
Come(h, u) == IF home # 0 THEN h = home /\ u = used
              ELSE used < MaxPages /\ u = used + 1 /\ h = u

(* In fault mode only an immediate bind writes entries at once. Otherwise  *)
(* page table stays as it is, or is cleared if there are scratch pages.    *)
Map(kind, S, immediate) ==
  /\ Idle /\ (~Faults => immediate)
  /\ \A p \in S : map[p] = Nothing
  /\ kind = Buffer => Bufs(map) = {}
  /\ kind = Mirror => Faults /\ ~immediate /\ ~(FixMirror /\ Scratch)
  /\ map' = Set(map, S, kind) /\ one' = (S = Parts)
  /\ \E h, u \in 0..MaxPages :
       /\ IF kind = Buffer /\ immediate THEN Come(h, u) ELSE h = home /\ u = used
       /\ home' = h /\ used' = u
       /\ CASE immediate ->
                 /\ pte' = Set(pte, S, Entry(kind, h)) /\ tlb' = Set(tlb, S, Unknown)
                 /\ written' = Set(written, S, TRUE) /\ erased' = Set(erased, S, FALSE)
            [] ~immediate /\ Scratch /\ kind # Mirror ->
                 /\ pte' = Set(pte, S, None) /\ tlb' = Set(tlb, S, Unknown)
                 /\ written' = Set(written, S, TRUE) /\ erased' = Set(erased, S, TRUE)
            [] OTHER ->
                 /\ written' = Set(written, S, FALSE) /\ erased' = Set(erased, S, FALSE)
                 /\ UNCHANGED <<pte, tlb>>
  /\ UNCHANGED <<todo, running, harm>>

(* Entries go only where notes say that some were written. If a mapping is *)
(* cut, leftover keeps its entries (cut fits to size of entries), or they  *)
(* are written again.                                                      *)
Unmap(S, keep) ==
  /\ Idle /\ \A p \in S : map[p] # Nothing
  /\ LET gone == {p \in S : written[p] \/ map[p] = Mirror}
         rest == IF one /\ S # Parts THEN Parts \ S ELSE {}
         bind == IF keep THEN {} ELSE {p \in rest : map[p] # Mirror}
     IN \E h, u \in 0..MaxPages :
       /\ IF Bufs(map) \cap bind # {} THEN Come(h, u) ELSE h = home /\ u = used
       /\ home' = IF Bufs(map) \subseteq S THEN 0 ELSE h
       /\ used' = u
       /\ map' = Set(map, S, Nothing) /\ one' = FALSE
       /\ pte' = [p \in Parts |-> CASE p \in gone -> Empty
                                    [] p \in bind -> Entry(map[p], h)
                                    [] OTHER -> pte[p]]
       /\ tlb' = Set(tlb, gone \cup bind, Unknown)
       /\ written' = [p \in Parts |-> CASE p \in S -> FALSE
                                        [] p \in bind -> TRUE
                                        [] OTHER -> written[p]]
       /\ erased' = [p \in Parts |-> CASE p \in S \/ p \in bind -> FALSE
                                       [] p \in rest -> FixMark /\ erased[p]
                                       [] OTHER -> erased[p]]
       /\ todo' = (todo /\ ~(Bufs(map) \subseteq S))
  /\ UNCHANGED <<running, harm>>

(* Map a buffer and unmap a part of it again in same array of binds. When  *)
(* first operation is carried out, its VMA is already cut.                 *)
MapAndCut(gone, keep) ==
  /\ Idle /\ Bufs(map) = {} /\ \A p \in Parts : map[p] = Nothing
  /\ LET rest == Other(gone)
         bind == ~keep \/ (FixArray /\ (~Faults \/ Scratch))
     IN \E h, u \in 0..MaxPages :
       /\ IF bind THEN Come(h, u) ELSE h = home /\ u = used
       /\ home' = h /\ used' = u
       /\ map' = [map EXCEPT ![rest] = Buffer] /\ one' = FALSE
       /\ pte' = [pte EXCEPT ![rest] = IF bind THEN Pages(h) ELSE @]
       /\ tlb' = [tlb EXCEPT ![rest] = IF bind THEN Unknown ELSE @]
       /\ written' = [written EXCEPT ![rest] = bind]
       /\ erased' = [erased EXCEPT ![rest] = FALSE]
  /\ UNCHANGED <<todo, running, harm>>

(* A hint for S. A buffer is never cut, so its whole VMA is erased.        *)
(* Mappings without a buffer are cut; page tables are not touched by that. *)
Hint(S, keep) ==
  /\ Idle /\ \E p \in S : map[p] # Nothing
  /\ LET buf    == UNION {Vma(p) : p \in S \cap Bufs(map)}
         zap    == {p \in buf : written[p] /\ ~erased[p]}
         svm    == {p \in S : map[p] = Mirror /\ pte[p] = Program}
         flush  == IF zap \cup svm = {} THEN {}
                   ELSE IF FixFlush THEN S \cup zap ELSE S
         cut    == one /\ S # Parts /\ map[1] \in {Sparse, Mirror}
                       /\ ~(FixSparse /\ map[1] = Sparse)
     IN /\ pte' = Set(pte, zap \cup svm, None)
        /\ tlb' = Set(tlb, flush, Unknown)
        /\ erased' = Set(erased, zap, TRUE)
        /\ one' = (one /\ ~cut)
        /\ written' = IF cut THEN [p \in Parts |-> p \notin S /\ keep /\ written[p]]
                      ELSE written
        /\ todo' = (todo \/ (FixRebind /\ ~Faults /\ zap # {}))
  /\ UNCHANGED <<map, home, used, running, harm>>

(* Memory pressure: pages of buffer go to somebody else. In fault mode     *)
(* every VMA is erased and flushed, if notes say that there is something   *)
(* to erase. Without faults, next job has to bring everything back.        *)
Evict ==
  /\ Idle /\ home # 0 /\ Bufs(map) # {}
  /\ LET zap == IF Faults THEN {p \in Bufs(map) : written[p] /\ ~erased[p]} ELSE {}
     IN /\ pte' = Set(pte, zap, None) /\ tlb' = Set(tlb, zap, Unknown)
        /\ erased' = IF Faults THEN Set(erased, Bufs(map), TRUE) ELSE erased
  /\ home' = 0 /\ todo' = ~Faults
  /\ UNCHANGED <<map, one, used, written, running, harm>>

JobStart ==
  /\ ~running /\ running' = TRUE
  /\ tlb' = [p \in Parts |-> Unknown]
  /\ IF todo
     THEN \E h, u \in 0..MaxPages :
            LET bind == {p \in Bufs(map) : written[p]} IN
            /\ Come(h, u) /\ home' = h /\ used' = u
            /\ pte' = Set(pte, bind, Pages(h)) /\ erased' = Set(erased, bind, FALSE)
     ELSE UNCHANGED <<pte, erased, home, used>>
  /\ todo' = FALSE
  /\ UNCHANGED <<map, one, written, harm>>

JobEnd == ~Faults /\ running /\ running' = FALSE
          /\ UNCHANGED <<map, one, pte, tlb, written, erased, home, used, todo, harm>>

(* GPU reads or writes at p, where a program has mapped something *)
Gpu(p) ==
  /\ running /\ map[p] # Nothing
  /\ LET e == IF tlb[p] # Unknown THEN tlb[p] ELSE pte[p] IN
     IF e # None
     THEN /\ tlb' = [tlb EXCEPT ![p] = e]
          /\ harm' = harm
               \cup (IF e[1] = "pages" /\ (map[p] # Buffer \/ e # Pages(home))
                     THEN {"hits memory of somebody else"} ELSE {})
               \cup (IF e = Filler /\ map[p] # Sparse THEN {"write is lost"} ELSE {})
          /\ UNCHANGED <<pte, written, erased, home, used>>
     ELSE IF ~Faults
     THEN /\ harm' = harm \cup {"job finds no memory"}
          /\ UNCHANGED <<pte, tlb, written, erased, home, used>>
     ELSE IF map[p] = Mirror
     THEN /\ pte' = [pte EXCEPT ![p] = Program]
          /\ UNCHANGED <<tlb, written, erased, home, used, harm>>
     ELSE IF written[p] /\ ~erased[p]       \* xe_vm_has_valid_gpu_mapping()
     THEN /\ harm' = harm \cup {"page fault without end"}
          /\ UNCHANGED <<pte, tlb, written, erased, home, used>>
     ELSE \E h, u \in 0..MaxPages :
          /\ IF map[p] = Buffer THEN Come(h, u) ELSE h = home /\ u = used
          /\ home' = h /\ used' = u
          /\ pte' = Set(pte, Vma(p), Entry(map[p], h))
          /\ written' = Set(written, Vma(p), TRUE)
          /\ erased' = Set(erased, Vma(p), FALSE)
          /\ UNCHANGED <<tlb, harm>>
  /\ UNCHANGED <<map, one, todo, running>>

Next ==
  \/ \E S \in Some, now \in BOOLEAN :
       \E kind \in {Buffer, Sparse, Mirror} : Map(kind, S, now)
  \/ \E S \in Some, keep \in BOOLEAN : Unmap(S, keep) \/ Hint(S, keep)
  \/ \E p \in Parts, keep \in BOOLEAN : MapAndCut(p, keep)
  \/ \E p \in Parts : Gpu(p)
  \/ Evict \/ JobStart \/ JobEnd

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
TypeOK == /\ home \in 0..MaxPages /\ used \in 0..MaxPages
          /\ one => map[1] = map[2] /\ map[1] # Nothing

HitsOnlyOwnMemory  == "hits memory of somebody else" \notin harm
NoWriteIsLost      == "write is lost" \notin harm
EveryFaultIsSolved == "page fault without end" \notin harm
JobFindsItsMemory  == "job finds no memory" \notin harm
=============================================================================
