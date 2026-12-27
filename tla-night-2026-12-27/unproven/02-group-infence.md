# 02 Engine group: in-fence wait of 4ac9048d05 runs only on switch path; fast path lets a not-ready job hold fault queues off hardware

Model and source only, Linux master a79543c10b20. Not run on hardware. Words "suspend"/"resume" below mean GuC taking 1 exec queue off and back onto hardware during a group mode switch, not device power management.

## Answer
- Exec with an unsignalled in-fence waits for it before taking fault-mode queues off hardware only when it itself switches group LR -> DMA_FENCE (xe_hw_engine_group.c:237-238, :445-453). If group is already DMA_FENCE (fast path :431-433, retry path :440), exec pushes its not-ready job at once; worker W then holds mode_sem for write and waits that job's finished fence (:346-358). Fault queues stay off hardware for whole in-fence wait, and every dma-fence exec on group blocks in down_read meanwhile.
- Proven by source and TLC: NoHoldForUnready breaks in 17 states with 2 dma-fence execs; holds with 1 exec, holds with no in-fences, holds with fast-path wait added.

## Terms
- engine group, mode_sem, cur_mode LR / DMA_FENCE, W (`resume_work`): as in 03-group-preempt-vm.md.
- fault queue: exec queue of fault-mode VM; on group list; taken off hardware when group enters DMA_FENCE.
- in-fence: dma-fence an exec must wait for before its job runs (sync without SIGNAL flag).
- not-ready job: pushed dma-fence job whose in-fence is unsignalled.
- last fence: finished fence of a queue's newest job (xe_exec.c:362-363); signals after in-fence signals and job runs.

## What author wanted to guarantee
4ac9048d05 (2025-12-12, "drm/xe: Wait on in-syncs when swicthing to dma-fence mode"): "If a dma-fence submission has in-fences and pagefault queues are running work, there is little incentive to kick ... pagefault queues off ... hardware until ... dma-fence submission is ready to run. Therefore, wait on ... in-fences of ... dma-fence submission before removing ... pagefault queues from ... hardware." v2 note: "Don't wait under lock".
Belief kept by code: "in-fences matter only when I switch". Belief W keeps: "leave DMA_FENCE when every listed dma-fence queue's last fence signalled". Each true alone; W's rule counts a not-ready job as work that needs hardware now.

## Problem statement
1. Process F: fault-mode queue F1 on compute engine 0, long job. Group LR.
2. Process A: DRM_IOCTL_XE_EXEC on render queue A1 (dma-fence VM), no in-fence. `xe_hw_engine_group_get_mode` (xe_exec.c:217-223): down_read (:426), LR != DMA_FENCE, up_read, down_write (:436), `switch_mode` (:441) -> `suspend_faulting_lr_jobs(has_deps false)`: F1 suspend() (:251), suspend_wait (:268), W queued (:280), `cur_mode = DMA_FENCE` (:391). downgrade_write (:456).
3. Process B: DRM_IOCTL_XE_EXEC on compute queue B1 (dma-fence VM) with 1 in-fence, unsignalled. B was asleep in down_read (:426) during step 2; downgrade wakes waiting readers. B reads `cur_mode` = DMA_FENCE at :433, equal to wanted mode: no switch, `has_deps` never looked at. B pushes job B42 (xe_exec.c:364), last fence = B42 finished (:363), put (:392).
4. W (on resume_wq) also woke as reader, saw DMA_FENCE, up_read, down_write: gets lock once A and B put. `wait_for_dma_fence_jobs` (:346-358): dma_fence_wait (not interruptible, :352) on A1's last fence, then B1's: B42 finished.
5. B42 finished signals only after B's in-fence signals and B42 runs. Until then W holds write: F1 off hardware; every new dma-fence exec on group sleeps in down_read (:426); creating a fault queue on group sleeps in down_write (:149).
Retry path same: B saw LR at :433, queued at down_write (:436) behind A, then sees DMA_FENCE at :440 and skips `switch_mode`. Late path: B's not-ready job pushed while list has no fault queue (:237 never reached); fault queue created later is taken off hardware at create (:153-171) and waits same fence.

## Worked example
Times in us. Job lengths and switch time are example workload values (switch time is hardware-dependent, visible in gt stat HW_ENGINE_GROUP_SUSPEND_LR_QUEUE_US, xe_gt_stats.c:155). B's in-fence is out-fence of a video-decode job V on another group, ending at 8000.

Source as is:

