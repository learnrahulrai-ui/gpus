# 09 i915 execlists: virtual request never preempts a busy sibling; it waits for a timeslice

Model and source only, Linux master a79543c10b20. Not run on hardware. Paths relative to drivers/gpu/drm/i915/gt/intel_execlists_submission.c unless named.

## Answer
- A request on a virtual engine with higher priority than work running on every sibling does not cause preemption at next dequeue. `need_preempt` returns false at :329-331 because sibling `queue_priority_hint` never holds virtual priority; its virtual check (:351-352) sits behind that test. Request gets in only when timeslice timer fires (up to 4000 us at default HZ 250), or, with timeslicing set to 0, at a heartbeat priority step (5000000 us in example below). Same request submitted natively preempts at once.
- Proven by full writer list of `queue_priority_hint` and by TLC: `NoMissedPreempt` breaks in 4 states; native actor alone and virtual actor alone hold; fix holds.

## Terms
- sibling: physical engine (VCS0, VCS1) a virtual engine may run on.
- virtual engine: `struct virtual_engine` (:176-205); holds 1 request in `ve->request`; built by uAPI `I915_CONTEXT_ENGINES_EXT_LOAD_BALANCE` (gem/i915_gem_context.c:403).
- sibling tree: `engine->execlists.virtual`, per sibling, nodes `{prio}` sorted by priority.
- hint: `sched_engine->queue_priority_hint`; doc i915_scheduler_types.h:138: "Highest pending priority".
- dequeue: `execlists_dequeue` (:1270-1615), run from sibling tasklet (:2420-2477).
- timeslice: timer after which a running context is rotated out (:1205-1229).

## What author wanted to guarantee
- `need_preempt` comment :314-316: "We record the highest value priority we saw during rescheduling prior to this dequeue, therefore we know that if it is strictly less than ... ELSP[0], we do not need to force a preempt-to-idle cycle." Hint is meant to cover every waiting request.
- Virtual requests were meant to preempt: in March 2020 `need_preempt` had a block reading `ve->request` priority (fetched from github.com/torvalds/linux at 9bf7c31386e5); commit 64b7a3fa7e3e (Dec 2020, "Use virtual_engine during execlists_dequeue", described as a code-size cleanup) turned it into `max(virtual_prio(), queue_prio())` (:351-352). Both versions sit after hint test.
- Commit 9bf7c31386e5 (25 Mar 2020) "Drop setting sibling priority hint on virtual engines" removed `sibling->execlists.queue_priority_hint = prio;` from virtual tasklet. Its message weighs only direct submission: "there's only a minor ill-effect on mixed virtual/physical engine workloads where we may try and fail to do direct submission more often than required." It does not mention `need_preempt`. 2 later commits (3df2deed411e Mar 2020, 6ad249ba59ba May 2020: "It was quite the oversight to only factor in the normal queue ... we would not timeslice the current engine if there was an available virtual request") fixed same kind of gap for timeslicing only. So: not an accepted trade-off; preemption path was never revisited.

## Problem statement
1. Client A lowered its context priority to -512 (allowed without privilege: gem/i915_gem_context.c:184-190) and runs one long batch L on VCS0 and one on VCS1. Each sibling's last dequeue wrote hint = `queue_prio()` of an empty queue = INT_MIN (:1589).
2. Client B (priority 0 = `I915_CONTEXT_DEFAULT_PRIORITY`, include/uapi/drm/i915_drm.h:2010) submits request R on a load-balanced engine. `virtual_submit_request` stores R in `ve->request`, ve hint = 0 (:3909), schedules ve tasklet.
3. `virtual_submission_tasklet` reads prio 0 (:3805), inserts node prio 0 into each sibling tree (:3872); 0 > INT_MIN, so it schedules each sibling tasklet (:3873-3874). It writes no sibling hint.
4. Sibling dequeue: `need_preempt(L)`: last_prio = max(-512, 0 - 1) = -1 (:329); hint INT_MIN <= -1, return false (:330-331). Timer not armed, so `timeslice_expired` false. Virtual loop: L running and R cannot merge, `return; /* leave this for another sibling */` (:1427-1431). Both siblings do this.
5. `start_timeslice`: tree not empty, `needs_timeslice` true (:1178-1181), timer armed for `timeslice_duration_ms` = 1 (Kconfig.profile:123-125); `set_timer_ms` turns 1 ms into 1 jiffy (i915_timer_util.c:17-33).
6. Timer fires, tasklet runs, `timeslice_expired` true, `defer_active` puts L back (:1345-1372), R taken (:1422).
- Full list of hint writers: :1589 (native queue only), :2558 native `submit_queue`, :3345 `kick_execlists`, :2199 unhold, :3134/:3215/:3267 reset/park. None counts virtual nodes.
- Same R as a native request: `submit_queue` sets hint 0 (:2555-2558); 0 > -1 passes :330; `queue_prio` 0 > -1 (:351); L preempted on that dequeue.

