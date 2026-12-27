# 03 Engine group: exec on preempt-fence VM takes group into DMA_FENCE mode, but its queue is never tracked

Model and source only, Linux master a79543c10b20. Not run on hardware. Words "suspend"/"resume" below mean GuC taking 1 exec queue off and back onto hardware during a group mode switch, not device power management.

## Answer
- `xe_hw_engine_group_find_exec_mode` (xe_hw_engine_group.c:476-483) classes every exec on a preempt-fence VM as DMA_FENCE side, so each such exec takes every fault-mode queue of its group off hardware; `xe_hw_engine_group_add_exec_queue` (:146-147) never puts that queue on group list, so switch back (:346-358) ignores its job and puts fault queues back while it runs. Cost paid, exclusion not kept.
- Wrong line: :479-482 (class), not :146-147. TLC shows keeping PF queues on list (other reading) starves fault queues forever; changing class keeps every group promise source keeps today.

## Terms
- engine group: `struct xe_hw_engine_group`, engines that "share hardware resources in a way that prevents them from making progress when one is stuck on a page fault" (xe_hw_engine_group_types.h:26-30). Render+compute is 1 group (xe_hw_engine_group.c:111-113).
- mode_sem: "mutual exclusion between execution only in faulting LR mode and execution only in DMA_FENCE mode" (types.h:42-45). `cur_mode`: LR or DMA_FENCE.
- fault-mode VM: GPU page faults served; preempt-fence (PF) VM: long-running (LR) but no faults (`xe_vm_in_preempt_fence_mode`, xe_vm.h:231-234). Memory of PF VM is guarded by preempt fences: eviction waits until GuC has taken queue off hardware.
- W: `resume_work`, `hw_engine_group_resume_lr_jobs_func` (:19-53).
- last fence: finished fence of a queue's newest job, set only for non-LR VMs (xe_exec.c:362-363).

## What author wanted to guarantee
- Struct doc above: while a fault may be stuck, jobs that must finish in bounded time (dma-fence jobs) do not share hardware with faulting jobs.
- Switch back to LR waits "for dma fence jobs to complete" (:326-367) using each listed non-LR queue's last fence.
- `add_exec_queue` names PF mode explicitly and leaves those queues out (:146-147). `find_exec_mode` never mentions PF mode: PF falls into `else` (:481-482).

## Problem statement
1. Process F creates exec queue F1 on compute engine 0, fault-mode VM. `add_exec_queue` puts F1 on group list (:173). F1 runs a long job; group is LR.
2. Process P creates queue P1 on compute engine 1, PF VM. `add_exec_queue` returns at :146-147: P1 not on list.
3. P calls DRM_IOCTL_XE_EXEC on P1. `find_exec_mode` returns DMA_FENCE (:481-482), so `xe_hw_engine_group_get_mode` runs (xe_exec.c:217-223): down_read, mode LR is not DMA_FENCE, up_read, down_write (:436), `switch_mode` -> `suspend_faulting_lr_jobs`: F1 suspend() (:251), `lr.suspended = true` (:255), suspend_wait (:268), W queued (:280), `cur_mode = DMA_FENCE` (:391). Downgrade, push P1's LR job, put (xe_exec.c:392).
4. W: down_write, `wait_for_dma_fence_jobs` walks list: F1 is LR, skipped (:347); P1 not on list. Nothing to wait. `cur_mode = LR`, F1 resume() (:47-48).
5. F1 and P1's job now share hardware. Step 3 bought nothing; next P exec repeats steps 3-4.
6. If P's exec carries an unsignalled in-fence and F1 is on list, `suspend_faulting_lr_jobs` returns -EAGAIN (:237-238) and P's ioctl waits that fence itself (:448). Without F1 on list, same ioctl returns at once and job waits in scheduler. P's ioctl time depends on whether some other process has a fault-mode queue.