| time | actor | action | F1 on hardware |
|---|---|---|---|
| 0 | A | exec 41, holds write, F1 suspend + suspend_wait | yes -> no |
| 100 | B | exec 42, sleeps in down_read | no |
| 300 | A | switch done (0 + 300), W queued, downgrade | no |
| 320 | B | sees DMA_FENCE, pushes not-ready B42, put at 400 | no |
| 350 | A | pushes A41 (runs 2000), put at 420 | no |
| 420 | W | gets write, waits A41: done 350 + 2000 = 2350 | no |
| 2350 | W | waits B42: V signals 8000, B42 runs 1000, done 9000 | no |
| 9000 | W | cur_mode LR, F1 resume | no -> yes |

F1 off hardware 9000 - 300 = 8700 us. A's next frame, exec 43 at 2500, sleeps in down_read until 9000: 9000 - 2500 = 6500 us inside ioctl, although A43 has no in-fence and A41 finished at 2350.

A41 and B42 only, with fast path waiting like slow path (FAST_DEPS_FIX): B at 320 sees has_deps and F1 on list, drops lock, waits V until 8000. W gets write at 420, waits A41 until 2350, sets LR, F1 back at 2350. B at 8000 switches again: F1 off from 8000 + 300 = 8300; B42 runs 8300 .. 9300.
F1 off: (2350 - 300) + (9300 - 8000) = 2050 + 1300 = 3350 us, against 8700 us: 8700 - 3350 = 5350 us more F1 time in this 9300 us window. B42 ends 9300 - 9000 = 300 us later. A43 at 2500 no longer waits for V.

Bound: B42's own run is bounded by job timeout 5000 ms (xe_hw_engine.c:549); wait for its in-fence is bounded only by whoever signals that fence.

## What TLC says
Model `models/02-group-infence/XeHwGroup.tla` (hunt-A, PlusCal). Actors as own processes: W, ED(d) dma exec per dma queue d1/d2, FQ fault queue (create, 2 execs), environment (dma job done, in-fence signals, fault job ends). Invariant NoHoldForUnready: not (F1 off hardware with work, some dma job waiting for in-fence, no dma job running, no exec holding mode_sem). Re-run `sh run.sh` (2 workers), results.txt:

| config | setting | result | states gen / distinct |
|---|---|---|---|
| G_DepsAloneOneExec | 1 dma exec, with or without in-fence | holds | 25821 / 7500 |
| G_DepsAloneNoDeps | 2 dma execs, no in-fences | holds | 101994 / 26364 |
| G_Deps | source, 2 dma execs, in-fences allowed | broken, 17 states | 130457 / 33338 |
| G_DepsAblSlow | slow-path wait removed (before 4ac9048d05), 1 exec | broken | 3979 / 1329 |
| G_DepsFix | wait added on fast + retry path; ExclDMA, NoHoldForUnready, NoLostWakeup, ExecsFinish, FaultWorkDone | all hold | 806175 / 193764 |
| G_DepsFixLate | same fix, fault queue created any time | broken | 28778 / 8727 |
| G_Source | source, ExclDMA + 3 liveness | hold | 895283 / 213504 |

G_Deps trace: F1 created, pushes job; d1 (no in-fence) e1 -> e2 -> e3 switches to DMA_FENCE, F1 off, pushes running job, puts; d2 (unsignalled in-fence) e1 fast path, e7 pushes waiting job, puts; d1's job completes. State 17: F1 off with work, only dma job waits for in-fence, nobody holds lock.
Each actor alone holds (first 2 rows). G_DepsAblSlow shows invariant is not empty: removing 4ac9048d05's wait breaks it. G_DepsFixLate shows a fast-path wait alone is not complete: decision taken at submit goes stale when a fault queue arrives later.

## Already fixed or reported?
- a79543c10b20: `git log -G "num_in_sync|has_deps"` since 2025-06 shows only 4ac9048d05 itself. Later group commits: 2b277b5061 (stats), 6a1e7934d9 / 65b1f95802 (revert idle skip), c373eaaada (suspend error paths), 291a8fe5d9 (include). None touch :431-440.
- WebSearch titles: 2024 group series ("Add helper to wait for dma fence jobs") and 4ac9048d05 itself; nothing on fast path.
- Not checked (blocked): lore, intel-xe bodies, patchwork, drm-xe-next, drm-tip, gitlab issues.

