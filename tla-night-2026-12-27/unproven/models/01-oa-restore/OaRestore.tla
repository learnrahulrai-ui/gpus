---------------------------- MODULE OaRestore ----------------------------
(***************************************************************************)
(* Candidate C1a: exec-queue timeslice after an OA "no preempt" stream.    *)
(* Model/source only, not run on hardware. Source: Linux a79543c10b20.     *)
(*                                                                         *)
(* Actors (each its own process):                                          *)
(*  Owner  - creates the exec queue; may pass TIMESLICE extension          *)
(*           (xe_exec_queue.c:238 copy class value, :873 user value)       *)
(*  Admin  - writes sysfs timeslice_duration_us (xe_hw_engine_class_sysfs  *)
(*           .c:244), changes only the class value                         *)
(*  Oa     - xe_oa_disable_preempt_timeslice (xe_oa.c:1612, sets 0) and    *)
(*           xe_oa_enable_preempt_timeslice (xe_oa.c:1596, sets class      *)
(*           value eclass->sched_props.timeslice_us, :1602)                *)
(*  Setter - guc_exec_queue_set_timeslice (xe_guc_submit.c:2366): skip if  *)
(*           equal, write q->sched_props, then add SET_SCHED_PROPS msg     *)
(*  Worker - submit_wq: register_exec_queue -> init_policies              *)
(*           (xe_guc_submit.c:1079-1089) and SET_SCHED_PROPS msg ->        *)
(*           init_policies (xe_guc_submit.c:1974-1981); reads              *)
(*           q->sched_props at run time (:524)                             *)
(*  User   - first exec makes job run -> registration                      *)
(*                                                                         *)
(* Values in us: 0 = disabled, 1000 = class value at boot (xe_hw_engine.c:552), 2000 = class value after *)
(* admin sysfs write, 5000 = owner TIMESLICE extension value (xe_exec_queue.c:873). *)
(***************************************************************************)
EXTENDS Naturals, Sequences

CONSTANTS
  UserCustom,      \* owner passes TIMESLICE extension at create
  SysfsChange,     \* admin may write sysfs once
  OaCycles,        \* number of OA enable/disable cycles
  FixSaveRestore,  \* fix: OA saves q value before 0 and restores it
  MsgAfterWrite,   \* protection: q->sched_props written before msg added
  RegInitPolicies  \* protection: init_policies at registration

NoVal == 99

VARIABLES classTs, created, qTs, ownerTs, guc, reg, submitted,
          msgs, wpc, wval, oaPc, cycles, saved, adminDone

vars == <<classTs, created, qTs, ownerTs, guc, reg, submitted,
          msgs, wpc, wval, oaPc, cycles, saved, adminDone>>

Init ==
  /\ classTs = 1000 /\ created = FALSE /\ qTs = NoVal /\ ownerTs = NoVal
  /\ guc = NoVal /\ reg = FALSE /\ submitted = FALSE
  /\ msgs = <<>> /\ wpc = "idle" /\ wval = NoVal
  /\ oaPc = "idle" /\ cycles = 0 /\ saved = NoVal /\ adminDone = FALSE

(* Owner *)
Create ==
  /\ ~created
  /\ created' = TRUE
  /\ qTs' = IF UserCustom THEN 5000 ELSE classTs
  /\ ownerTs' = IF UserCustom THEN 5000 ELSE classTs
  /\ UNCHANGED <<classTs, guc, reg, submitted, msgs, wpc, wval, oaPc, cycles, saved, adminDone>>

(* Admin *)
Sysfs ==
  /\ SysfsChange /\ ~adminDone
  /\ adminDone' = TRUE /\ classTs' = 2000
  /\ UNCHANGED <<created, qTs, ownerTs, guc, reg, submitted, msgs, wpc, wval, oaPc, cycles, saved>>

(* User exec *)
Submit ==
  /\ created /\ ~submitted /\ submitted' = TRUE
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, msgs, wpc, wval, oaPc, cycles, saved, adminDone>>

(* Oa + Setter. set_timeslice(v) = "chk" -> "w" -> "m" (or "m" -> "w" when MsgAfterWrite ablated) *)
Target(pc) == IF pc \in {"en_chk","en_a","en_b"} THEN 0
              ELSE IF FixSaveRestore THEN saved ELSE classTs

