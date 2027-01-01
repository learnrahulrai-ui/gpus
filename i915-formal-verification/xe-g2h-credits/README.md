# xe: G2H credits lost across VF post-migration recovery

Status: found by code reading, confirmed with a TLA+ model, fix written,
built and checkpatch-clean. **Not reproduced on hardware. Not sent.**
Code base: drm-xe-next at 7a89d49b66e1 (2026-12-18); same code in drm-tip.

## The mechanism, from the start

1. The driver and the GuC firmware talk through two ring buffers. The G2H
   ring carries replies from the firmware. It has a fixed size, so the driver
   keeps a credit counter, `ct->ctbs.g2h.info.space`, plus a count of replies
   it still expects, `ct->g2h_outstanding`.
2. Each send that will be answered subtracts the reply size from `space` and
   adds 1 to `g2h_outstanding` (`__g2h_reserve_space`). Parsing the reply adds
   both back (`__g2h_release_space`). Blocking sends reserve
   `GUC_CTB_HXG_MSG_MAX_LEN`; fast sends reserve their event's length.
3. When an SR-IOV VF is live-migrated, `vf_post_migration_shutdown()` calls
   `xe_guc_ct_flush_and_stop()`. `guc_ct_change_state(STOPPED)` sets
   `g2h_outstanding = 0`, **but leaves `space` reduced** by the replies that
   were still owed.
4. `xe_guc_submit_pause_vf()` reverts every pending scheduling state change;
   after recovery they are replayed as new sends, which reserve credit again.
5. `vf_post_migration_rearm()` calls `xe_guc_ct_restart()`, i.e.
   `__xe_guc_ct_start(ct, false)`, which does **not** call
   `guc_ct_ctb_g2h_init()`. The lowered `space` is kept.
   (Introduced by 16b6dd1a906f, "drm/xe/vf: Start CTs before resfix VF post
   migration recovery". Before it, restart went through `xe_guc_ct_enable()`,
   which re-initialised `space`.)
6. Each recovery with replies in flight lowers `space` for good. When it is
   no larger than a blocking send's reservation, `__guc_ct_send_locked()`
   returns `-EBUSY`, and `guc_ct_send_wait_for_retry()` takes its G2H branch:
   `wait_event_timeout(..., !ct->g2h_outstanding || g2h_avail(ct), HZ)`
   returns at once because `g2h_outstanding == 0`, `dequeue_one_g2h()` finds
   nothing, the function returns `true`, and the send retries. That branch has
   no sleep and no time budget, so the loop never ends, and it holds
   `ct->lock`, which the G2H worker and GT reset also need.

## Model (`G2HCredits.tla`)

| Config | Result |
| --- | --- |
| `Invariants.cfg` (bug) | `CreditConservation` violated in 4 states: send, then stop |
| `Hang.cfg` (bug) | `SenderProgress` violated: two recoveries each leak one credit, then the sender loops forever |
| `BugLarge.cfg` (bug, larger constants) | `CreditConservation` violated |
| `Fixed.cfg`, `FixedLarge.cfg` (fix) | conservation, count and progress all hold |

The progress property needs the blocking send to be strongly fair and fast
sends to be bounded (`MaxEv`); without those, fast sends can starve a blocking
send forever, which is a separate question from this bug.

## Fix (`0001-*.patch`)

In `guc_ct_change_state()`, where `g2h_outstanding` is zeroed, also set
`space` back to its initial value. Both CT locks are held there, and all
reserve/release paths check the CT state under those locks, so nothing can
reserve or release credit while the CT is stopped.

## Open questions to settle before sending

- **Stale replies.** A reply that is already in the G2H ring but unread when
  the CT stops is read after the restart (the head is kept). Its release now
  hits `g2h_outstanding == 0` or `space == initial`, and
  `__g2h_release_space()` declares the CT dead. The same happens without the
  fix (`g2h_outstanding == 0`), so the patch does not make it worse, but a
  reviewer may ask about it.
- **Unbounded G2H retry branch.** Hardening `guc_ct_send_wait_for_retry()` so
  it fails instead of spinning when `g2h_outstanding == 0` would be a separate
  patch. This patch makes that state unreachable.
- **Prior reports.** lore.kernel.org and patchwork refused automated searches,
  so this has not been checked against the intel-xe list. Search it before
  sending.
- **Hardware.** Reproducing needs an SR-IOV VF on an xe GPU and repeated live
  migrations with GPU work in flight.
