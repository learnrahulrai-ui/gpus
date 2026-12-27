# 16 Parallel exec queue: user fence written by first LRC to finish, job fence waits for all

Model and source only, Linux master a79543c10b20 (checked against Linux master only). Not run on hardware.

## Answer
- On an exec queue of width 2 (2 LRCs, 2 batches per exec), ring code gives every LRC its own copy of user-fence store right after its own batch (xe_ring_ops.c:669-679 loop, :440-445 store), with no wait for sibling LRC. Waiter on that user fence returns when fastest batch ends. Out-syncobj of same exec is a chain over every LRC's fence (xe_sched_job.c:301-322) and signals only after slowest batch. 2 completion signals of 1 exec disagree; in LR mode user fence is only signal allowed (xe_sync.c:139-140, :159-160).
- Proven by source and TLC: UserSeesAllDone breaks in 8 states with width 2; holds with width 1, holds for syncobj waiter, holds with join-wait fix; each protection removed breaks.

## Terms
- LRC: logical ring context, 1 per engine instance of queue; own ring, own seqno page.
- parallel queue: exec queue with width > 1 (`xe_exec_queue_is_parallel`); only video decode / enhance classes (xe_pci.c:219-221); instances must be logically adjacent (xe_exec_queue.c:1337-1339).
- user fence: `DRM_XE_SYNC_TYPE_USER_FENCE` out-sync of exec: 8-byte GPU address plus value; GPU stores value there (xe_exec.c:359, xe_sched_job.c:339-348). Waited by `DRM_IOCTL_XE_WAIT_USER_FENCE`.
- job fence: `job->fence`, dma_fence_chain of per-LRC hardware fences; drm scheduler finished fence and out-syncobjs follow it.
- join wait: parent LRC polls a semaphore each child sets after its batch (i915 design, below).

## What author wanted to guarantee
- Field doc: `@user_fence: write back value when BB is complete` (xe_sched_job_types.h:84): written for 1 BB per job.
- Job fence was built to cover all LRCs: chain of `q->width` fences (xe_sched_job.c:150-169, :301-322); `dma_fence_chain_signaled` needs every contained fence (drivers/dma-buf/dma-fence-chain.c:164-176).
- xe_sched_job.c:265-267: "Can safely check just LRC[0] seqno as that is last seqno written when parallel handshake is done." xe_ring_ops.c:673: "FIXME: Not doing parallel handshake for now". Go/join semaphores reserved in scratch page (xe_guc_submit_types.h:50-53) are never written anywhere in xe.
- i915 contrast (intel_guc_submission.c:4195-4206, :5751-5779): parent waits on every child's join semaphore before its breadcrumb, children write no breadcrumb of their own until parent says go. Completion of a parallel request there is written once, after all batches.
- Belief A (ring ops): "user fence goes after batch, so it means batch done". Belief B (parallel design): "1 exec = width batches; its completion = all of them", kept by chain fence. Each true alone; together user fence means "some batch done".

## Problem statement
1. Process P: `DRM_IOCTL_XE_EXEC_QUEUE_CREATE` width 2, instances VCS0 + VCS1. Queue Q gets `lrc[0]`, `lrc[1]`.
2. P: `DRM_IOCTL_XE_EXEC` on Q, `num_batch_buffer` 2, addresses {A, B}, 1 user fence (address U, value 41), 1 out-syncobj S (non-LR VM). `xe_exec_ioctl` copies 2 addresses (xe_exec.c:205-212), creates job (:306), arms it: chain = LRC0 fence + LRC1 fence (xe_sched_job.c:302-319), S gets finished fence (xe_exec.c:358), `job->user_fence` = {U, 41} (:359), push (:364).
3. Scheduler worker: `guc_exec_queue_run_job` -> `emit_job_gen12_video` (xe_ring_ops.c:669-679): for i = 0 and i = 1, `__emit_job_gen12_video` writes into ring i: BB_START(batch i) (:435), MI_FLUSH_DW + store 41 to U (:440-445), seqno store (:447), MI_USER_INTERRUPT (:449, :95-100). No semaphore between rings. Then `wq_item_append` hands both ring tails to GuC in 1 work-queue item (xe_guc_submit.c:1165-1188).
4. VCS0 finishes A, stores 41 at U, raises user interrupt. `xe_hw_engine_handle_irq` wakes every user-fence waiter (xe_hw_engine.c:1069). `xe_wait_user_fence_ioctl` re-reads U (xe_wait_user_fence.c:137-141), 41 >= 41: returns 0.
5. VCS1 still runs B. Chain fence, S, drm finished fence: unsignalled until VCS1 writes its seqno.
6. LR VM: step 2 cannot ask for S (`-EOPNOTSUPP`, xe_sync.c:139-140); user fence is only exec-level completion signal, and it is wrong for width 2.

