---------------------------- MODULE XePurgeMirror ----------------------------
(***************************************************************************)
(* Shared sentence (xe_bo.c:1394-1397 and xe_shrinker.c:280-282 at         *)
(* a79543c10b20): "BOs advised DONTNEED ... are not [backup candidates]:   *)
(* their pages are simply dropped ... and they are accounted to the        *)
(* purgeable shrinker" / "Nothing in the DONTNEED band is backed up".      *)
(*                                                                         *)
(* Two memories of one decision:                                           *)
(*   bo->purgeable.state  (madvise, xe_bo.c:1044-1069)                     *)
(*   xe_tt->purgeable     (shrinker's copy, xe_bo.c:969-995)               *)
(* The copy is written only while the tt is populated (xe_bo.c:981) and is *)
(* reset to FALSE on every populate (xe_bo.c:686). The shrinker decides    *)
(* purge vs backup from the copy (xe_bo.c:1541, 1550); exec revalidation   *)
(* repopulates any non-PURGED BO (xe_vm.c:369-379), unlike the GPU fault   *)
(* path which skips DONTNEED (xe_pagefault.c:138).                         *)
(*                                                                         *)
(* Actors: Madv (madvise ioctl), Exec (exec / rebind validate),            *)
(*         ShrinkPurge (purgeable shrinker), ShrinkBackup (shrinkable      *)
(*         shrinker), Evict (TTM eviction of TT, xe_bo_move evict branch). *)
(* model/source only, not run on hardware                                  *)
(***************************************************************************)
CONSTANTS
  POPULATE_FROM_STATE,  \* fix: populate sets copy := (state = DONT) instead of FALSE
  VALIDATE_SKIPS_DONT,  \* fix/ablation: exec validate skips DONTNEED like fault path
  MIRROR_ALWAYS,        \* ablation: update copy even when tt not populated
  NO_PURGE_COPY         \* ablation: shrinker purge path disabled (copy never TRUE)

VARIABLES
  state,      \* "WILL" | "DONT" | "PURGED"
  tt,         \* "pop" | "backed" | "none"
  copy,       \* xe_tt->purgeable
  evicted,    \* vm_bo on evicted list (needs validate before GPU use)
  dontBacked, \* ghost: shrinker wrote pages of a DONTNEED BO to backup
  lost        \* ghost: contents of a WILLNEED BO were discarded

vars == <<state, tt, copy, evicted, dontBacked, lost>>

Init == state = "WILL" /\ tt = "pop" /\ copy = FALSE /\ evicted = FALSE
        /\ dontBacked = FALSE /\ lost = FALSE

SetCopy(new) ==   \* xe_bo_set_purgeable_shrinker, xe_bo.c:969-995
  IF tt = "pop" \/ MIRROR_ALWAYS
    THEN copy' = IF new = "DONT" THEN TRUE ELSE IF new = "WILL" THEN FALSE ELSE copy
    ELSE copy' = copy

MadvDont ==
  /\ state = "WILL"
  /\ state' = "DONT" /\ SetCopy("DONT")
  /\ UNCHANGED <<tt, evicted, dontBacked, lost>>

MadvWill ==
  /\ state = "DONT"
  /\ state' = "WILL" /\ SetCopy("WILL")
  /\ UNCHANGED <<tt, evicted, dontBacked, lost>>

(* xe_gpuvm_validate (xe_vm.c:357-383) -> xe_bo_validate -> populate        *)
(* (xe_ttm_tt_populate, xe_bo.c:663-691)                                    *)
Exec ==
  /\ evicted
  /\ state # "PURGED"
  /\ (VALIDATE_SKIPS_DONT => state = "WILL")
  /\ evicted' = FALSE
  /\ tt' = "pop"
  /\ lost' = (lost \/ (tt = "backed" /\ copy /\ state = "WILL"))  \* xe_bo.c:677 discards backup
  /\ copy' = IF POPULATE_FROM_STATE THEN (state = "DONT") ELSE FALSE   \* xe_bo.c:686
  /\ UNCHANGED <<state, dontBacked>>

Purge ==   \* common tail of purge: pages dropped, PTEs to be rebound
  /\ tt' = "none" /\ evicted' = TRUE
  /\ lost' = (lost \/ state = "WILL")
  /\ state' = IF state = "DONT" THEN "PURGED" ELSE state   \* xe_bo.c:1555-1557

ShrinkPurge ==   \* purge pass: xe_bo.c:1541 needs copy, 1550-1558
  /\ ~NO_PURGE_COPY
  /\ tt = "pop" /\ copy
  /\ Purge /\ UNCHANGED <<copy, dontBacked>>

ShrinkBackup ==  \* backup pass: copy TRUE -> purge, else ttm_bo_shrink writeback
  /\ tt = "pop"
  /\ IF copy /\ ~NO_PURGE_COPY
       THEN Purge /\ UNCHANGED <<copy, dontBacked>>
       ELSE /\ tt' = "backed" /\ evicted' = TRUE
            /\ dontBacked' = (dontBacked \/ state = "DONT")
            /\ UNCHANGED <<state, copy, lost>>

Evict ==   \* TTM evicts TT: xe_bo_move evict branch purges DONTNEED by state (xe_bo.c:1141)
  /\ tt = "pop" /\ ~evicted
  /\ IF state = "DONT"
       THEN /\ tt' = "none" /\ evicted' = TRUE /\ state' = "PURGED"
            /\ UNCHANGED <<copy, dontBacked, lost>>
       ELSE /\ evicted' = TRUE     \* moved to SYSTEM, pages kept
            /\ UNCHANGED <<state, tt, copy, dontBacked, lost>>

Next == MadvDont \/ MadvWill \/ Exec \/ ShrinkPurge \/ ShrinkBackup \/ Evict

Spec == Init /\ [][Next]_vars

TypeOK == state \in {"WILL","DONT","PURGED"} /\ tt \in {"pop","backed","none"}
          /\ copy \in BOOLEAN /\ evicted \in BOOLEAN

NoWillneedLoss == ~lost                       \* user promise: WILLNEED data kept
DocDontneedNotBackedUp == ~dontBacked         \* xe_shrinker.c:280, xe_bo.c:1394-1397
CopyAgrees == (tt = "pop") => (copy = (state = "DONT"))
=============================================================================
