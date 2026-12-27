# 19 xe user fences: timeline chain meant to order writebacks still writes newer value first

Model and source only, Linux master a79543c10b20 (checked against Linux master only). Not run on hardware.

## Answer
- xe orders user-fence writebacks by putting each fence into a kernel timeline syncobj and writing user memory from chain-node signal callbacks (xe_sync.c:310-331). When contained fence of point 2 completes before point 1's, node 2 re-arms its callback onto fence 1, behind node 1. When fence 1 signals, both nodes' irq_work items are pushed onto 1 per-CPU lock-free list that runs newest-first (kernel/irq_work.c:107, :250-252). Node 2 signals first, its writeback is queued first on ordered workqueue, user memory ends at older value.
- Reachable on OA config ioctl user fences (out-fences finish out of order); on VM bind only in a cross-CPU window of microseconds.
- Proven by TLC: `WriteOrder` breaks at depth 10 (30 states generated, 25 distinct; 1 CPU); breaks only with out-of-order completion plus newest-first irq_work; holds with first-in-first-out irq_work or in-order completion.

## Terms
- user fence: `DRM_XE_SYNC_TYPE_USER_FENCE`; kernel writes a 64-bit value to a user address when work is done; user waits with `DRM_IOCTL_XE_WAIT_USER_FENCE` (negative timeout = wait forever, xe_drm.h:1715-1721).
- chain node: `dma_fence_chain`, 1 timeline point; it is done when its own contained fence and every earlier point's fence are done.
- irq_work: small callback run from a self-interrupt on same CPU; queued with `irq_work_queue`.
- ordered_wq: xe workqueue running 1 item at a time in queue order (xe_device.c:531).
- ofence: OA "configuration active" fence (xe_oa.c:1129-1130).

## What author wanted to guarantee
Commit adda4e855ab (Oct 2025): "Use drm_syncobj (via dma-fence-chain) to guarantee that each user fence signals in order, regardless of the signaling order of the attached fences. Ensure user fence writebacks to user space occur in the correct sequence." Goal: "Prevent application hangs caused by out-of-order fence signaling". Belief: chain node 2 cannot signal before chain node 1. True for "is done" state; false for order in which signal callbacks run.

## Problem statement
1. OA config 1: `DRM_XE_OBSERVATION_IOCTL_CONFIG` -> `xe_oa_config_locked` -> `xe_oa_parse_syncs` gives user fence timeline value 1 (`++stream->ufence_timeline_value`, xe_oa.c:1545-1549) -> `xe_oa_emit_oa_config` submits config batch, creates ofence 1, calls `xe_sync_entry_signal` (xe_oa.c:1132-1135).
2. `xe_sync_entry_signal`: `drm_syncobj_add_point(ufence_syncobj, node 1, ofence 1, 1)` (xe_sync.c:313), takes head = node 1 (:318), `dma_fence_add_callback(node 1, user_fence_cb)` (:320). Enabling node 1 walks chain, ofence 1 not done, so node 1's chain callback goes on ofence 1's list (dma-fence-chain.c:145-161).
3. A user fence makes `num_signal` 1, so ioctl does not wait (xe_oa.c:1153-1166). Config 2 follows at once: value 2, node 2, chain callback on ofence 2.
4. Each config batch completion runs `xe_oa_config_cb`, which arms a delayed work of 500 us on unbound `system_dfl_wq` (xe_oa.c:1072-1083). Both timers land in same jiffy bucket; timer wheel adds at head (timer.c:617) and expires from head (timer.c:1776-1780), so work 2 is queued first; first free kworker takes work 2 first (if 2 kworkers take both, order is open; OaReal2Cpu covers it); ofence 2 signals first (xe_oa.c:1063-1069).
5. ofence 2 signals: node 2's callback queues node 2 irq_work (dma-fence-chain.c:135-141). It runs: walk finds ofence 1 not done, adds node 2's callback to ofence 1's list, after node 1's (dma-fence.c:724).
6. ofence 1 signals: callbacks run in list order (dma-fence.c:392-394): node 1 queued, node 2 queued, both with interrupts off. `llist_add` puts each at list head; run takes whole list and walks from head (irq_work.c:250-252): node 2 runs first, all fences done, `dma_fence_signal(node 2)` (dma-fence-chain.c:122-131) -> `user_fence_cb` -> `queue_work(ordered_wq, worker 2)` (xe_sync.c:101-113). Then node 1 -> worker 1.
7. ordered_wq: worker 2 writes 2, worker 1 writes 1 (xe_sync.c:78-99). User memory ends at 1.