OaStart ==
  /\ created /\ oaPc = "idle" /\ cycles < OaCycles
  /\ oaPc' = "en_chk"
  /\ saved' = IF FixSaveRestore THEN qTs ELSE saved
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, submitted, msgs, wpc, wval, cycles, adminDone>>

OaStop ==
  /\ oaPc = "on" /\ oaPc' = "dis_chk"
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, submitted, msgs, wpc, wval, cycles, saved, adminDone>>

Next1(pc) == CASE pc = "en_chk" -> "en_a" [] pc = "en_a" -> "en_b" [] pc = "en_b" -> "on"
              [] pc = "dis_chk" -> "dis_a" [] pc = "dis_a" -> "dis_b" [] pc = "dis_b" -> "idle"

SetChk ==
  /\ oaPc \in {"en_chk","dis_chk"}
  /\ IF qTs = Target(oaPc)
       THEN /\ oaPc' = IF oaPc = "en_chk" THEN "on" ELSE "idle"
            /\ cycles' = IF oaPc = "dis_chk" THEN cycles + 1 ELSE cycles
       ELSE /\ oaPc' = Next1(oaPc) /\ UNCHANGED cycles
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, submitted, msgs, wpc, wval, saved, adminDone>>

\* first half: write (protected order) or msg (ablated order)
SetA ==
  /\ oaPc \in {"en_a","dis_a"}
  /\ IF MsgAfterWrite
       THEN /\ qTs' = Target(oaPc) /\ UNCHANGED msgs
       ELSE /\ msgs' = Append(msgs, "SP") /\ UNCHANGED qTs
  /\ oaPc' = Next1(oaPc)
  /\ UNCHANGED <<classTs, created, ownerTs, guc, reg, submitted, wpc, wval, cycles, saved, adminDone>>

SetB ==
  /\ oaPc \in {"en_b","dis_b"}
  /\ IF MsgAfterWrite
       THEN /\ msgs' = Append(msgs, "SP") /\ UNCHANGED qTs
       ELSE /\ qTs' = Target(oaPc) /\ UNCHANGED msgs
  /\ oaPc' = Next1(oaPc)
  /\ cycles' = IF oaPc = "dis_b" THEN cycles + 1 ELSE cycles
  /\ UNCHANGED <<classTs, created, ownerTs, guc, reg, submitted, wpc, wval, saved, adminDone>>

(* Worker on submit_wq: one item at a time *)
Register ==
  /\ wpc = "idle" /\ submitted /\ ~reg
  /\ reg' = TRUE
  /\ guc' = IF RegInitPolicies THEN qTs ELSE NoVal   \* NoVal = GuC never told
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, submitted, msgs, wpc, wval, oaPc, cycles, saved, adminDone>>

MsgTake ==
  /\ wpc = "idle" /\ msgs # <<>>
  /\ msgs' = Tail(msgs) /\ wpc' = "read"
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, submitted, wval, oaPc, cycles, saved, adminDone>>

MsgRead ==   \* init_policies reads q->sched_props (xe_guc_submit.c:524)
  /\ wpc = "read" /\ wval' = qTs /\ wpc' = "send"
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, guc, reg, submitted, msgs, oaPc, cycles, saved, adminDone>>

MsgSend ==   \* only if registered (xe_guc_submit.c:1971,1980)
  /\ wpc = "send"
  /\ guc' = IF reg THEN wval ELSE guc
  /\ wpc' = "idle"
  /\ UNCHANGED <<classTs, created, qTs, ownerTs, reg, submitted, msgs, wval, oaPc, cycles, saved, adminDone>>

Next == Create \/ Sysfs \/ Submit \/ OaStart \/ OaStop \/ SetChk \/ SetA \/ SetB
        \/ Register \/ MsgTake \/ MsgRead \/ MsgSend

Spec == Init /\ [][Next]_vars

Quiet == created /\ reg /\ msgs = <<>> /\ wpc = "idle" /\ oaPc \in {"idle","on"}

(* Promise 1: value GuC uses = value driver holds in q->sched_props *)
GucAgrees == Quiet => guc = qTs
(* Promise 2 (comment xe_oa.c:1601 "revert both to original"):
   after OA stream disabled, queue runs with value it had before OA *)
RestoreKeepsOwner == (Quiet /\ oaPc = "idle" /\ cycles > 0) => qTs = ownerTs
(* Promise 3: while OA no-preempt stream is on, GuC has 0 *)
NoPreemptHolds == (Quiet /\ oaPc = "on") => guc = 0
=============================================================================
