# 10 i915 execlists: priority bump of a request parked in `ve->request` never reaches sibling order

Model and source only, Linux master a79543c10b20. Not run on hardware. Paths relative to drivers/gpu/drm/i915/gt/intel_execlists_submission.c unless named.

## Answer
- When a request R waits in `ve->request` and its priority is raised (a waiter of higher priority, or display boost before a flip), new value is written to R, but `kick_execlists` stops at :3327-3329 ("Nothing currently active? We're overdue for a submission!") because a virtual engine never has an active request. Sibling trees keep R's node at submit-time priority (:3805, :3872, :3909). A free sibling therefore picks requests of other virtual engines whose priority lies between R's old and new value, ahead of R. With more such streams than siblings, R and its waiter wait until streams stop.
- Proven by source (every writer of ve hint) and by TLC: `NoInversion` breaks in 62 states; no-bump run and native-R run hold; fix holds.

## Terms
- virtual engine, sibling, sibling tree, hint: as in file 09 (`struct virtual_engine` :176-205; tree `engine->execlists.virtual`; hint = `queue_priority_hint`).
- ve hint: `ve->base.sched_engine->queue_priority_hint`; copied into each sibling node by ve tasklet.
- bump: `__i915_schedule` (i915_scheduler.c:155-287) raising `rq->sched.attr.priority` of a waiting request and of what it depends on.
- kick: `sched_engine->kick_backend`, set to `kick_execlists` for virtual engines too (:3972).

## What author wanted to guarantee
- i915_scheduler.c:175: "Recursively bump all dependent priorities to match the new request." Purpose: a request never waits behind lower-priority work while a higher-priority request depends on it.
- i915_scheduler_types.h:176-180: `kick_backend`: "kick backend after a request's priority has changed".
- `kick_execlists` was written for physical engines: "nothing active" there means a dequeue is already pending and will read new priority from priority lists (i915_scheduler.c:273-279 moves request to its new list first). For a request held by a virtual engine, `rq->engine` is virtual engine (:3893); its `execlists.active` points at `inflight[]` zeroed once (:3961 -> gt/intel_engine_cs.c:1019-1020) and only `process_csb` of physical engines writes it (:1641-1646, :1907-1931). R also is not in any priority list (`virtual_submit_request` never sets PQUEUE; `resubmit_virtual_request` clears it, :550), so :273-279 does nothing for R.
- ve hint writers: :3909 (submit, from priority at that moment), :1443 (taken, INT_MIN), :3208 (reset). No bump path. `kick_siblings` reruns ve tasklet (:582-583) with same old value.
- Assumption of each part: scheduler: "kick makes backend re-decide". kick_execlists: "nothing active means re-decision already due". Virtual engine: "node priority = ve hint set at submit is current". Each true alone; together a bump of a parked request changes nothing that orders siblings.

## Problem statement
1. Client A, context priority -512 (allowed without privilege, gem/i915_gem_context.c:184-190), submits R on load-balanced engine ve1 (VCS0, VCS1). `virtual_submit_request`: ve1 hint = -512 (:3909).
2. Client B, context priority -256, submits V1 on its own load-balanced engine ve2; ve2 hint = -256.
3. Client A's compositor context (priority 0 = default, include/uapi/drm/i915_drm.h:2010) submits request W that waits on R's output. `i915_request_add` -> `__i915_schedule`: R priority -512 -> 0 (i915_scheduler.c:260). Hook `kick_execlists(R, 0)`: 0 > ve1 hint -512 (:3321), then `execlists_active(ve1)` = NULL -> unlock (:3327-3329). ve1 hint stays -512.
4. ve1 tasklet (whether it ran before or after step 3): reads ve1 hint -512 (:3805), node prio -512 (:3872). ve2 tasklet: node prio -256.
5. VCS0 finishes its current batch, dequeue: `first_virtual_engine` returns tree-first = ve2 node (-256 > -512) (:1021-1044). Check :1422 compares V1's own priority -256 with native queue only, passes. V1 runs.
6. Client B submits V2 at -256 when V1 ends: new node -256, again ahead of R's node -512. Repeats while B streams. W (priority 0) waits on R.
- Same R as native request on VCS0: step 3 moves R to priority list 0 (i915_scheduler.c:273-279), VCS0 dequeue compares 0 with V1's -256 at :1422 and with ve2's node, takes R first.