## Worked example
Batch lengths are example workload values (1 frame split in 2 halves, A on VCS0, B on VCS1). Times in us; GuC loads both LRCs at 0.

| time | actor | action | U | S |
|---|---|---|---|---|
| 0 | GuC | set scheduled, VCS0 starts A, VCS1 starts B | 0 | no |
| 2000 | VCS0 | A done (0 + 2000), stores 41 at U, user irq | 41 | no |
| 2000 | P | WAIT_USER_FENCE (GTE 41) returns 0, reads both halves | 41 | no |
| 5000 | VCS1 | B done (0 + 5000), stores 41 at U again, seqno, irq | 41 | no |
| 5000 | kernel | chain: LRC0 + LRC1 fences signalled, S signalled | 41 | yes |

P reads bottom half 5000 - 2000 = 3000 us before B finished writing it. Waiter on S, same exec, returns at 5000. Same exec, 2 answers 3000 us apart.

Second exec, value 42, A2 = 1000 us, B2 = 1000 us (needs GuC to hand new tails while set runs; not proven from driver source): VCS0 runs A2 2000 .. 3000, stores 42 at 3000. VCS1 finishes B at 5000, stores 41: U goes 42 -> 41 (backward). B2 runs 5000 .. 6000, stores 42. Waiter for GTE 42 returns at 3000; both execs done at 6000: 6000 - 3000 = 3000 us early.

## What TLC says
Model `models/16-parallel-ufence/ParUfence.tla`. Actors as own processes: KMD (exec + emit + WQ item), GuC (consumes WQ item, gives tails of all LRCs at once), Eng(e) per engine running own ring (start, batch end, user-fence store, seqno store), User (waits user fence GTE Target, or syncobj). Invariants: UserSeesAllDone (user returned => every LRC finished batch Target), JobFenceAfterAll, JobFenceInOrder; action property UfMonotone. `sh run.sh`, results.txt:

| config | setting | result | states gen / distinct |
|---|---|---|---|
| U_AloneWidth1 | width 1, 2 execs, user fence | holds (+UfMonotone) | 34 / 24 |
| U_AloneSyncobj | width 2, user waits syncobj, chain over all LRCs | holds (+JobFenceInOrder, JobFenceAfterAll) | 464 / 232 |
| U_Source | width 2, user fence, source | UserSeesAllDone broken, 8 states | 69 / 41 |
| U_SourceGang | same, GuC gives job 2 only after both LRCs end job 1 | broken, 8 states | 41 / 27 |
| U_SourceCross | width 2, 2 execs, counter use | UfMonotone broken, 15 states | 251 / 124 |
| U_AblChain | syncobj, chain only LRC0 | JobFenceAfterAll broken | 63 / 38 |
| U_AblUfBeforeBBW1 | width 1, store before batch end | broken | 14 / 11 |
| U_Fix | LRC0 join-waits siblings, only LRC0 stores | all hold | 397 / 192 |
| U_FixT2 | fix, Target 2 | holds (+UfMonotone) | 228 / 112 |
| U_FixAblJoin | fix without join wait | broken | 66 / 40 |

U_Source trace: 2 submits, GuC gives job 1, Eng0 starts, batch end, stores 1, User wakes; Eng1 never started batch 1.
Each actor alone holds (rows 1-2). U_SourceGang shows no cross-job overtaking is needed. Ablations show each protection (chain, store-after-batch, join wait) is what holds its invariant.

