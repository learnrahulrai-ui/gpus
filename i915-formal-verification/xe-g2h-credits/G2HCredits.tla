---------------------------- MODULE G2HCredits ----------------------------
\* G2H (GuC-to-host) credit accounting in the Linux xe driver, across an
\* SR-IOV VF post-migration recovery (stop the CT channel, restart it without
\* re-registering it).  Source: drm-tip, drivers/gpu/drm/xe/xe_guc_ct.c,
\* xe_gt_sriov_vf.c, xe_guc_submit.c (fetched 2026-12-19).  Every action names
\* the function it abstracts.
\*
\* space        ct->ctbs.g2h.info.space    (credits not reserved)
\* cnt          ct->g2h_outstanding        (replies the driver still expects)
\* pendBlk      replies the GuC still owes to blocking sends (size BLK each)
\* pendEv       replies the GuC still owes to fast sends     (size EV each)
\* pc           one blocking sender (guc_ct_send_recv)
\* FIXED        TRUE = guc_ct_change_state() returns all reserved credits when
\*              it zeroes g2h_outstanding (the proposed patch)
EXTENDS Naturals

CONSTANTS C,        \* credits after guc_ct_ctb_g2h_init(): size - resv_space
          BLK,      \* GUC_CTB_HXG_MSG_MAX_LEN, reserved by every blocking send
          EV,       \* e.g. G2H_LEN_DW_SCHED_CONTEXT_MODE_SET, fast send
          MaxStops, \* bound on migrations, to keep the state space finite
          MaxEv,    \* bound on fast sends awaiting a reply (one per exec queue)
          FIXED

VARIABLES space, cnt, pendBlk, pendEv, state, pc, stops
vars == <<space, cnt, pendBlk, pendEv, state, pc, stops>>

Init == /\ space = C /\ cnt = 0 /\ pendBlk = 0 /\ pendEv = 0
        /\ state = "enabled" /\ pc = "idle" /\ stops = 0

\* ---- blocking sender: guc_ct_send_recv -> guc_ct_send_locked ----------------
Begin == /\ pc = "idle" /\ pc' = "trying"
         /\ UNCHANGED <<space, cnt, pendBlk, pendEv, state, stops>>

\* __guc_ct_send_locked: has_room() ok -> h2g_write -> __g2h_reserve_space
SendOK == /\ pc = "trying" /\ state = "enabled"
          /\ space > BLK                              \* g2h_has_room: space > len
          /\ space' = space - BLK /\ cnt' = cnt + 1 /\ pendBlk' = pendBlk + 1
          /\ pc' = "waiting"
          /\ UNCHANGED <<pendEv, state, stops>>

\* __guc_ct_send_locked returns -ECANCELED when the CT is stopped
SendCancelled == /\ pc = "trying" /\ state = "stopped" /\ pc' = "idle"
                 /\ UNCHANGED <<space, cnt, pendBlk, pendEv, state, stops>>

\* -EBUSY with h2g room -> guc_ct_send_wait_for_retry, G2H branch:
\*   wait_event_timeout(ct->wq, !ct->g2h_outstanding || g2h_avail(ct), HZ)
\* If cnt = 0 the wait returns at once, dequeue_one_g2h() returns 0, the
\* function returns true and guc_ct_send_locked() jumps to try_again.  This
\* branch has no sleep and no sleep_total_ms accounting.  Its only effect is
\* a retry, i.e. no state change: it is a stuttering step, so it is not written
\* as an action.  If cnt > 0 the wait ends when a reply is parsed (Reply*).

\* ---- GuC replies, parsed by dequeue_one_g2h / g2h_fast_path ----------------
\* parse_g2h_response: g2h_release_space(ct, GUC_CTB_HXG_MSG_MAX_LEN)
ReplyBlk == /\ pendBlk > 0 /\ state = "enabled"
            /\ space' = space + BLK /\ cnt' = cnt - 1 /\ pendBlk' = pendBlk - 1
            /\ pc' = IF pc = "waiting" THEN "idle" ELSE pc
            /\ UNCHANGED <<pendEv, state, stops>>

\* fast sends (e.g. scheduling enable/disable); their *_DONE event releases EV
SendEv == /\ state = "enabled" /\ space > EV /\ pendEv < MaxEv
          /\ space' = space - EV /\ cnt' = cnt + 1 /\ pendEv' = pendEv + 1
          /\ UNCHANGED <<pendBlk, state, pc, stops>>
\* parse_g2h_event: g2h_release_space(ct, len)
ReplyEv == /\ pendEv > 0 /\ state = "enabled"
           /\ space' = space + EV /\ cnt' = cnt - 1 /\ pendEv' = pendEv - 1
           /\ UNCHANGED <<pendBlk, state, pc, stops>>

\* ---- VF post-migration recovery ------------------------------------------
\* vf_post_migration_shutdown -> xe_guc_ct_flush_and_stop -> receive_g2h
\* (already-written replies are drained: the Reply* actions above, before Stop)
\* -> guc_ct_change_state(STOPPED): ct->g2h_outstanding = 0, space untouched;
\* g2h_fence_cancel() wakes the blocking waiter with no release;
\* xe_guc_submit_pause_vf -> guc_exec_queue_revert_pending_state_change:
\* requests still waiting for a reply are reverted, to be replayed later as new
\* sends, so the old replies never come.
Stop == /\ state = "enabled" /\ stops < MaxStops
        /\ state' = "stopped" /\ stops' = stops + 1
        /\ cnt' = 0 /\ pendBlk' = 0 /\ pendEv' = 0
        /\ pc' = IF pc = "waiting" THEN "idle" ELSE pc
        /\ space' = IF FIXED THEN C ELSE space   \* fix: credits back with cnt

\* vf_post_migration_rearm -> xe_guc_ct_restart -> __xe_guc_ct_start(ct, false)
\* needs_register = false: guc_ct_ctb_g2h_init() is NOT called.
Restart == /\ state = "stopped" /\ state' = "enabled"
           /\ UNCHANGED <<space, cnt, pendBlk, pendEv, pc, stops>>

Next == Begin \/ SendOK \/ SendCancelled \/ ReplyBlk \/ SendEv \/ ReplyEv
        \/ Stop \/ Restart

\* Replies and restart are weakly fair. SendOK is strongly fair: if credit
\* becomes available infinitely often the sender eventually gets it (without
\* this, fast sends could starve it, a separate issue). New work and
\* migrations are not (they may stop happening).
Spec == /\ Init /\ [][Next]_vars
        /\ SF_vars(SendOK) /\ WF_vars(SendCancelled)
        /\ WF_vars(ReplyBlk) /\ WF_vars(ReplyEv) /\ WF_vars(Restart)

\* ---- properties --------------------------------------------------------------
\* Every credit is either free or reserved for a reply the GuC still owes.
CreditConservation == space + BLK * pendBlk + EV * pendEv = C
\* The driver's count of expected replies matches the replies owed.
CountMatches == cnt = pendBlk + pendEv
\* A blocking send that starts eventually completes or is cancelled.
SenderProgress == (pc = "trying") ~> (pc # "trying")
=============================================================================