## Worked example
Video server: clients B, C, D each decode 1 stream on own load-balanced context (VCS0, VCS1), priority -256, 1 batch of 15000 us per frame. On a virtual engine next request of a context waits for previous request's fence (i915_request.c:1679-1701), so each client has 1 batch running or 1 waiting. 3 clients on 2 engines: at any moment 2 run and 1 waits in a tree with node -256.

| step | actor | R priority | ve1 hint | R node | waiting stream node | free engine picks |
|---|---|---|---|---|---|---|
| 1 | A submit R | -512 | -512 | - | - | - |
| 2 | B, C run; D waits | -512 | -512 | - | -256 | - |
| 3 | W added, bump | 0 | -512 | - | -256 | - |
| 4 | ve1 tasklet | 0 | -512 | -512 | -256 | - |
| 5 | VCS0 ends B frame | 0 | -512 | -512 | -256 (D) | D |
| 6 | B queues next | 0 | -512 | -512 | -256 (B) | - |
| 7 | VCS1 ends C frame | 0 | -512 | -512 | -256 (B) | B |

- Expected after step 3: R (0) before any stream frame (-256): 0 > -256.
- Actual: each engine frees every 15000 us and finds a -256 node ahead of R's -512 node. In 1 second, 2 engines x 1000000 us / 15000 us = 133 frames start (133.3 rounded down); R is passed over 133 times. R and W start only when streams stop.
- Same scene, R native on VCS0: bump moves R to list 0; next free VCS0 takes R (0 > -256 at :1422, then priority list order).
- With no other virtual stream competing, step 5 compares R's real 0 at :1422 and R runs; only position among virtual engines is lost (preemption also missing: file 09).

## What TLC says
Model `models/10-virtual-bump-lost/VirtBump.tla`, `run.sh`, `results.txt`, traces `log-VB_Unpriv.txt` (8 states: bump before ve1 tasklet, V1 picked), `log-VB_UnprivCyclic_Live.txt`. Actors: SubR, SubV (1 stream on ve2; next request after previous completes), VeTk(ve), Bump, Dequeue (VCS0), Complete. Model has 1 stream: its liveness trace lets stream's next node arrive before each dequeue; worked example gets same order from 3 streams on 2 engines. `NoInversion`: when VCS0 takes a request, no other eligible request whose ve tasklet already ran has higher real priority. `RRuns`: R eventually runs. Unpriv rows use -512/-256/0; older rows use 0/1/2 (same order).

| config | meaning | result | distinct states |
|---|---|---|---|
| VB_Unpriv | real code | NoInversion violated | 62 |
| VB_Real / VB_Real3 | real code, 2 / 3 stream requests | violated | 62 / 62 |
| VB_UnprivCyclic_Live | B streams forever | RRuns violated | 163 |
| VB_RealCyclicEq_Live | R bumped equal to stream | RRuns violated | 129 |
| VB_UnprivNoBump | no bump (each actor alone) | holds | 78 |
| VB_UnprivNativeR | R native, bump moves list | holds | 87 |
| VB_UnprivNativeRCyclic_Live | native R, stream | holds | 77 |
| VB_UnprivFix | kick on virtual engine refreshes ve hint + reruns ve tasklet | holds | 193 |
| VB_UnprivFixCyclic_Live / VB_FixCyclicEq_Live | fix, stream | holds | 184 / 208 |
| VB_NoBumpCyclic_Live | no bump, stream | RRuns violated (expected: R lower) | 72 |
| VB_NativeRCyclicEq_Live | native R equal to stream | violated: known `XXX virtual is always taking precedence` (:1409), not counted | 77 |

Ablation:

| config | protection removed | result | states |
|---|---|---|---|
| VB_A1_NativeNoListMove | native bump without `list_move_tail` (i915_scheduler.c:273-279) | violated | 36 |

## Already fixed or reported?
- Linux master a79543c10b20: since 2025-06 no commit touches `kick_execlists`, ve hint, or i915_scheduler.c logic (only alloc-helper renames).
- GitHub commit search and WebSearch titles: nothing on bumping a request held by a virtual engine. No selftest bumps a virtual request (gt/selftest_execlists.c:3712-4496 has none).
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-tip.

## Fix idea and limits
- In `kick_execlists`, when `rq->engine` is virtual (`intel_engine_is_virtual`), set ve hint = new priority under ve lock and schedule ve tasklet; tasklet then re-sorts nodes (:3839-3862 already handles changed prio). Fix rows hold.
- Reach: execlists platforms with 2+ engines of 1 class (ICL, TGL, ADL-S: VCS0 + VCS2, i915_pci.c:616, 645, 679; not RKL, 1 VCS), clients using load balancing, and a bump while R is parked. Unprivileged form shown (all priorities <= 0).
- Not proven: more than 1 sibling in model (each tree behaves same way), preemption (file 09), ve context still in flight on a sibling (:1014-1016).

## Hostile review (2026-12-27)
Verdict: UNPROVEN. Mechanism holds in source and model; item 4 weak: needs 3 priority levels chosen by userspace, no readable program found that does it.
1. Code: intel_execlists_submission.c:1422, 1427-1430, 3321-3329, 3805, 3866-3874, 3909-3915, 3972; i915_scheduler.c:243-284 re-read at a79543c10b20.
2. Trace `VB_Unpriv` (8 states):

| TLC step | function | file:line |
|---|---|---|
| 2 SubR | `virtual_submit_request`: ve1 hint -512 | :3909-3915 |
| 3 SubV | same for V1 on ve2: hint -256 | :3909-3915 |
| 4 Bump | `__i915_schedule`: R prio -512 -> 0; R not in priolist; `kick_execlists(R, 0)`: 0 > -512, `execlists_active(ve1)` NULL -> unlock | i915_scheduler.c:260, 270-283; :3321, 3327-3329 |
| 5 Complete | VCS0 batch ends, dequeue due | - |
| 6-7 VeTk | ve tasklets read old hints: node R -512, node V1 -256 | :3805, 3866-3874 |
| 8 Dequeue | tree-first is V1; :1422 compares V1 only with native queue; V1 runs while R (0) waits: NoInversion broken | :1422 |

3. Ablation: 20 configs re-run 2026-12-27, identical verdicts and counts. Added `hostile/` (run.sh, results.txt): fix with ve tasklet rerun removed -> NoInversion broken (74 distinct); fix with ve hint refresh removed -> broken (73). Both halves of fix needed.
4. Trigger, unprivileged: A `I915_CONTEXT_PARAM_PRIORITY` -512 + `ENGINES_EXT_LOAD_BALANCE`, `EXECBUFFER2` R writing buffer O; B, C, D priority -256 + load balance, `EXECBUFFER2` streams; A's second context (priority 0) `EXECBUFFER2` W reading O (implicit fence -> `i915_sched_node_add_dependency`, `i915_request_await_request`, i915_request.c:1479-1482). media-driver can produce A, B, C, D (VA `context_priority`, see 09 item 4); a program that lowers one VA context and feeds it to a higher one while others run between: not found.
5. Harm: R and W wait as long as in-between streams keep 1 request waiting (worked example: 133 frame starts per second pass R). W's frame late by whole stream duration.
6. Second read: no other writer of ve hint (:3909, 1443, 3208); `kick_siblings` reuses old hint (:583); heartbeat acts on running work, not parked nodes; timeslice expiry picks tree-first again. Display boost (`I915_PRIORITY_DISPLAY`) hits same exit but with equal-priority streams only costs place order, not starvation (not modelled). git log since 2025-06: no fix. Old code (2020).