## Worked example
Defaults: HZ 250 (kernel/Kconfig.hz default HZ_250), so 1 jiffy = 1000000 us / 250 = 4000 us. Timeslice 1 ms (Kconfig.profile:125). Heartbeat 2500 ms (Kconfig.profile:41-43). R submitted at 0 us.

| step | actor | value before | value after |
|---|---|---|---|
| 1 | VCS0 dequeue earlier | hint any | hint INT_MIN |
| 2 | B submit R | ve hint INT_MIN | ve hint 0 |
| 3 | ve tasklet | VCS0 tree empty | node prio 0; hint still INT_MIN |
| 4 | VCS0 dequeue | test INT_MIN > -1 | false: L keeps running |
| 5 | start_timeslice | timer off | expires at next tick, 0 to 4000 us |
| 6 | timer + dequeue | L on VCS0 | R on VCS0 |

- Timeslicing on: R starts up to 4000 us after submit; native R starts on step 4 dequeue. 4000 us is 4000 / 16667 = 24% of a 60 Hz frame (1000000 us / 60 = 16667 us).
- Timeslicing off (`timeslice_duration_ms` = 0, sysfs gt/sysfs_engines.c:242, Kconfig.profile:139 "May be 0"): step 5 cancels timer (i915_timer_util.c:19-22). Heartbeat pulse (gt/intel_engine_heartbeat.c, source only, not modelled) gets created at 2500000 us with priority -1024 (`I915_PRIORITY_MIN`, :141), raised at 5000000 us to 0 (:197) by `kick_execlists`, hint 0 > -1, `need_preempt` now sees `virtual_prio` 0 > -1, R gets in. R waits 5000000 us. With L at priority 0 and R at 1023 (CAP_SYS_NICE), step to 0 is not enough (0 <= 0); step to 1025 (`I915_PRIORITY_HEARTBEAT`, :199) at 7500000 us opens it: 7500000 us wait. With heartbeat interval also 0, R waits until L ends.
- Native R in both settings: preempts at first dequeue.

## What TLC says
Model `models/09-virtual-no-preempt/VirtPreempt.tla`, run `run.sh`, results `results.txt`, trace `log-VP_Unpriv.txt`. Actors: NativeSubmit, VeSubmit, VeTasklet, Dequeue(sibling), Timer(sibling), Complete(sibling); 2 siblings. `NoMissedPreempt`: no dequeue ends with lower-priority work running while higher-priority eligible work waits. `RRuns`: R eventually runs. Heartbeat not modelled.

| config | meaning | result | distinct states |
|---|---|---|---|
| VP_Unpriv | L -512, R 0, real code | NoMissedPreempt violated | 4 |
| VP_Real | L 0, R 1023 | violated | 4 |
| VP_Both | virtual R + native N | violated | 11 |
| VP_Real_Live | timeslice on | RRuns holds | 50 |
| VP_UnprivNoTS_Live / VP_RealNoTS_Live | timeslice 0 | RRuns violated | 6 / 6 |
| VP_NativeAlone / VP_UnprivNativeAlone | native actor alone | holds | 7 / 7 |
| VP_NativeAloneNoTS_Live | native alone, timeslice 0 | holds | 5 |
| VP_VirtIdle | virtual actor alone, idle siblings | holds | 14 |
| VP_Fix | ve tasklet also raises sibling hint | holds | 126 |
| VP_FixNoTS_Live | fix, timeslice 0 | holds | 14 |

Ablation:

| config | protection removed | result | states |
|---|---|---|---|
| VP_A1_NoSubmitHint | native `submit_queue` hint write (:2558) | violated: native alone breaks | 3 |
| VP_A2_NoGate | hint test in `need_preempt` (:330) | holds: this test is what blocks R | 22 |
| VP_A3_FixNoKick_NoTS_Live | fix kept, ve tasklet kick (:3874) removed | RRuns violated | 3 |