## Worked example
OA stream, 1 user address A (8 bytes), HZ 1000 (1 jiffy = 1000 us). Values chosen for arithmetic; order from source.

| time (us) | actor | before | after |
|---|---|---|---|
| 0 | config ioctl 1 | A = 0 | node 1 on ofence 1 |
| 20 | config ioctl 2 | - | node 2 on ofence 2 |
| 100 | batch 1 done | - | timer 1 expires at tick 1000 |
| 130 | batch 2 done | - | timer 2, same tick 1000 |
| 1000 | timer wheel | bucket: timer 2, timer 1 | work 2 queued, then work 1 |
| 1005 | kworker | ofence 2 pending | ofence 2 done; node 2 irq_work re-arms on ofence 1 |
| 1010 | kworker | ofence 1 pending | ofence 1 done; irq list: node 2, node 1 |
| 1011 | irq_work | - | node 2 signalled, worker 2 queued; node 1 signalled, worker 1 queued |
| 1020 | ordered_wq | A = 0 | A = 2, wake |
| 1025 | ordered_wq | A = 2 | A = 1, wake |

- Gap check: 130 us - 100 us = 30 us < 1000 us, so both timers share tick 1000.
- Waiter `WAIT_USER_FENCE(A >= 2, timeout -1)` that reads after 1025 us sees 1 and sleeps; no further write comes, wait never ends. Any later wait for A >= 2 also never ends.

VM bind: bind out-fence is a `dma_fence_array` (xe_vm.c:3678-3680) whose parts (bind job, last TLB invalidation fences, xe_vm.c:3669-3676) finish in order; array signal adds a 2nd newest-first irq_work layer, which restores order on 1 CPU (model BindReal1Cpu holds). On 2 CPUs, node 2 can find array 1 already marked done before node 1's irq_work ran on other CPU (BindReal2Cpu breaks); window is between array 1 signal and node 1 irq_work on same CPU, about microseconds; timing not proven.

