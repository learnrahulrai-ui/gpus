--------------------------- MODULE PendingDisable ---------------------------
(***************************************************************************)
(* xe GuC submission for one exec queue: a suspend/resume user (preempt    *)
(* fences), DRM scheduler messages, a teardown worker, GuC firmware and    *)
(* G2H handler.                                                            *)
(*                                                                         *)
(* Models drivers/gpu/drm/xe/xe_guc_submit.c at three points in history:   *)
(*                                                                         *)
(*   LEVEL 0  parent of ddb106d2120 "drm/xe/guc_submit: fix race around    *)
(*            pending_disable" (2024-11-22). Teardown worker is            *)
(*            xe_guc_exec_queue_lr_cleanup().                              *)
(*   LEVEL 1  ddb106d2120 applied: suspend and lr_cleanup also wait for    *)
(*            pending_disable before sending their own disable.            *)
(*   LEVEL 2  drm-xe-next 7a89d49b66e (2026-12-18), which contains         *)
(*            3ecbac2365b "drm/xe/guc: Do not attribute a TDR disable to   *)
(*            a pending suspend". lr_cleanup is gone (ddb5cf9b90c);        *)
(*            teardown is guc_exec_queue_timedout_job() followed by a      *)
(*            CLEANUP scheduler message.                                   *)
(*                                                                         *)
(* No bug is written into this spec. Each action copies conditions from    *)
(* one C function; TLC finds the bugs.                                     *)
(*                                                                         *)
(*   guc_exec_queue_suspend()           RequestSuspend                     *)
(*   guc_exec_queue_resume()            RequestResume                      *)
(*   guc_exec_queue_process_msg()       ProcessMsg, SuspendSend, CleanSend *)
(*   xe_guc_exec_queue_lr_cleanup()     TearStart, TearSend, TearFinish    *)
(*   guc_exec_queue_timedout_job()      TearStart, TearSend, TearFinish,   *)
(*                                      TearRestart                        *)
(*   GuC firmware                       GuC                                *)
(*   xe_guc_sched_done_handler(),                                          *)
(*   xe_guc_deregister_done_handler()   Handler                            *)
(*                                                                         *)
(* Every H2G carries a ghost tag naming its sender and GuC copies it into  *)
(* its reply. Real messages carry only a guc_id; no driver action reads    *)
(* the tag. It lets properties say "whose disable has GuC acknowledged".   *)
(***************************************************************************)
EXTENDS Naturals, Sequences

CONSTANTS LEVEL,     \* 0, 1 or 2, see above
          MaxSusp,   \* bound on suspend requests (state space)
          MaxRes     \* bound on resume requests

VARIABLES
    registered, enabled, destroyed, banned, suspended,
    pendEnable, pendDisable, suspendPending,
    cnt,          \* suspend refcount, 0 or 1
    mq,           \* scheduler message list: "SUSPEND" | "RESUME" | "CLEANUP"
    spc,          \* "none" | "susp" | "clean": head message blocked in a wait
    tpc,          \* teardown: "idle" | "wait" | "sent" | "restart" | "done"
    h2g, g2h,     \* in-order channels to and from GuC, records [m, who]
    sent, acked,  \* ghost: senders whose disable went out / was answered
    err,          \* driver errors and failed debug asserts seen
    nSusp, nRes

vars == <<registered, enabled, destroyed, banned, suspended, pendEnable,
          pendDisable, suspendPending, cnt, mq, spc, tpc, h2g, g2h, sent,
          acked, err, nSusp, nRes>>

Msg(m, who) == [m |-> m, who |-> who]

\* teardown sender: lr_cleanup sends disable+deregister, TDR a plain disable
Tear == IF LEVEL = 2 THEN "tdr" ELSE "clean"

Init ==
    /\ registered = TRUE /\ enabled = TRUE /\ destroyed = FALSE
    /\ banned = FALSE /\ suspended = FALSE
    /\ pendEnable = FALSE /\ pendDisable = FALSE /\ suspendPending = FALSE
    /\ cnt = 0 /\ mq = <<>> /\ spc = "none" /\ tpc = "idle"
    /\ h2g = <<>> /\ g2h = <<>> /\ sent = {} /\ acked = {} /\ err = {}
    /\ nSusp = 0 /\ nRes = 0

\* Scheduler messages run unless teardown has stopped submission. LEVEL 2
\* restarts submission at the end of the TDR.
SchedRunning == tpc = "idle" \/ (LEVEL = 2 /\ tpc = "done")

\* guc_exec_queue_allowed_to_change_state()
Allowed == registered /\ ~destroyed /\ ~banned

Assert(c, what) == IF c THEN err ELSE err \cup {what}

-----------------------------------------------------------------------------
(* guc_exec_queue_suspend(): refused once banned; on 0->1 queue SUSPEND    *)
(* and set suspend_pending.                                                *)
RequestSuspend ==
    /\ nSusp < MaxSusp /\ ~banned /\ cnt = 0
    /\ cnt' = 1 /\ mq' = Append(mq, "SUSPEND")
    /\ suspendPending' = TRUE /\ nSusp' = nSusp + 1
    /\ UNCHANGED <<registered, enabled, destroyed, banned, suspended,
                   pendEnable, pendDisable, spc, tpc, h2g, g2h, sent, acked,
                   err, nRes>>

(* guc_exec_queue_resume(): callers resume only after their suspend fence  *)
(* signalled; on 1->0 queue RESUME unless the queue is torn down.          *)
RequestResume ==
    /\ nRes < MaxRes /\ cnt = 1 /\ ~suspendPending
    /\ cnt' = 0
    /\ mq' = IF banned THEN mq ELSE Append(mq, "RESUME")
    /\ nRes' = nRes + 1
    /\ UNCHANGED <<registered, enabled, destroyed, banned, suspended,
                   pendEnable, pendDisable, suspendPending, spc, tpc, h2g,
                   g2h, sent, acked, err, nSusp>>

(* Scheduler runs head message.                                            *)
ProcessMsg ==
    /\ mq /= <<>> /\ spc = "none" /\ SchedRunning
    /\ CASE Head(mq) = "SUSPEND" ->
              \* __guc_exec_queue_process_msg_suspend()
              IF Allowed /\ ~suspended /\ enabled
              THEN /\ spc' = "susp"           \* blocks in wait_event
                   /\ UNCHANGED <<mq, suspended, enabled, pendEnable,
                                  suspendPending, h2g, err>>
              ELSE /\ mq' = Tail(mq)
                   /\ IF suspendPending       \* suspend_fence_signal()
                      THEN /\ suspended' = TRUE
                           /\ suspendPending' = FALSE
                      ELSE UNCHANGED <<suspended, suspendPending>>
                   /\ UNCHANGED <<spc, enabled, pendEnable, h2g, err>>
         [] Head(mq) = "RESUME" ->
              \* __guc_exec_queue_process_msg_resume(), enable_scheduling()
              /\ mq' = Tail(mq)
              /\ suspended' = FALSE
              /\ IF Allowed /\ ~enabled
                 THEN /\ enabled' = TRUE /\ pendEnable' = TRUE
                      /\ h2g' = Append(h2g, Msg("enable", "res"))
                 ELSE UNCHANGED <<enabled, pendEnable, h2g>>
              /\ UNCHANGED <<spc, suspendPending, err>>
         [] Head(mq) = "CLEANUP" ->
              \* __guc_exec_queue_process_msg_cleanup(): registered queue
              \* goes to disable_scheduling_deregister(), which waits
              IF registered
              THEN /\ spc' = "clean"
                   /\ UNCHANGED <<mq, suspended, enabled, pendEnable,
                                  suspendPending, h2g, err>>
              ELSE /\ mq' = Tail(mq)
                   /\ UNCHANGED <<spc, suspended, enabled, pendEnable,
                                  suspendPending, h2g, err>>
    /\ UNCHANGED <<registered, destroyed, banned, pendDisable, cnt, tpc, g2h,
                   sent, acked, nSusp, nRes>>

(* SUSPEND, after wait_event(resume_time != RESUME_PENDING                 *)
(* [&& !pending_disable]): disable_scheduling(q, false).                   *)
SuspendSend ==
    /\ spc = "susp"
    /\ ~pendEnable
    /\ LEVEL >= 1 => ~pendDisable
    /\ spc' = "none"
    /\ mq' = Tail(mq)
    /\ suspended' = TRUE
    /\ enabled' = FALSE
    /\ pendDisable' = TRUE
    /\ err' = Assert(~pendDisable, "assert !pending_disable")
    /\ h2g' = Append(h2g, Msg("disable", "susp"))
    /\ sent' = sent \cup {"susp"}
    /\ UNCHANGED <<registered, destroyed, banned, pendEnable, suspendPending,
                   cnt, tpc, g2h, acked, nSusp, nRes>>

(* CLEANUP (LEVEL 2), after waiting for !pending_enable &&                 *)
(* !pending_disable: disable_scheduling_deregister() sends a DISABLE.      *)
CleanSend ==
    /\ spc = "clean"
    /\ ~pendEnable /\ ~pendDisable
    /\ spc' = "none"
    /\ mq' = Tail(mq)
    /\ enabled' = FALSE
    /\ pendDisable' = TRUE
    /\ destroyed' = TRUE
    /\ h2g' = Append(h2g, Msg("disable", "clean"))
    /\ sent' = sent \cup {"clean"}
    /\ UNCHANGED <<registered, banned, suspended, pendEnable, suspendPending,
                   cnt, tpc, g2h, acked, err, nSusp, nRes>>

-----------------------------------------------------------------------------
(* Teardown begins: xe_sched_submission_stop() waits for a running message *)
(* handler, then the queue is banned. LEVEL 0/1 lr_cleanup always sends a  *)
(* disable; LEVEL 2 TDR sends one only if enabled or pending_disable.      *)
TearStart ==
    /\ tpc = "idle" /\ spc = "none"
    /\ registered /\ ~destroyed
    /\ banned' = TRUE
    /\ tpc' = IF LEVEL < 2 \/ enabled \/ pendDisable THEN "wait" ELSE "restart"
    /\ UNCHANGED <<registered, enabled, destroyed, suspended, pendEnable,
                   pendDisable, suspendPending, cnt, mq, spc, h2g, g2h, sent,
                   acked, err, nSusp, nRes>>

(* LEVEL 0/1: disable_scheduling_deregister(), marks destroyed.            *)
(* LEVEL 2:   disable_scheduling(), queue not destroyed yet.               *)
TearSend ==
    /\ tpc = "wait"
    /\ ~pendEnable
    /\ LEVEL >= 1 => ~pendDisable
    /\ enabled' = FALSE
    /\ pendDisable' = TRUE
    /\ destroyed' = IF LEVEL < 2 THEN TRUE ELSE destroyed
    /\ err' = Assert(LEVEL < 2 \/ ~pendDisable, "assert !pending_disable")
    /\ h2g' = Append(h2g, Msg("disable", Tear))
    /\ sent' = sent \cup {Tear}
    /\ tpc' = "sent"
    /\ UNCHANGED <<registered, banned, suspended, pendEnable, suspendPending,
                   cnt, mq, spc, g2h, acked, nSusp, nRes>>

(* "Must wait for scheduling to be disabled before signalling any fences". *)
TearFinish ==
    /\ tpc = "sent" /\ ~pendDisable
    /\ tpc' = IF LEVEL = 2 THEN "restart" ELSE "done"
    /\ UNCHANGED <<registered, enabled, destroyed, banned, suspended,
                   pendEnable, pendDisable, suspendPending, cnt, mq, spc,
                   h2g, g2h, sent, acked, err, nSusp, nRes>>

(* LEVEL 2: xe_sched_submission_start(); banned queue is later destroyed,  *)
(* guc_exec_queue_destroy() appends CLEANUP.                               *)
TearRestart ==
    /\ tpc = "restart"
    /\ tpc' = "done"
    /\ mq' = Append(mq, "CLEANUP")
    /\ UNCHANGED <<registered, enabled, destroyed, banned, suspended,
                   pendEnable, pendDisable, suspendPending, cnt, spc, h2g,
                   g2h, sent, acked, err, nSusp, nRes>>

-----------------------------------------------------------------------------
(* GuC answers each H2G in order, copying the ghost tag.                   *)
Reply(m) == CASE m.m = "disable" -> Msg("done0", m.who)
              [] m.m = "enable"  -> Msg("done1", m.who)
              [] m.m = "dereg"   -> Msg("deregdone", m.who)

GuC ==
    /\ h2g /= <<>>
    /\ h2g' = Tail(h2g)
    /\ g2h' = Append(g2h, Reply(Head(h2g)))
    /\ UNCHANGED <<registered, enabled, destroyed, banned, suspended,
                   pendEnable, pendDisable, suspendPending, cnt, mq, spc,
                   tpc, sent, acked, err, nSusp, nRes>>

(* xe_guc_sched_done_handler() -> handle_sched_done(),                     *)
(* xe_guc_deregister_done_handler(). check_timeout is FALSE throughout.    *)
Handler ==
    /\ g2h /= <<>>
    /\ LET r == Head(g2h) IN
       /\ g2h' = Tail(g2h)
       /\ acked' = IF r.m = "done0" THEN acked \cup {r.who} ELSE acked
       /\ CASE r.m \in {"done0", "done1"} /\ ~pendEnable /\ ~pendDisable ->
                 \* "SCHED_DONE: Unexpected engine state", -EPROTO
                 /\ err' = err \cup {"SCHED_DONE unexpected state"}
                 /\ UNCHANGED <<registered, pendEnable, pendDisable,
                                suspendPending, suspended, h2g>>
            [] r.m = "done1" ->
                 /\ err' = Assert(pendEnable, "assert pending_enable")
                 /\ pendEnable' = FALSE
                 /\ UNCHANGED <<registered, pendDisable, suspendPending,
                                suspended, h2g>>
            [] r.m = "done0" ->
                 \* LEVEL 2: credit a suspend only if SUSPEND really ran
                 LET wasPending == IF LEVEL = 2
                                   THEN suspendPending /\ suspended
                                   ELSE suspendPending
                     \* LEVEL 2 deregisters only a destroyed queue
                     doDereg == IF LEVEL = 2 THEN destroyed ELSE TRUE
                 IN
                 /\ pendDisable' = FALSE
                 /\ IF wasPending
                    THEN /\ suspendPending' = FALSE  \* suspend_fence_signal()
                         /\ err' = Assert(suspended,
                                          "assert suspend_fence_signal: suspended")
                         /\ UNCHANGED h2g
                    ELSE /\ UNCHANGED suspendPending
                         /\ IF doDereg                \* deregister_exec_queue()
                            THEN /\ err' = Assert(~pendEnable,
                                                  "assert deregister: !pending_enable")
                                 /\ h2g' = Append(h2g, Msg("dereg", r.who))
                            ELSE UNCHANGED <<err, h2g>>
                 /\ UNCHANGED <<registered, pendEnable, suspended>>
            [] r.m = "deregdone" ->
                 /\ IF ~destroyed \/ pendDisable \/ pendEnable \/ enabled
                    THEN /\ err' = err \cup {"DEREGISTER_DONE unexpected state"}
                         /\ UNCHANGED registered
                    ELSE /\ registered' = FALSE
                         /\ UNCHANGED err
                 /\ UNCHANGED <<pendEnable, pendDisable, suspendPending,
                                suspended, h2g>>
    /\ UNCHANGED <<enabled, destroyed, banned, cnt, mq, spc, tpc, sent,
                   nSusp, nRes>>

Next == RequestSuspend \/ RequestResume \/ ProcessMsg \/ SuspendSend
        \/ CleanSend \/ TearStart \/ TearSend \/ TearFinish \/ TearRestart
        \/ GuC \/ Handler

\* Suspend, resume and teardown requests come from outside and need no
\* fairness. Driver workers, GuC and G2H processing do.
Spec == Init /\ [][Next]_vars
        /\ WF_vars(ProcessMsg) /\ WF_vars(SuspendSend) /\ WF_vars(CleanSend)
        /\ WF_vars(TearSend) /\ WF_vars(TearFinish) /\ WF_vars(TearRestart)
        /\ WF_vars(GuC) /\ WF_vars(Handler)

-----------------------------------------------------------------------------
\* Driver never logs a protocol error and never fails a debug assert.
NoProtocolError == err = {}

\* Error quoted in ddb106d2120's commit message.
NoUnexpectedSchedDone == "SCHED_DONE unexpected state" \notin err

\* Assert quoted in 3ecbac2365b's commit message.
NoMisattributedSuspend == "assert suspend_fence_signal: suspended" \notin err

\* Teardown signals job fences only after GuC answered *its own* disable;
\* otherwise fences signal while GuC may still be running the context.
FencesAfterOwnDisable ==
    (tpc \in {"restart", "done"} /\ Tear \in sent) => Tear \in acked

\* Once a queue is banned, GuC eventually releases its context (otherwise
\* its guc_id and LRC leak and the final queue reference is never dropped).
BannedDeregisters == banned ~> ~registered

TypeOK ==
    /\ spc \in {"none", "susp", "clean"}
    /\ tpc \in {"idle", "wait", "sent", "restart", "done"}
    /\ cnt \in {0, 1}
    /\ \A i \in 1..Len(mq) : mq[i] \in {"SUSPEND", "RESUME", "CLEANUP"}
    /\ sent \cup acked \subseteq {"susp", "clean", "tdr"}
    /\ {registered, enabled, destroyed, banned, suspended, pendEnable,
        pendDisable, suspendPending} \subseteq BOOLEAN
=============================================================================