## Already fixed or reported?
- Linux master a79543c10b20: since 2025-06 only f23399dbf2d (irq lock form) and 82ec992c404 (alloc failure) touch this file near dequeue; neither touches hint, `need_preempt` or virtual tasklet.
- GitHub commit search (torvalds/linux) for virtual/hint/preempt: only 2020 commits above. WebSearch titles: none on this behaviour. Selftests cover virtual timeslicing at equal priority only (gt/selftest_execlists.c:4022-4186).
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-tip.

## Fix idea and limits
- In `virtual_submission_tasklet` at :3873, when node is first and prio > sibling hint, also set sibling hint = prio (undoing 9bf7c31386e5 for preemption only), or test `virtual_prio()` before hint test in `need_preempt`. Fix row holds; cost noted by 9bf7c31386e5 (extra direct-submission attempts) to be weighed.
- Execlists only: default on gen8-gen11, TGL, RKL, ADL-S (gt/uc/intel_uc.c:33-48). Needs 2 engines of 1 class: TGL, ADL-S, ICL have VCS0 + VCS2 (i915_pci.c:616, 645, 679); RKL has 1 VCS (:651), so no VCS virtual engine there. GuC platforms not affected.
- Not proven: ELSP[1] contents, `timeslice_yield`, more than 1 virtual engine, hardware arbitration points, heartbeat (source reading only). Native traffic above L on a sibling opens hint test and hides effect.

## Hostile review (2026-12-27)
Verdict: UNPROVEN. Mechanism holds in source; item 5 weak: at default settings delay is at most 1 timer tick.
1. Code: intel_execlists_submission.c:329-331, 351-352, 1205-1229, 1427-1430, 1589, 2471-2472, 2555-2558, 3805, 3866-3874, 3909-3915; i915_timer_util.c:17-35 re-read at a79543c10b20.
2. Trace `VP_Unpriv` (4 states):

| TLC step | function | file:line |
|---|---|---|
| 2 VeSubmit | `virtual_submit_request`: ve hint 0, `ve->request` = R, ve tasklet scheduled | :3909-3915 |
| 3 VeTasklet | `virtual_submission_tasklet`: node prio 0 into sibling tree, sibling tasklet kicked, sibling hint untouched | :3805, 3866-3874 |
| 4 Dequeue(1) | `execlists_dequeue` -> `need_preempt`: last_prio max(-512, -1) = -1, hint INT_MIN <= -1 -> false; virtual loop cannot merge -> return; NoMissedPreempt broken | :329-331, 1427-1430 |

Then `start_timeslice` arms 1 ms (:2472, 1225) -> `mod_timer(jiffies + 1)` (i915_timer_util.c:24-35): next tick.
3. Ablation: 15 configs re-run 2026-12-27, identical verdicts and counts. `VP_Real_Live` holds: with timeslicing R always runs; only delay is wrong.
4. Trigger, unprivileged: `I915_CONTEXT_PARAM_PRIORITY` -512 on client A, `I915_CONTEXT_ENGINES_EXT_LOAD_BALANCE` (VCS0, VCS2) on A and B, `EXECBUFFER2` long batch per sibling from A, then `EXECBUFFER2` R from B. Userspace: media-driver 8d86c52 makes every VCS context load-balanced (media_softlet/linux/common/os/mos_gpucontext_specific_next.cpp:316, 367) and maps VA `context_priority` 0..1024 to -512..512 (media_softlet/linux/common/ddi/media_libva_common_next.cpp:449-457). So on VCS all user work is virtual, sibling hint stays INT_MIN except for kernel pulses, and VA priority never preempts there. Which VA apps set `context_priority`: not checked.
5. Harm: R starts 0 to 4000 us late at HZ 250 (0 to 1000 us at HZ 1000) instead of at once; within a 16667 us frame budget. Seconds-long waits need `timeslice_duration_ms` = 0, a root-only sysfs change (gt/sysfs_engines.c:242).
6. Second read: no path raises sibling hint for a virtual request: `kick_execlists` on ve exits (ve has no active, :3327-3329); `i915_scheduler.c` has no sibling code; full writer list above. Heartbeat is for running work, not waiting virtual nodes. git log since 2025-06: no fix. Old code (2020).
