------------------------------ MODULE XeHwGroup ------------------------------
(***************************************************************************)
(* xe hw engine group: execution-mode switch between faulting LR jobs and   *)
(* dma-fence jobs.  Source: Linux a79543c10b20,                             *)
(*   drivers/gpu/drm/xe/xe_hw_engine_group.c (whole file)                   *)
(*   drivers/gpu/drm/xe/xe_exec.c:214-223, 366-371, 390-392                 *)
(*   drivers/gpu/drm/xe/xe_exec_queue.c:1500-1503, 1696-1697                *)
(*                                                                         *)
(* Actors, each its own process:                                           *)
(*   ED(d)  exec ioctl on a dma-fence VM (non-LR), one per dma queue d       *)
(*   PF     exec ioctl on a preempt-fence-mode VM (LR, not fault mode)       *)
(*   FQ     fault-mode exec queue: create (add_exec_queue), NEF execs        *)
(*          (push job, then queue resume_work, no mode_sem), destroy (del)  *)
(*   W      resume_work item on resume_wq (non-reentrant, PENDING bit)      *)
(*   DJ(d), DEP(d), FJ   environment: dma job completes, in-fence signals,  *)
(*          faulting job finishes while on hardware                         *)
(*                                                                         *)
(* GuC suspend()+suspend_wait() are folded into one step taken under the    *)
(* write lock (both are called under it, xe_hw_engine_group.c:251,268);     *)
(* resume() is one step.  Kill/ban/wedge/suspend-error paths not modelled  *)
(* (banned kind).                                                          *)
(*                                                                         *)
(* Ablation switches (TRUE = code as in source):                           *)
(*   WAIT_DMA        W waits for dma jobs before LR      (:336-367, :384)   *)
(*   ADD_SUSPEND     add_exec_queue suspends in DMA mode (:153-171)         *)
(*   SWITCH_QUEUE_W  switch to DMA queues resume_work    (:279-280)         *)
(*   EXEC_QUEUE_W    fault exec queues resume_work       (xe_exec.c:370)    *)
(*   HASDEPS_SLOW    slow path waits in-fences first     (:237-238,:445-453)*)
(*   FAST_DEPS_FIX   (not in source) fast path also waits in-fences first   *)
(*   PF_IN_LIST      (not in source) PF queue on group list, W waits for its *)
(*                   job like a dma queue (:146-147 removed)                 *)
(*   PF_AS_LR        (not in source) find_exec_mode returns LR for PF VM     *)
(*                   (:479 tests xe_vm_in_lr_mode), PF exec skips mode_sem   *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets, Sequences, TLC

CONSTANTS WAIT_DMA, ADD_SUSPEND, SWITCH_QUEUE_W, EXEC_QUEUE_W, HASDEPS_SLOW,
          FAST_DEPS_FIX, WITH_PF, F_FIRST, NEF, DQ, DEPS_ALLOWED,
          PF_IN_LIST, PF_AS_LR

(* --algorithm group {
variables
  mode = "LR",                 \* group->cur_mode
  readers = {}, writer = "none",   \* group->mode_sem
  finlist = FALSE,             \* fault queue F on group->exec_queue_list
  fsusp = FALSE,               \* F->lr.suspended
  fwork = FALSE,               \* F has an unfinished job
  djob = [d \in DQ |-> "none"],    \* none / wait (in-fence unsignalled) / run / done
  dep  = [d \in DQ |-> "sig"],     \* in-fence of that exec
  pfjob = "none",              \* PF job: none / run (long-running, never ends)
  wpending = FALSE,            \* WORK_STRUCT_PENDING of resume_work
  fcreated = FALSE;

define {
  Q(s)      == CHOOSE d \in DQ : s = "j" \o d \/ s = "s" \o d
  FOnHW     == finlist /\ ~fsusp /\ fwork
  DmaRun    == \E d \in DQ : djob[d] = "run"
  Holds(p)  == p \in readers \/ writer = p
  \* --- safety: modes exclusive on hardware (xe_hw_engine_group_types.h:42-45)
  ExclDMA   == ~(FOnHW /\ DmaRun)
  \* same promise for the job that find_exec_mode() classes as DMA_FENCE
  ExclPF    == ~(FOnHW /\ pfjob = "run")
  \* --- promise of commit 4ac9048d05: faulting queues are not kept off the
  \* hardware for a dma-fence submission that is not ready to run
  NoHoldForUnready ==
     ~( finlist /\ fsusp /\ fwork
        /\ (\E d \in DQ : djob[d] = "wait")
        /\ ~DmaRun
        /\ \A d \in DQ : ~Holds(d)
        /\ ~(WITH_PF /\ Holds("pf")) )
  \* F with work kept off hardware although no dma-fence job exists or is
  \* being submitted (meaningful only with DQ = {})
  NoSuspendWithoutDma == ~(finlist /\ fsusp /\ fwork) \/ \E d \in DQ : TRUE
  TypeOK == mode \in {"LR","DMA"} /\ writer \in DQ \cup {"none","w","fq","pf"}
}

\* ---------------------------------------------------------------- W
fair+ process (W = "w")
variables prev = "LR";
{
w0: while (TRUE) {
w1:   await wpending; wpending := FALSE;          \* worker starts: PENDING cleared
w2:   await writer = "none";                      \* down_read_interruptible :426
      prev := mode;                               \* :431
      if (mode = "LR") {
        readers := readers \cup {"w"};
      } else {                                    \* up_read :434 (same step)
w3:     await writer = "none" /\ readers = {};    \* down_write_killable :436
        writer := "w";
w4:     if (mode # "LR") {                        \* :440
          if (WAIT_DMA) {                         \* :384 wait_for_dma_fence_jobs
            await \A d \in DQ : djob[d] \in {"none","done"};
            if (PF_IN_LIST) { await pfjob # "run" };   \* LR job: never ends
          };
          mode := "LR";                           \* :391
        };
w5:     writer := "none"; readers := readers \cup {"w"};  \* downgrade_write :456
      };
w6:   if (prev # "LR" /\ finlist /\ fsusp) {     \* :32-49
        fsusp := FALSE;                           \* resume()
      };
w7:   readers := readers \ {"w"};                 \* put :52
    }
}

\* ---------------------------------------------------------------- ED(d)
fair+ process (ED \in DQ)
variables hasDeps = FALSE;
{
e0: with (h \in DEPS_ALLOWED) { hasDeps := h; dep[self] := IF h THEN "unsig" ELSE "sig" };
    if (F_FIRST) { await fcreated };
e1: await writer = "none";                        \* down_read_interruptible :426
    if (mode = "DMA" /\ ~(FAST_DEPS_FIX /\ hasDeps /\ finlist)) {
      readers := readers \cup {self};            \* fast path: keep read lock
      goto e7;
    } else if (mode = "DMA") {
      goto e6;                                    \* hypothetical fix: drop, wait, retry
    } else {                                      \* up_read :434 (same step)
e2:   await writer = "none" /\ readers = {};      \* retry: down_write_killable :436
      writer := self;
e3:   if (mode # "DMA") {                         \* :440
        if (HASDEPS_SLOW /\ hasDeps /\ finlist) { \* -EAGAIN :237-238
          writer := "none";                       \* :443
e4:       await dep[self] = "sig";                \* wait_syncs :448
          hasDeps := FALSE;                       \* :452
          goto e2;
        } else {
          if (finlist) {                          \* suspend_faulting_lr_jobs
            fsusp := TRUE;
            if (SWITCH_QUEUE_W) { wpending := TRUE };   \* :280
          };
          mode := "DMA";                          \* :391
        };
      } else if (FAST_DEPS_FIX /\ hasDeps /\ finlist) {
        writer := "none";                         \* hypothetical fix, retry path :440
        goto e4;
      };
e5:   writer := "none"; readers := readers \cup {self};   \* downgrade :456
      goto e7;
    };
e6: await dep[self] = "sig"; hasDeps := FALSE;
    goto e1;
e7: djob[self] := IF dep[self] = "sig" THEN "run" ELSE "wait";  \* job push + last_fence_set
e8: readers := readers \ {self};                  \* xe_hw_engine_group_put xe_exec.c:392
}

\* ---------------------------------------------------------------- PF exec
\* find_exec_mode() says DMA_FENCE (:476-483), add_exec_queue() never lists it (:146-147)
fair+ process (PF = "pf")
{
p0: if (~WITH_PF) { goto pend } else if (F_FIRST) { await fcreated };
pa: if (PF_AS_LR) { goto p7 };                   \* no get_mode, xe_exec.c:217
p1: await writer = "none";
    if (mode = "DMA") {
      readers := readers \cup {"pf"};
    } else {
p2:   await writer = "none" /\ readers = {};
      writer := "pf";
p3:   if (mode # "DMA") {
        if (finlist) {
          fsusp := TRUE;
          if (SWITCH_QUEUE_W) { wpending := TRUE };
        };
        mode := "DMA";
      };
p5:   writer := "none"; readers := readers \cup {"pf"};
    };
p7: pfjob := "run";
p8: readers := readers \ {"pf"};
pend: skip;
}

\* ---------------------------------------------------------------- FQ
fair+ process (FQ = "fq")
variables n = 0;
{
f0: await writer = "none" /\ readers = {};        \* add_exec_queue :149
    writer := "fq";
f1: if (mode = "DMA" /\ ADD_SUSPEND) {            \* :153-171
      fsusp := TRUE;
      wpending := TRUE;                           \* :170
    };
    finlist := TRUE; fcreated := TRUE;            \* :173
    writer := "none";
f2: while (n < NEF) {
f3:   fwork := TRUE;                              \* xe_sched_job_push xe_exec.c:364
f4:   if (EXEC_QUEUE_W) { wpending := TRUE };     \* xe_exec.c:370-371
      n := n + 1;
    };
}

\* ---------------------------------------------------------------- environment
fair process (DJ \in {"j" \o d : d \in DQ})
{ dj: with (d = Q(self)) { await djob[d] = "run"; djob[d] := "done" } }

fair process (DEP \in {"s" \o d : d \in DQ})
{ dp: with (d = Q(self)) { await dep[d] = "unsig";
      dep[d] := "sig";
      djob[d] := IF djob[d] = "wait" THEN "run" ELSE djob[d] } }

fair process (FJ = "fj")
{ fj: while (TRUE) { await FOnHW; fwork := FALSE; } }

} *)
\* BEGIN TRANSLATION
VARIABLES pc, mode, readers, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
          wpending, fcreated

(* define statement *)
Q(s)      == CHOOSE d \in DQ : s = "j" \o d \/ s = "s" \o d
FOnHW     == finlist /\ ~fsusp /\ fwork
DmaRun    == \E d \in DQ : djob[d] = "run"
Holds(p)  == p \in readers \/ writer = p

ExclDMA   == ~(FOnHW /\ DmaRun)

ExclPF    == ~(FOnHW /\ pfjob = "run")


NoHoldForUnready ==
   ~( finlist /\ fsusp /\ fwork
      /\ (\E d \in DQ : djob[d] = "wait")
      /\ ~DmaRun
      /\ \A d \in DQ : ~Holds(d)
      /\ ~(WITH_PF /\ Holds("pf")) )


NoSuspendWithoutDma == ~(finlist /\ fsusp /\ fwork) \/ \E d \in DQ : TRUE
TypeOK == mode \in {"LR","DMA"} /\ writer \in DQ \cup {"none","w","fq","pf"}

VARIABLES prev, hasDeps, n

vars == << pc, mode, readers, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
           wpending, fcreated, prev, hasDeps, n >>

ProcSet == {"w"} \cup (DQ) \cup {"pf"} \cup {"fq"} \cup ({"j" \o d : d \in DQ}) \cup ({"s" \o d : d \in DQ}) \cup {"fj"}

Init == (* Global variables *)
        /\ mode = "LR"
        /\ readers = {}
        /\ writer = "none"
        /\ finlist = FALSE
        /\ fsusp = FALSE
        /\ fwork = FALSE
        /\ djob = [d \in DQ |-> "none"]
        /\ dep = [d \in DQ |-> "sig"]
        /\ pfjob = "none"
        /\ wpending = FALSE
        /\ fcreated = FALSE
        (* Process W *)
        /\ prev = "LR"
        (* Process ED *)
        /\ hasDeps = [self \in DQ |-> FALSE]
        (* Process FQ *)
        /\ n = 0
        /\ pc = [self \in ProcSet |-> CASE self = "w" -> "w0"
                                        [] self \in DQ -> "e0"
                                        [] self = "pf" -> "p0"
                                        [] self = "fq" -> "f0"
                                        [] self \in {"j" \o d : d \in DQ} -> "dj"
                                        [] self \in {"s" \o d : d \in DQ} -> "dp"
                                        [] self = "fj" -> "fj"]

w0 == /\ pc["w"] = "w0"
      /\ pc' = [pc EXCEPT !["w"] = "w1"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, wpending, fcreated, prev, hasDeps, n >>

w1 == /\ pc["w"] = "w1"
      /\ wpending
      /\ wpending' = FALSE
      /\ pc' = [pc EXCEPT !["w"] = "w2"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, fcreated, prev, hasDeps, n >>

w2 == /\ pc["w"] = "w2"
      /\ writer = "none"
      /\ prev' = mode
      /\ IF mode = "LR"
            THEN /\ readers' = (readers \cup {"w"})
                 /\ pc' = [pc EXCEPT !["w"] = "w6"]
            ELSE /\ pc' = [pc EXCEPT !["w"] = "w3"]
                 /\ UNCHANGED readers
      /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, hasDeps, n >>

w3 == /\ pc["w"] = "w3"
      /\ writer = "none" /\ readers = {}
      /\ writer' = "w"
      /\ pc' = [pc EXCEPT !["w"] = "w4"]
      /\ UNCHANGED << mode, readers, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

w4 == /\ pc["w"] = "w4"
      /\ IF mode # "LR"
            THEN /\ IF WAIT_DMA
                       THEN /\ \A d \in DQ : djob[d] \in {"none","done"}
                            /\ IF PF_IN_LIST
                                  THEN /\ pfjob # "run"
                                  ELSE /\ TRUE
                       ELSE /\ TRUE
                 /\ mode' = "LR"
            ELSE /\ TRUE
                 /\ mode' = mode
      /\ pc' = [pc EXCEPT !["w"] = "w5"]
      /\ UNCHANGED << readers, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

w5 == /\ pc["w"] = "w5"
      /\ writer' = "none"
      /\ readers' = (readers \cup {"w"})
      /\ pc' = [pc EXCEPT !["w"] = "w6"]
      /\ UNCHANGED << mode, finlist, fsusp, fwork, djob, dep, pfjob, wpending, 
                      fcreated, prev, hasDeps, n >>

w6 == /\ pc["w"] = "w6"
      /\ IF prev # "LR" /\ finlist /\ fsusp
            THEN /\ fsusp' = FALSE
            ELSE /\ TRUE
                 /\ fsusp' = fsusp
      /\ pc' = [pc EXCEPT !["w"] = "w7"]
      /\ UNCHANGED << mode, readers, writer, finlist, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

w7 == /\ pc["w"] = "w7"
      /\ readers' = readers \ {"w"}
      /\ pc' = [pc EXCEPT !["w"] = "w0"]
      /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

W == w0 \/ w1 \/ w2 \/ w3 \/ w4 \/ w5 \/ w6 \/ w7

e0(self) == /\ pc[self] = "e0"
            /\ \E h \in DEPS_ALLOWED:
                 /\ hasDeps' = [hasDeps EXCEPT ![self] = h]
                 /\ dep' = [dep EXCEPT ![self] = IF h THEN "unsig" ELSE "sig"]
            /\ IF F_FIRST
                  THEN /\ fcreated
                  ELSE /\ TRUE
            /\ pc' = [pc EXCEPT ![self] = "e1"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, 
                            pfjob, wpending, fcreated, prev, n >>

e1(self) == /\ pc[self] = "e1"
            /\ writer = "none"
            /\ IF mode = "DMA" /\ ~(FAST_DEPS_FIX /\ hasDeps[self] /\ finlist)
                  THEN /\ readers' = (readers \cup {self})
                       /\ pc' = [pc EXCEPT ![self] = "e7"]
                  ELSE /\ IF mode = "DMA"
                             THEN /\ pc' = [pc EXCEPT ![self] = "e6"]
                             ELSE /\ pc' = [pc EXCEPT ![self] = "e2"]
                       /\ UNCHANGED readers
            /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

e2(self) == /\ pc[self] = "e2"
            /\ writer = "none" /\ readers = {}
            /\ writer' = self
            /\ pc' = [pc EXCEPT ![self] = "e3"]
            /\ UNCHANGED << mode, readers, finlist, fsusp, fwork, djob, dep, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

e3(self) == /\ pc[self] = "e3"
            /\ IF mode # "DMA"
                  THEN /\ IF HASDEPS_SLOW /\ hasDeps[self] /\ finlist
                             THEN /\ writer' = "none"
                                  /\ pc' = [pc EXCEPT ![self] = "e4"]
                                  /\ UNCHANGED << mode, fsusp, wpending >>
                             ELSE /\ IF finlist
                                        THEN /\ fsusp' = TRUE
                                             /\ IF SWITCH_QUEUE_W
                                                   THEN /\ wpending' = TRUE
                                                   ELSE /\ TRUE
                                                        /\ UNCHANGED wpending
                                        ELSE /\ TRUE
                                             /\ UNCHANGED << fsusp, wpending >>
                                  /\ mode' = "DMA"
                                  /\ pc' = [pc EXCEPT ![self] = "e5"]
                                  /\ UNCHANGED writer
                  ELSE /\ IF FAST_DEPS_FIX /\ hasDeps[self] /\ finlist
                             THEN /\ writer' = "none"
                                  /\ pc' = [pc EXCEPT ![self] = "e4"]
                             ELSE /\ pc' = [pc EXCEPT ![self] = "e5"]
                                  /\ UNCHANGED writer
                       /\ UNCHANGED << mode, fsusp, wpending >>
            /\ UNCHANGED << readers, finlist, fwork, djob, dep, pfjob, 
                            fcreated, prev, hasDeps, n >>

e4(self) == /\ pc[self] = "e4"
            /\ dep[self] = "sig"
            /\ hasDeps' = [hasDeps EXCEPT ![self] = FALSE]
            /\ pc' = [pc EXCEPT ![self] = "e2"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, 
                            dep, pfjob, wpending, fcreated, prev, n >>

e5(self) == /\ pc[self] = "e5"
            /\ writer' = "none"
            /\ readers' = (readers \cup {self})
            /\ pc' = [pc EXCEPT ![self] = "e7"]
            /\ UNCHANGED << mode, finlist, fsusp, fwork, djob, dep, pfjob, 
                            wpending, fcreated, prev, hasDeps, n >>

e6(self) == /\ pc[self] = "e6"
            /\ dep[self] = "sig"
            /\ hasDeps' = [hasDeps EXCEPT ![self] = FALSE]
            /\ pc' = [pc EXCEPT ![self] = "e1"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, 
                            dep, pfjob, wpending, fcreated, prev, n >>

e7(self) == /\ pc[self] = "e7"
            /\ djob' = [djob EXCEPT ![self] = IF dep[self] = "sig" THEN "run" ELSE "wait"]
            /\ pc' = [pc EXCEPT ![self] = "e8"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, dep, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

e8(self) == /\ pc[self] = "e8"
            /\ readers' = readers \ {self}
            /\ pc' = [pc EXCEPT ![self] = "Done"]
            /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

ED(self) == e0(self) \/ e1(self) \/ e2(self) \/ e3(self) \/ e4(self)
               \/ e5(self) \/ e6(self) \/ e7(self) \/ e8(self)

p0 == /\ pc["pf"] = "p0"
      /\ IF ~WITH_PF
            THEN /\ pc' = [pc EXCEPT !["pf"] = "pend"]
            ELSE /\ IF F_FIRST
                       THEN /\ fcreated
                       ELSE /\ TRUE
                 /\ pc' = [pc EXCEPT !["pf"] = "pa"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, wpending, fcreated, prev, hasDeps, n >>

pa == /\ pc["pf"] = "pa"
      /\ IF PF_AS_LR
            THEN /\ pc' = [pc EXCEPT !["pf"] = "p7"]
            ELSE /\ pc' = [pc EXCEPT !["pf"] = "p1"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, wpending, fcreated, prev, hasDeps, n >>

p1 == /\ pc["pf"] = "p1"
      /\ writer = "none"
      /\ IF mode = "DMA"
            THEN /\ readers' = (readers \cup {"pf"})
                 /\ pc' = [pc EXCEPT !["pf"] = "p7"]
            ELSE /\ pc' = [pc EXCEPT !["pf"] = "p2"]
                 /\ UNCHANGED readers
      /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

p2 == /\ pc["pf"] = "p2"
      /\ writer = "none" /\ readers = {}
      /\ writer' = "pf"
      /\ pc' = [pc EXCEPT !["pf"] = "p3"]
      /\ UNCHANGED << mode, readers, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

p3 == /\ pc["pf"] = "p3"
      /\ IF mode # "DMA"
            THEN /\ IF finlist
                       THEN /\ fsusp' = TRUE
                            /\ IF SWITCH_QUEUE_W
                                  THEN /\ wpending' = TRUE
                                  ELSE /\ TRUE
                                       /\ UNCHANGED wpending
                       ELSE /\ TRUE
                            /\ UNCHANGED << fsusp, wpending >>
                 /\ mode' = "DMA"
            ELSE /\ TRUE
                 /\ UNCHANGED << mode, fsusp, wpending >>
      /\ pc' = [pc EXCEPT !["pf"] = "p5"]
      /\ UNCHANGED << readers, writer, finlist, fwork, djob, dep, pfjob, 
                      fcreated, prev, hasDeps, n >>

p5 == /\ pc["pf"] = "p5"
      /\ writer' = "none"
      /\ readers' = (readers \cup {"pf"})
      /\ pc' = [pc EXCEPT !["pf"] = "p7"]
      /\ UNCHANGED << mode, finlist, fsusp, fwork, djob, dep, pfjob, wpending, 
                      fcreated, prev, hasDeps, n >>

p7 == /\ pc["pf"] = "p7"
      /\ pfjob' = "run"
      /\ pc' = [pc EXCEPT !["pf"] = "p8"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      wpending, fcreated, prev, hasDeps, n >>

p8 == /\ pc["pf"] = "p8"
      /\ readers' = readers \ {"pf"}
      /\ pc' = [pc EXCEPT !["pf"] = "pend"]
      /\ UNCHANGED << mode, writer, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

pend == /\ pc["pf"] = "pend"
        /\ TRUE
        /\ pc' = [pc EXCEPT !["pf"] = "Done"]
        /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, 
                        dep, pfjob, wpending, fcreated, prev, hasDeps, n >>

PF == p0 \/ pa \/ p1 \/ p2 \/ p3 \/ p5 \/ p7 \/ p8 \/ pend

f0 == /\ pc["fq"] = "f0"
      /\ writer = "none" /\ readers = {}
      /\ writer' = "fq"
      /\ pc' = [pc EXCEPT !["fq"] = "f1"]
      /\ UNCHANGED << mode, readers, finlist, fsusp, fwork, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

f1 == /\ pc["fq"] = "f1"
      /\ IF mode = "DMA" /\ ADD_SUSPEND
            THEN /\ fsusp' = TRUE
                 /\ wpending' = TRUE
            ELSE /\ TRUE
                 /\ UNCHANGED << fsusp, wpending >>
      /\ finlist' = TRUE
      /\ fcreated' = TRUE
      /\ writer' = "none"
      /\ pc' = [pc EXCEPT !["fq"] = "f2"]
      /\ UNCHANGED << mode, readers, fwork, djob, dep, pfjob, prev, hasDeps, n >>

f2 == /\ pc["fq"] = "f2"
      /\ IF n < NEF
            THEN /\ pc' = [pc EXCEPT !["fq"] = "f3"]
            ELSE /\ pc' = [pc EXCEPT !["fq"] = "Done"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, wpending, fcreated, prev, hasDeps, n >>

f3 == /\ pc["fq"] = "f3"
      /\ fwork' = TRUE
      /\ pc' = [pc EXCEPT !["fq"] = "f4"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

f4 == /\ pc["fq"] = "f4"
      /\ IF EXEC_QUEUE_W
            THEN /\ wpending' = TRUE
            ELSE /\ TRUE
                 /\ UNCHANGED wpending
      /\ n' = n + 1
      /\ pc' = [pc EXCEPT !["fq"] = "f2"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, djob, dep, 
                      pfjob, fcreated, prev, hasDeps >>

FQ == f0 \/ f1 \/ f2 \/ f3 \/ f4

dj(self) == /\ pc[self] = "dj"
            /\ LET d == Q(self) IN
                 /\ djob[d] = "run"
                 /\ djob' = [djob EXCEPT ![d] = "done"]
            /\ pc' = [pc EXCEPT ![self] = "Done"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, dep, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

DJ(self) == dj(self)

dp(self) == /\ pc[self] = "dp"
            /\ LET d == Q(self) IN
                 /\ dep[d] = "unsig"
                 /\ dep' = [dep EXCEPT ![d] = "sig"]
                 /\ djob' = [djob EXCEPT ![d] = IF djob[d] = "wait" THEN "run" ELSE djob[d]]
            /\ pc' = [pc EXCEPT ![self] = "Done"]
            /\ UNCHANGED << mode, readers, writer, finlist, fsusp, fwork, 
                            pfjob, wpending, fcreated, prev, hasDeps, n >>

DEP(self) == dp(self)

fj == /\ pc["fj"] = "fj"
      /\ FOnHW
      /\ fwork' = FALSE
      /\ pc' = [pc EXCEPT !["fj"] = "fj"]
      /\ UNCHANGED << mode, readers, writer, finlist, fsusp, djob, dep, pfjob, 
                      wpending, fcreated, prev, hasDeps, n >>

FJ == fj

Next == W \/ PF \/ FQ \/ FJ
           \/ (\E self \in DQ: ED(self))
           \/ (\E self \in {"j" \o d : d \in DQ}: DJ(self))
           \/ (\E self \in {"s" \o d : d \in DQ}: DEP(self))

Spec == /\ Init /\ [][Next]_vars
        /\ SF_vars(W)
        /\ \A self \in DQ : SF_vars(ED(self))
        /\ SF_vars(PF)
        /\ SF_vars(FQ)
        /\ \A self \in {"j" \o d : d \in DQ} : WF_vars(DJ(self))
        /\ \A self \in {"s" \o d : d \in DQ} : WF_vars(DEP(self))
        /\ WF_vars(FJ)

\* END TRANSLATION

\* liveness: no suspended faulting queue with work stays suspended forever
NoLostWakeup == (finlist /\ fsusp /\ fwork) ~> (~fsusp \/ ~finlist)
\* no starvation: every exec ioctl and the fault queue finish their work
ExecsFinish == <>(\A d \in DQ : pc[d] = "Done")
FaultWorkDone == <>[](pc["fq"] = "Done" => ~fwork)
=============================================================================