## Which of 2 lines is wrong
- Reading A, PF is DMA_FENCE side (keep :479-482, drop :146-147): W must then wait PF job's end before LR. An LR job has no last fence and no end (xe_exec.c:362 sets none for LR). W holds mode_sem for write forever: fault queues never return, every dma-fence exec on group blocks in down_read (:426). TLC `G_PFInList`: NoLostWakeup, ExecsFinish, FaultWorkDone all broken. Making A work needs a new step (take PF queues off hardware on switch back) that no code has.
- Reading B, PF jobs may share hardware with faulting jobs (keep :146-147, change :479-482 to test `xe_vm_in_lr_mode`): PF exec skips mode switch. Hazard left: PF preempt fence must signal while a sibling fault is stuck. Driver already relies on GuC preempting a context of this group while a fault is outstanding: step 3 itself waits (:268) for fault-mode queues to come off hardware, possibly mid-fault. So B matches driver's own assumptions.
- Today's code is neither: PF exec pays full switch, and after W exclusion is gone anyway (G_PF).

## Worked example
Group render+compute. F1 on compute engine 0, long job. P submits 100 execs on P1 in 1 second (1000000 us), no in-fences.

| step | actor | cur_mode before | after | F1 on hardware | counter SUSPEND_LR_QUEUE_COUNT |
|---|---|---|---|---|---|
| exec 1 | P | LR | DMA_FENCE | yes -> no | 0 -> 1 |
| W | worker | DMA_FENCE | LR | no -> yes (P1 job still running) | 1 |
| exec 2 | P | LR | DMA_FENCE | yes -> no | 1 -> 2 |
| ... | | | | | |
| exec 100 | P | LR | DMA_FENCE | yes -> no | 99 -> 100 |

100 suspend + suspend_wait + resume cycles of F1; after each W run P1's job and F1 share hardware again, so no cycle keeps them apart longer than switch itself. Time per cycle is hardware-dependent and shows in gt stat HW_ENGINE_GROUP_SUSPEND_LR_QUEUE_US (xe_gt_stats.c:155); at 200 us per cycle: 100 x 200 us = 20000 us = 2 percent of each second F1 spends off hardware for nothing.

In-fence case: P exec 101 carries in-fence that signals 8000 us later. With F1 on list: P's ioctl sleeps 8000 us in `wait_syncs` (:448), then switches. Without F1: ioctl returns in under 8000 us, job waits in scheduler. 8000 us - 0 us = 8000 us of ioctl time decided by another process.

## What TLC says
Model `models/03-group-preempt-vm/XeHwGroup.tla` (hunt-A model, PlusCal, re-translated) with 2 added switches: PF_IN_LIST (reading A), PF_AS_LR (reading B). Actors: W, ED(d) dma exec per dma queue, PF exec, FQ fault queue (create + 2 execs), environment (dma job done, in-fence signals, fault job ends). New invariant NoSuspendWithoutDma (F1 with work off hardware with no dma-fence submitter in model, used with DQ = {}). Re-run `sh run.sh` (2 workers), results.txt:

| config | setting | checked | result | states gen / distinct |
|---|---|---|---|---|
| G_FAlone | F only | NoSuspendWithoutDma | holds | 774 / 282 |
| G_PFOnly | source, F + PF, no dma exec | NoSuspendWithoutDma | broken, 10 states | 198 / 100 |
| G_PF | source, F + PF + 1 dma exec | ExclDMA, ExclPF | ExclPF broken | 34497 / 10533 |
| G_PFLive | source | ExclDMA + 3 liveness | holds | 101505 / 29824 |
| G_PFInList | reading A | ExclDMA, ExclPF, 3 liveness | NoLostWakeup, ExecsFinish, FaultWorkDone broken | 77807 / 22988 |
| G_PFAsLR | reading B | ExclDMA + 3 liveness | holds | 54091 / 14980 |
| G_PFAsLROnly | reading B, no dma exec | NoSuspendWithoutDma | holds | 1591 / 544 |
| G_PFAsLRExcl | reading B | ExclPF | broken (as source) | 464 / 203 |
| G_Source | no PF, 2 dma execs | ExclDMA + 3 liveness | holds | 895283 / 213504 |

G_PFInList trace: F1 created; PF exec switches LR -> DMA_FENCE (F1 off), pushes PF job; W takes write (state 20) and waits PF job, which never ends; dma exec d1 stays at down_read; F1 stays off. Lasso at state 24.
Each actor alone holds (G_FAlone, G_Source; G_PFLive keeps liveness with PF present). Ablation of protections W relies on (wait for dma jobs, suspend on add, W queued after switch) is in hunt-A REPORT C3: each removal breaks ExclDMA or NoLostWakeup.