## Already fixed or reported?
- a79543c10b20: `git log --since=2025-06-01` on xe_ring_ops.c, xe_sched_job.c, `-G user_fence` on xe: no commit touches per-LRC user-fence store or handshake. Lines date from before history window (boundary commit 9d5558649f6 / 7b1166dee84).
- WebSearch titles: nothing on parallel + user fence.
- Not checked (blocked): lore, intel-xe bodies, patchwork, drm-xe-next, drm-tip, gitlab issues, IGT source, Mesa (gitlab.freedesktop.org blocked). User space read (review 2026-12-27): intel/media-driver 8d86c52ce485 creates width 2..N queues (mos_gpucontext_specific_next_xe.cpp:184-197) but passes only SYNCOBJ / TIMELINE_SYNCOBJ syncs (mos_bufmgr_xe.c:1301, mos_synchronization_xe.c:520-607), no user fence; intel/compute-runtime uses user fences but always `create.width = 1` (shared/source/os_interface/linux/xe/ioctl_helper_xe.cpp:1761).

## Fix idea and limits
- Emit join wait on LRC0 before its user-fence store and seqno (use reserved go/join semaphores), and emit user-fence store on LRC0 only; or, for width > 1, write user fence from CPU after `job->fence` (as bind path does, xe_sync.c:310-324).
- Not proven: any user space that combines width > 1 with user fences (media-driver: width > 1, syncobjs only; compute-runtime: user fences, width 1; Mesa, IGT not readable here); cross-job backward value needs GuC tail handling. Effect: wrong answer (user reads unfinished output), nothing crashes. Kernel-internal consumer `xe_sched_job_completed` sits on reset path (banned) and is not counted.

## Hostile review (2026-12-27)
Source re-read at a79543c10b20; drm-xe-next / drm-tip not readable here. TLC re-run in /tmp copy (2 workers): U_Source violated 63 / 38, U_AblChain 65 / 39, U_SourceGang 44 / 28, U_SourceCross 250 / 124; other rows identical. Counts of violated rows move with worker scheduling; verdicts identical.

| # | item | result |
|---|---|---|
| 1 | code quoted | holds: xe_ring_ops.c:669-679 loop over `q->width`, :673 FIXME, :435 BB_START, :440-445 ufence store, :447 seqno, :449 irq; xe_exec.c:359; xe_sched_job.c:301-322, :265-267 |
| 2 | trace to code | holds, table below |
| 3 | ablation | holds: U_Fix / U_FixT2 pass; join wait off (U_FixAblJoin), store before batch end, chain over LRC0 only each break |
| 4 | real trigger | weak: ioctl sequence exists (EXEC_QUEUE_CREATE width 2 on video decode, EXEC with 2 batches + 1 DRM_XE_SYNC_TYPE_USER_FENCE + SIGNAL, WAIT_USER_FENCE). No user space found doing it: media-driver uses width > 1 with syncobjs only; compute-runtime uses user fences with width 1 only (file paths in "Already fixed" above). Mesa, IGT unreadable |
| 5 | harm | conditional: waiter reads 2nd half of output before VCS1 finished; only for a program that does item 4 |
| 6 | hostile read | no handshake anywhere: scratch go/join semaphores (xe_guc_submit_types.h:50-53) have no writer; copy-class loop (xe_ring_ops.c:662-666) is same shape but copy class is not in `multi_lrc_mask` (xe_pci.c:219-221, xe_exec_queue.c:1451-1453). No fix since 2025-06 (log of xe_ring_ops.c: ULLS, watchdog, aux inval only). FIXME at :673 shows authors know handshake is missing; user-fence effect is not written anywhere |

Trace (U_Source, this run, 7 states):

| TLC step | function | file:line |
|---|---|---|
| KmdSubmit | xe_exec_ioctl -> xe_sched_job_arm, init_user_fence, push | xe_exec.c:355-364 |
| GucConsume | wq_item_append: 1 item, tails of lrc[0] and lrc[1] | xe_guc_submit.c:1165-1188 |
| EngStart(0) | start seqno store, BB_START on ring 0 | xe_ring_ops.c:431-435 |
| EngBatchEnd(0) | batch A ends | (hardware, ring 0) |
| EngUfence(0) | MI_FLUSH_DW + store value to user address | xe_ring_ops.c:440-445 |
| UserWake | irq wakes ufence_wq; do_compare passes | xe_hw_engine.c:1069, xe_wait_user_fence.c:139 |
| (Eng1 idle) | ring 1 batch B not started; chain fence unsignalled | xe_sched_job.c:301-322 |

Verdict: UNPROVEN. Items 1-3 and 6 hold; item 4 (no real user space combines width > 1 with user fence) and so item 5 are weak.