## Fix idea and limits
- In `xe_hw_engine_group_get_mode`, when cur_mode already DMA_FENCE, `has_deps`, and group list holds a fault queue that is off hardware: up_read, `wait_syncs`, retry (same as slow path). Complete fix also needs W not to wait for jobs whose in-fences are unsignalled (G_DepsFixLate).
- Not proven: real switch time; how often 2 processes submit dma-fence work to 1 group while a fault-mode queue runs. Effect is lost GPU time and stalled exec ioctls, not wrong data. Code from Dec 2025, author active.

## Hostile review (2026-12-27)
Verdict: **UNPROVEN** (item 5: lost GPU time and ioctl latency only, no wrong data; owner has not ruled on queue suspend/resume, which is this bug's subject).

1. Code, a79543c10b20, re-read: xe_hw_engine_group.c:425 `has_deps`, :426 down_read, :433 compare (body fixed: was :431), :434 up_read, :436 down_write, :440 re-check, :441 `switch_mode`, :237-238 -EAGAIN, :448 `wait_syncs`, :456 downgrade, :347-352 wait listed non-LR last fences (not interruptible). xe_exec.c:217-221 passes syncs only when `num_in_sync`; :363 last fence set; :392 put. xe_exec_queue.c:1782-1796 returns unsignalled last fence. drm-xe-next / drm-tip not readable here.
2. Trace G_Deps (17 states):

| TLC step | action | function | file:line |
|---|---|---|---|
| 2-5 | f0-f3 | F1 created, put on list, job pushed | xe_hw_engine_group.c:149, :173; xe_exec.c:364 |
| 6-8 | e0-e2 (d1) | no in-fence; down_read, LR, up_read, down_write | :426, :433-436 |
| 9 | e3 (d1) | `switch_mode` -> suspend F1, W queued, mode DMA_FENCE | :441, :251, :280, :391 |
| 10-12 | e5, e7, e8 (d1) | downgrade, push ready job, put | :456; xe_exec.c:363-364, :392 |
| 13-14 | e0, e1 (d2) | in-fence unsignalled; down_read, mode already DMA_FENCE: has_deps never read | :426, :433 |
| 15-16 | e7, e8 (d2) | push not-ready job as last fence, put | xe_exec.c:363-364, :392 |
| 17 | dj (d1) | d1 job ends; F1 off with work, only job left waits for in-fence; W next waits it holding write | :347-352 |

3. Ablation re-run 2026-12-27 (2 workers): G_Deps broken (depth 18; state count differs run to run with 2 workers), G_DepsAblSlow broken, G_DepsAloneOneExec / G_DepsAloneNoDeps / G_DepsFix / G_Source hold, G_DepsFixLate broken. Matches. Caveat: NoHoldForUnready is a state test; it flags state 17 before W runs. It is right only because W then must wait d2's job (:347-352).
4. Trigger, unprivileged: yes. Fault-mode VM needs only render node and `has_usm` (xe_vm.c:2211-2213; Xe2 and later, xe_pci.c:114). In-fence = any syncobj in-sync on DRM_IOCTL_XE_EXEC. Real userspace: compute-runtime creates fault-mode VMs by default on LNL, BMG, PTL, NVL (`useSharedSystemUsm` true in product_helper_lnl.cpp:44, product_helper_bmg.cpp:39, product_helper_ptl.cpp:38; flags in ioctl_helper_xe.cpp:1352-1355). Any Vulkan / GL client (dma-fence VM) whose exec waits a semaphore gives an in-fence; Mesa source not readable here (gitlab refused), so frequency of in-syncs not checked from source. Setup (desktop + oneAPI app on 1 BMG) is ordinary.
5. Harm: fault-mode compute queue stays off hardware for in-fence wait (8700 us vs 3350 us in example); compositor or game exec ioctl sleeps in down_read (6500 us in example). No wrong pixels, no hang beyond in-fence. Bound: in-fence must signal (dma-fence rule), but a chain of jobs on other engines can stretch it to several job timeouts (5000 ms each, xe_hw_engine.c:549); not built here. Throughput and latency only.
6. Second read: no other wait on fast path (`has_deps` read only at :441 via `switch_mode`); W uses `dma_fence_wait`, no skip for unready jobs; group code commits since 4ac9048d05 (2b277b50613, c373eaaada2, 6a1e7934d9a, 291a8fe5d99) do not touch :425-456. Holds as code fact. Note same stall exists by design for a long ready job; this bug adds only in-fence wait time, which 4ac9048d05 itself says should not hold fault queues off.