## Already fixed or reported?
- a79543c10b20: `git log -G` on :146 and :479-482 lines since 2025-06: only c373eaaada2 (suspend error paths) and 6a1e7934d9 / 65b1f95802 (revert idle skip); neither changes class or list rule. 13 commits on xe_hw_engine_group.c since 2025-06 (graft root excluded), none about PF VMs.
- WebSearch titles: 2024 series "Parallel submission of dma fence jobs and LR jobs with shared hardware resources" (v1-v9); no title about preempt-fence VMs in groups.
- Not checked (blocked): lore, intel-xe bodies, patchwork, drm-xe-next, drm-tip, gitlab issues. Original 2024 design discussion not readable.

## Fix idea and limits
- `find_exec_mode`: return LR for every LR VM (`xe_vm_in_lr_mode`), so PF execs never switch group; xe_exec.c:370 then queues W after PF exec, W returns at :32-33.
- Not proven: whether GuC can preempt a PF context while a sibling engine is stuck on a fault (hardware); real cost per switch; how many users run PF and fault VMs on 1 GPU at once (no create rule forbids it, xe_vm.c:2211-2240).

## Hostile review (2026-12-27)
Verdict: **UNPROVEN** (items 4, 5; and fix direction). Owner has not ruled on queue suspend/resume, which is this bug's subject.

1. Code, a79543c10b20, re-read: xe_hw_engine_group.c:146-147 PF queue returns before list; :478-482 `find_exec_mode` returns DMA_FENCE for every non-fault VM; xe_exec.c:217-221 DMA_FENCE path takes group; :347 W skips LR queues; :391 mode set; xe_exec.c:362 no last fence for LR. drm-xe-next / drm-tip not readable here.
2. Trace G_PF (20 states):

| TLC step | action | function | file:line |
|---|---|---|---|
| 3-4 | f0, f1 | F1 created, listed | :149, :173 |
| 5-9 | p0-p3 | PF exec: down_read, LR, down_write, `switch_mode`: F1 suspend, W queued, mode DMA_FENCE | :426-441, :251, :280, :391 |
| 10-14 | w1, p5, w2, p7, p8 | downgrade; W reads DMA_FENCE; PF job pushed; put | :456; xe_exec.c:364, :392 |
| 15-18 | w3-w6 | W down_write, list has no non-LR queue, mode LR, F1 resume | :436, :347, :391, :47-48 |
| 19-20 | f2, f3 | F1 job pushed while PF job runs: ExclPF false | xe_exec.c:364 |

3. Ablation re-run 2026-12-27: all 9 rows match (violation state counts vary with 2 workers). G_PFInList shows reading A starves fault queues; G_PFAsLR keeps every source promise.
4. Trigger, unprivileged: yes. PF VM = VM_CREATE with LR_MODE, no FAULT_MODE (xe_vm.c:2236-2237), any render node user; fault VM on Xe2+. Real mix on 1 GPU is rare: compute-runtime picks per device either fault mode (default on LNL, BMG, PTL, NVL) or LR without faults (ioctl_helper_xe.cpp:1352-1355), so 2 processes differ only with different runtime versions or debug variables (EnableSharedSystemUsmSupport, EnableRecoverablePageFaults) or a debugger (forces fault mode). How many execs a PF process issues with direct submission not checked. Weak.
5. Harm: extra suspend/resume of fault queues per PF exec; ioctl time of PF exec depends on other process (case 6). Lost throughput only.
6. Second read against fix direction: group exists because a dma-fence that must signal may wait on hardware stuck on a fault (types.h:26-30). PF memory is guarded by preempt fences, also dma-fences: eviction waits until PF queue leaves hardware. Whether GuC can take a PF context off while a sibling fault is outstanding is hardware behaviour, not provable from source. If it cannot, reading A (exclude) is required and today's resume at :47-48 leaves a fault-vs-eviction stall; if it can, reading B (fix proposed above) is right. Source alone cannot pick, so neither harm (stall) nor fix is proven. `git log` since 2025-06: no change to :146-147 or :478-482.
