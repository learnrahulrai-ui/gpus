# Rediscovering two real xe GuC submission bugs with TLA+

`PendingDisable.tla` models how the xe driver (`drivers/gpu/drm/xe/xe_guc_submit.c`)
turns a GPU context off and on through GuC firmware, for one exec queue. It is
written three times over in one file, selected by `LEVEL`, each matching the C
code at one point in history. No bug is written into the spec: every action
copies the conditions of one C function, and TLC (the TLA+ model checker)
finds the bugs on its own by trying every interleaving.

## Background, from the start

An exec queue is a GPU context that GuC firmware schedules. Driver code turns
it off by sending GuC a `SCHED_CONTEXT_MODE_SET(DISABLE)` message (H2G, host to
GuC). GuC later answers with `SCHED_DONE` (G2H, GuC to host). Between sending
and answer, driver marks queue `pending_disable`; the G2H handler clears it.

Three parts of the driver want to turn a queue off:

* **Suspend** (preempt fences, for memory eviction and rebind). A caller bumps
  a suspend count; on its first reference a `SUSPEND` message goes onto the
  queue's DRM scheduler message list and `suspend_pending` is set. When the
  message runs it disables the queue. When GuC answers, `handle_sched_done()`
  signals the suspend fence and clears `suspend_pending`.
* **Teardown**: a hung or killed queue is banned, its scheduler stopped, and
  scheduling disabled. Until 2026-01 a long-running queue used
  `xe_guc_exec_queue_lr_cleanup()` for this, which disabled and deregistered in
  one go. Today `guc_exec_queue_timedout_job()` disables, restarts the
  scheduler, and later a `CLEANUP` message disables and deregisters.
* **Deregister**: after a teardown disable is answered, the handler sends
  `DEREGISTER_CONTEXT` so GuC releases the context and its guc_id.

`SCHED_DONE` names only the guc_id. It does not say *which* disable it answers.
`handle_sched_done()` has to work that out from driver state. Both bugs below
are cases where it works it out wrongly.

## What TLC found

Run `../run.sh`, or a single check:

```
java -cp tla2tools.jar tlc2.TLC -config L1Live.cfg PendingDisable
```

| config     | code modelled                        | property                | result |
|------------|--------------------------------------|-------------------------|--------|
| `L0Fences` | before ddb106d2120 (2024)            | FencesAfterOwnDisable   | violated |
| `L0Errors` | before ddb106d2120                   | NoUnexpectedSchedDone   | violated |
| `L1Fences` | ddb106d2120 applied                  | both of the above       | holds |
| `L1Errors` | ddb106d2120 applied                  | NoMisattributedSuspend  | violated |
| `L1Live`   | ddb106d2120 applied                  | BannedDeregisters       | violated |
| `L2`       | drm-xe-next 7a89d49b66e (2026-12-18) | all                     | holds |
| `L2Large`  | same, four suspend/resume cycles     | all                     | holds |

### Bug 1: two disables in flight (fixed by ddb106d2120, 2024-11-22)

`L0Errors` trace, as TLC prints it:
`RequestSuspend, ProcessMsg, SuspendSend, TearStart, TearSend, GuC, GuC, Handler, Handler`.

Suspend sends DISABLE. Teardown waits only for `pending_enable` to clear, not
`pending_disable`, so it sends a second DISABLE. First `SCHED_DONE` clears
`pending_disable`. Second `SCHED_DONE` finds neither flag set:
`SCHED_DONE: Unexpected engine state`, -EPROTO. That is the exact error and
ftrace sequence in Matthew Auld's commit message
(`scheduling_disable`, `scheduling_disable`, `scheduling_done`, ...).

`L0Fences` shows a second consequence of the same race that the commit message
does not mention: after first `SCHED_DONE`, teardown sees `pending_disable`
clear, believes **its own** disable has completed and goes on to signal job
fences, while its DISABLE is still queued for GuC. Property
`FencesAfterOwnDisable` uses a ghost tag on each message (never read by any
driver action) to say whose disable was answered.

Fix: wait for `!pending_enable && !pending_disable` before sending. `L1Fences`
confirms both symptoms are gone.

### Bug 2: a trapped SUSPEND steals teardown's answer (fixed by 3ecbac2365b, 2026-10-20)

TLC found this one in the **fixed** model for bug 1, so with ddb106d2120 in
place. Intel fixed it about two years later.

`L1Live` trace: `RequestSuspend, TearStart, TearSend, GuC, Handler, TearFinish, ...`.

Suspend is requested: `suspend_pending` set, `SUSPEND` message queued. Before
that message runs, teardown stops the scheduler, which traps the message, and
sends its own DISABLE. GuC answers. `handle_sched_done()` sees
`suspend_pending` and decides this answer belongs to a suspend. It signals the
suspend fence for a queue that was never suspended (`L1Errors`: the
`exec_queue_suspended()` assert in `suspend_fence_signal()`, quoted in
3ecbac2365b's commit message) and does not deregister. GuC never releases the
context (`L1Live`: `BannedDeregisters` violated).

3ecbac2365b's commit message reports this through the TDR path. The model
found it through `lr_cleanup`, which existed at that time. Root cause is
identical: any path that stops the scheduler while a SUSPEND is queued and then
disables the queue itself.

Fix: credit a `SCHED_DONE` to a suspend only if `suspend_pending &&
exec_queue_suspended(q)`. A SUSPEND message marks the queue suspended before
disabling; a trapped one never does.

### Current code passes, and the pass is not vacuous

`L2` and `L2Large` model today's drm-xe-next: suspend refcount, SUSPEND and
RESUME as ordered scheduler messages, TDR that disables only an enabled queue,
then a CLEANUP message. Every property holds.

To check that this pass means something, delete the `/\ suspended` term that
3ecbac2365b added (one line, in `Handler`) and rerun `L2`: TLC reports
`NoMisattributedSuspend` violated at once.

A hybrid model built along the way — today's `handle_sched_done()` combined
with 2024's `lr_cleanup` — did fail liveness, via a stale `suspended` flag left
by a RESUME message trapped behind a later SUSPEND. That combination never
existed in any kernel: `lr_cleanup` was removed in ddb5cf9b90c (2026-01-09),
before 3ecbac2365b. Today's TDR does not send a disable for a queue that is
already disabled, and the CLEANUP message runs after both trapped messages, so
the path is closed. This is reported here as a model finding, not a kernel bug.

## What the model leaves out

One exec queue; no multi-queue groups; no VF migration; `check_timeout` always
false; GuC answers every H2G in order and never drops one; G2H credits and CT
locking are not modelled (see `../xe-g2h-credits` for those).