## What TLC says
Model `models/19-ufence-chain-order/UfenceChain.tla`, `run.sh`, `results.txt`, traces `trace-UC_OaReal1Cpu.txt`, `trace-UC_BindReal2Cpu.txt`. Actors: Producer (ioctls, runs on a CPU only when that CPU's irq_work list is empty), Signal (contained fences; 1 per irq-off region for OA, several for hw-fence batch), Irq per CPU (take list, run items), Writer (ordered_wq). Invariant `WriteOrder`: values reach memory in point order.

| config | meaning | result | distinct states |
|---|---|---|---|
| OaReal1Cpu | OA, out-of-order ofences, newest-first irq_work | violated | 25 |
| OaReal2Cpu | same, 2 CPUs | violated | 38 |
| OaInOrder1Cpu | ofence 1 always before ofence 2 | holds | 18 |
| OaFifo1Cpu | irq_work first-in-first-out (ablation) | holds | 23 |
| OaNoChain1Cpu | callback on ofence directly (before adda4e855ab) | violated | 13 |
| OaFix2Cpu | writer writes value n only after n-1 | holds | 47 |
| BindReal1Cpu | arrays, batched, in order | holds | 31 |
| BindNoArray1Cpu | batched, no array layer | violated | 22 |
| BindNoChain1Cpu | arrays, no chain (before adda4e855ab) | violated | 18 |
| BindReal2Cpu | arrays, 2 CPUs | violated | 92 |
| BindFix2Cpu | ordered writer | holds | 96 |

Each piece alone holds: in-order completion holds; first-in-first-out irq_work holds; only both together break (1 CPU). NoChain configs reproduce what adda4e855ab fixed; BindReal1Cpu shows that fix works for binds only because 2 newest-first layers cancel.

## Already fixed or reported?
- Linux master a79543c10b20: `git log --since=2025-06-01` on xe_sync.c, dma-fence-chain.c, irq_work.c: no change to node callback order or ufence writeback order after adda4e855ab.
- WebSearch titles: "dma-buf/fence-chain: Speed up processing of rearmed callbacks" (intel-xe, Aug 2025) touches re-arm path; content not read (lists.freedesktop.org blocked); not in master.
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-xe-next, drm-tip.

## Fix idea and limits
- Do not derive write order from callback order: let user_fence_worker write values in timeline order (keep per-syncobj list, write all ufences up to highest done point in ascending value), or use `dma_fence_chain_find_seqno` result plus a per-queue "last written" check.
- User space (review 2026-12-27): compute-runtime reuses 1 paging-fence address per VM with rising values for every VM bind (drm_neo.cpp:1869-1890), by default does not wait between binds (drm_neo.cpp:2018-2025), and later waits with timeout -1 (drm_neo.cpp:1636-1646). OA config user fences: no reader found (Mesa unreadable here; compute-runtime has no OA config path).
- Not proven: OA user space that reuses 1 address; how often 2 OA timers share a tick; real width of cross-CPU bind window.

## Hostile review (2026-12-27)
Source re-read at a79543c10b20 (drm-xe-next / drm-tip not readable here). TLC re-run in /tmp copy: all 11 rows give same verdict; counts above corrected to this run.

| # | item | result |
|---|---|---|
| 1 | code quoted | holds; every step re-read: xe_sync.c:313-320, :101-113, :78-99; dma-fence-chain.c:122-161, walk :50-75 tests only contained fences; dma-fence.c:392, :724; irq_work.c:107, :250-252; timer.c:617, :1776 |
| 2 | trace to code | holds, table below |
| 3 | ablation | holds: OaFix2Cpu, BindFix2Cpu pass; FIFO irq_work (OaFifo1Cpu) and in-order ofences (OaInOrder1Cpu) each make it pass, so each of 2 facts is needed |
| 4 | real trigger | OA: `DRM_IOCTL_XE_OBSERVATION` (OP_STREAM_OPEN, OA unit 0), then 2 x `DRM_XE_OBSERVATION_IOCTL_CONFIG`, each with 1 `drm_xe_sync` {USER_FENCE, SIGNAL, same address A, values 1 then 2}; both config batches end inside 1 jiffy (normal: 2 short LRI batches on 1 queue, xe_oa.c:681-713). Deterministic on 1 CPU after that. Bind: compute-runtime pattern is real, but needs 2 CPUs inside a window of microseconds; not proven |
| 5 | harm | A ends at 1 after 2 was written; `DRM_IOCTL_XE_WAIT_USER_FENCE` (GTE 2, timeout -1) blocks until signal or until a later write (none comes); with finite timeout returns -ETIME |
| 6 | hostile read | no later step re-orders: `user_fence_worker` writes `ufence->value` with no compare (xe_sync.c:78-99); ordered_wq keeps queue order; ofence ops have no `.signaled` (xe_oa.c:1095-1098), so no early signal path; node 2's callback re-arm on ofence 1 is behind node 1 (list_add_tail). 1-CPU bind path holds because array signal adds 2nd newest-first layer; user binds always carry TLB fences (SKIP_TLB_WAIT only internal, xe_vm.c:956, :1044). No fix since adda4e855ab (log of xe_sync.c, dma-fence-chain.c, irq_work.c) |

Trace (UC_OaReal1Cpu, 10 states):

| TLC step | function | file:line |
|---|---|---|
| Produce(1) | config 1: add_point node 1, user_fence_cb on node 1; enable -> cb on ofence 1 | xe_sync.c:313-320, dma-fence-chain.c:145-161 |
| Produce(1) | config 2: same, cb of node 2 on ofence 2 | same |
| Signal({2},1) | work 2 first: dma_fence_signal(ofence 2) -> node 2 irq_work queued | xe_oa.c:1063-1069, dma-fence-chain.c:135-141 |
| Take, RunOne | node 2 walk: ofence 1 pending -> cb on ofence 1 behind node 1 | dma-fence-chain.c:122-131, dma-fence.c:724 |
| Signal({1},1) | ofence 1: callbacks node 1, node 2 -> 2 irq_work pushes | dma-fence.c:392, irq_work.c:107 |
| Take, RunOne | list head = node 2: all done, signal node 2 -> worker 2 queued | irq_work.c:250-252, xe_sync.c:108-113 |
| Write | ordered_wq writes 2 (then node 1 -> worker 1 writes 1) | xe_sync.c:78-99 |

Verdict: SOLID for OA config path (deterministic order once both config completions share 1 timer bucket; promise of adda4e855ab broken; hang of WAIT_USER_FENCE). Caveat: no shipping OA user of user fences confirmed. VM-bind sub-claim: UNPROVEN (item 4 timing).
