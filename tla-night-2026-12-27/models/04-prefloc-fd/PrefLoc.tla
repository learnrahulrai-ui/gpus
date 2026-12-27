----------------------------- MODULE PrefLoc -----------------------------
(***************************************************************************)
(* xe madvise PREFERRED_LOC: "unchanged" test compares fd number, not the  *)
(* memory the (fd, region_instance) pair names.                            *)
(* Source: Linux master a79543c10b20.                                      *)
(*  xe_madvise_details_init (xe_vm_madvise.c:455-473) resolves             *)
(*    (devmem_fd, region_instance) -> drm_pagemap via                      *)
(*    xe_drm_pagemap_from_fd (xe_svm.c:2157-2189, xe_devmem_open :2122).   *)
(*  madvise_preferred_mem_loc (xe_vm_madvise.c:96-127) skips the VMA when  *)
(*    loc->devmem_fd == op devmem_fd and migration_policy equal: then      *)
(*    loc->dpagemap is NOT replaced and PTEs are not zapped.               *)
(*  Fault handler places data by loc->dpagemap (xe_vma_resolve_pagemap,    *)
(*    xe_svm.c:1766-1783, used at :1314-1315).                             *)
(* Actors: Files (process opens/closes a device file; kernel hands out     *)
(* lowest free fd number), Madvise (ioctl), Fault (reads stored pagemap).  *)
(***************************************************************************)
EXTENDS Naturals

CONSTANTS Devs, Regions, MaxOps, FixComparePagemap, NoSkip

NONE == <<"none", 0>>
FD == 5                    \* the one fd number the process uses

VARIABLES fdt, locFd, locPm, asked, placed, nOps
vars == <<fdt, locFd, locPm, asked, placed, nOps>>

Init ==
  /\ fdt \in Devs          \* fd 5 open on some device
  /\ locFd = 0 /\ locPm = NONE   \* default: DRM_XE_PREFERRED_LOC_DEFAULT_DEVICE
  /\ asked = NONE /\ placed = NONE /\ nOps = 0

(* ---- actor: process closes fd 5 and opens another device file ---- *)
Reopen(d) ==
  /\ nOps < MaxOps /\ d \in Devs
  /\ fdt' = d /\ nOps' = nOps + 1
  /\ UNCHANGED <<locFd, locPm, asked, placed>>

(* ---- actor: madvise(PREFERRED_LOC, devmem_fd = 5, region r) ---- *)
Madvise(r) ==
  /\ nOps < MaxOps /\ r \in Regions
  /\ LET pm == <<fdt, r>>                        \* details->dpagemap
         same == IF NoSkip THEN FALSE
                 ELSE IF FixComparePagemap THEN locPm = pm ELSE locFd = FD IN
     /\ IF same
          THEN UNCHANGED <<locFd, locPm>>        \* skip_invalidation = true
          ELSE /\ locFd' = FD /\ locPm' = pm
     /\ asked' = pm
  /\ nOps' = nOps + 1
  /\ UNCHANGED <<fdt, placed>>

(* ---- actor: GPU fault on the range places data by stored pagemap ---- *)
Fault ==
  /\ locPm /= NONE
  /\ placed' = locPm
  /\ UNCHANGED <<fdt, locFd, locPm, asked, nOps>>

Next == \/ \E d \in Devs : Reopen(d)
        \/ \E r \in Regions : Madvise(r)
        \/ Fault
Spec == Init /\ [][Next]_vars

(* uAPI: madvise "is used to set memory attributes for a virtual address  *)
(* range" (xe_drm.h:2188-2189); after it returns 0, stored placement is    *)
(* the memory named by its arguments.                                     *)
StoredIsAsked == asked /= NONE => locPm = asked
=============================================================================
