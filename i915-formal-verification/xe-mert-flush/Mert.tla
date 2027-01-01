-------------------------------- MODULE Mert --------------------------------
(* An administrator changes how much GPU memory a running virtual machine has.
   Linux driver xe: xe_gt_sriov_pf_config.c, xe_lmtt.c, xe_mert.c

   LMTT = table which says where the memory of a virtual machine really is.
   Two units remember entries of it, each in a cache of its own: the GT and MERT.

   Order in the driver, pf_provision_vf_lmem():
     drop     lmtt_drop_pages():  clear entry, lmtt_invalidate_hw() = flush of the GTs only
     free     pf_release_vf_config_lmem():  memory goes back
     (new size not 0)  new memory, new entry, xe_lmtt_invalidate_hw() = flush of GTs and MERT *)
EXTENDS Naturals

CONSTANTS Pages,       \* physical memory pages
          NewSizeZero, \* TRUE: the administrator sets the quota to 0
          DropFlushesMert   \* FALSE: today. TRUE: repair

None == 0
ASSUME 0 \notin Pages

VARIABLES entry,       \* page which the table names for the virtual machine, or None
          cache,       \* [unit |-> remembered page or None]
          owner,       \* [page |-> "free", "vm", "other"]
          pc, hurt
vars == <<entry, cache, owner, pc, hurt>>
Units == {"gt", "mert"}

Init == \E p \in Pages :
          /\ entry = p /\ cache = [u \in Units |-> None]
          /\ owner = [q \in Pages |-> IF q = p THEN "vm" ELSE "free"]
          /\ pc = "run" /\ hurt = FALSE

(* The virtual machine keeps working. Each access uses the cache, or the table if nothing is remembered. *)
Access(u) == LET p == IF cache[u] # None THEN cache[u] ELSE entry IN
  /\ p # None
  /\ cache' = [cache EXCEPT ![u] = p]
  /\ hurt' = (hurt \/ owner[p] = "other")
  /\ UNCHANGED <<entry, owner, pc>>

Drop == /\ pc = "run" /\ pc' = "dropped" /\ entry' = None
        /\ cache' = [u \in Units |-> IF u = "gt" \/ DropFlushesMert THEN None ELSE cache[u]]
        /\ UNCHANGED <<owner, hurt>>

Free == /\ pc = "dropped" /\ pc' = (IF NewSizeZero THEN "done" ELSE "freed")
        /\ owner' = [q \in Pages |-> IF owner[q] = "vm" THEN "free" ELSE owner[q]]
        /\ UNCHANGED <<entry, cache, hurt>>

Give == /\ pc = "freed" /\ pc' = "done"
        /\ \E q \in Pages : owner[q] = "free" /\ entry' = q /\ owner' = [owner EXCEPT ![q] = "vm"]
        /\ cache' = [u \in Units |-> None] /\ UNCHANGED hurt

(* Somebody else, for example another virtual machine, asks for memory. *)
Other == /\ \E q \in Pages : owner[q] = "free" /\ owner' = [owner EXCEPT ![q] = "other"]
         /\ UNCHANGED <<entry, cache, pc, hurt>>

Next == (\E u \in Units : Access(u)) \/ Drop \/ Free \/ Give \/ Other \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars

NobodyElseIsHurt == ~hurt        \* the virtual machine never reaches memory of somebody else
=============================================================================
