# 01 OA no-preempt stream: queue leaves profiling with engine-class timeslice, not its own

Model and source only, Linux master a79543c10b20. Not run on hardware.

## Answer
- When an OA stream opened with NO_PREEMPT is disabled or closed, `xe_oa_enable_preempt_timeslice` (xe_oa.c:1596-1610) writes engine-class timeslice and preempt timeout into exec queue, not values queue held before stream. A queue created with its own timeslice 5000 us runs at 1000 us for rest of its life.
- Proven by reading every writer of `q->sched_props.timeslice_us` and by TLC: `RestoreKeepsOwner` breaks in 18 states; each actor alone holds.

## Terms
- exec queue: kernel object holding 1 GPU context and its jobs (`struct xe_exec_queue`).
- `q->sched_props`: per-queue copy of timeslice_us and preempt_timeout_us; `init_policies` sends it to GuC (xe_guc_submit.c:520-543; timeslice goes out as "execution quantum", :534).
- `eclass->sched_props`: per-engine-class value; sysfs changes it (xe_hw_engine_class_sysfs.c:244 timeslice, :387 preempt timeout). Existing queues keep own copy.
- GuC: firmware scheduler on GPU.
- OA stream: GPU performance-counter stream. NO_PREEMPT: "Allow preemption and timeslicing to be disabled for stream exec queue" (xe_drm.h:1998-2001).

## What author wanted to guarantee
- Commit 406d058dc323 "drm/xe/oa/uapi: Allow preemption to be disabled on ... stream exec queue" (June 2024; title from search, body not readable here). Code comment xe_oa.c:1601: "try to revert both to original, irrespective of error".
- Promise: after stream stops, queue runs as before stream.
- Queue owner's timeslice is an accepted decision: uAPI xe_drm.h:1366-1367 "set ... queue timeslice duration in microseconds"; range-checked and stored at xe_exec_queue.c:861-875.
- i915 did same job with a flag bit: `intel_context_set_nopreempt` / `intel_context_clear_nopreempt` (i915/gt/intel_context.h:367-376, used i915_perf.c:3579-3580, :3605-3606). Clearing a bit cannot lose context's own settings. xe replaced bit with overwriting value, and keeps no copy of old value.

## Problem statement
Real defaults: class timeslice 1000 us (xe_hw_engine.c:552), class preempt timeout 640000 us (xe_hw_engine.h:39, Kconfig.profile:41, stored xe_hw_engine.c:555), allowed timeslice range 1..10000000 us (xe_hw_engine.h:29, :34).
1. Process P calls DRM_IOCTL_XE_EXEC_QUEUE_CREATE on a compute engine with extension SET_PROPERTY_TIMESLICE = 5000. `xe_exec_queue_create` copies class values: timeslice 1000, preempt 640000 (xe_exec_queue.c:238-240). Extensions run next (:262-268); `exec_queue_set_timeslice` stores 5000 (:873).
2. First exec registers queue with GuC; `init_policies` reads 5000 (xe_guc_submit.c:524).
3. P (OA open looks queue up in opener's own file, xe_oa.c:2273-2274, so profiler runs inside P, for example a metrics library) opens OA stream with EXEC_QUEUE_ID and NO_PREEMPT; privileged check xe_oa.c:2295-2309. Open enables stream (:2084-2086) -> `xe_oa_disable_preempt_timeslice` (:1612-1631) -> `guc_exec_queue_set_timeslice(q, 0)`: 5000 is not 0, so `q->sched_props.timeslice_us = 0` (xe_guc_submit.c:2378), message queued (:2379). Same for preempt timeout: 640000 -> 0 (:2397).
   From here 5000 is stored nowhere in driver.
4. P calls DRM_XE_OBSERVATION_IOCTL_DISABLE (xe_oa.c:1749) or closes stream fd (:1801-1802). `xe_oa_disable_locked` (:1660-1661) -> `xe_oa_enable_preempt_timeslice` -> `set_timeslice(q, stream->hwe->eclass->sched_props.timeslice_us)` = 1000 (:1602). `stream->hwe` is chosen from queue's own gt and class (xe_oa.c:2206), so this is queue's class value.
5. Queue keeps 1000 until destroyed. Only other writers of these fields are xe_oa.c:1602, :1603, :1618, :1622 (grep of `set_timeslice` / `set_preempt_timeout` callers). Nothing warns; devcoredump also reports 1000.

Second path, no extension: admin writes 2000 to sysfs timeslice_duration_us after queue Q2 was created with 1000. Q2 keeps 1000 (own copy). After 1 OA cycle on Q2, Q2 gets 2000, unlike every other queue created before that write. Preempt timeout behaves same way through sysfs preempt_timeout_us (:387); no uAPI sets it per queue, so for preempt timeout only this sysfs path differs.

## Worked example
Queue Q1 of process P, compute engine, 1 other runnable context of same priority on that engine.

| step | actor | Q1 timeslice before | after | GuC told | note |
|---|---|---|---|---|---|
| 1 | P create | - | 1000 | - | copy of class value |
| 2 | P create ext | 1000 | 5000 | - | xe_exec_queue.c:873 |
| 3 | P first exec | 5000 | 5000 | 5000 | registration |
| 4 | OA enable | 5000 | 0 | 0 | preempt timeout 640000 -> 0 |
| 5 | OA disable | 0 | 1000 | 1000 | class value, not 5000 |
| 6 | later | 1000 | 1000 | 1000 | until queue destroyed |

Effect in 1 second = 1000000 us with Q1 and 1 other context runnable: before profiling Q1's slice ends 1000000 / 5000 = 200 times; after profiling 1000000 / 1000 = 1000 times. 1000 - 200 = 800 more forced switches per second for Q1, chosen by nobody.

Sysfs path: Q2 created at 1000; admin writes 2000; Q2 still 1000; OA enable 1000 -> 0; OA disable 0 -> 2000. Q3, created at same time as Q2 and never profiled, stays 1000. 2000 - 1000 = 1000 us difference between 2 queues that had equal settings.

## What TLC says
Model `models/01-oa-restore/OaRestore.tla` (copied from hunt-C, values changed to real microseconds: 1000 boot class, 2000 sysfs, 5000 owner). Actors: Owner (create), Admin (sysfs), User (first exec), Oa with Setter (skip-if-equal, write q value, add message), Worker (registration and SET_SCHED_PROPS, reads q value at run time). Invariants: `GucAgrees` (quiet => GuC value = q value), `RestoreKeepsOwner` (quiet, stream stopped after 1+ cycles => q value = value owner had), `NoPreemptHolds` (quiet, stream on => GuC 0). Re-run with `sh run.sh` (1 worker), results.txt:

| config | setting | result | states generated / distinct |
|---|---|---|---|
| OwnerAlone | extension, no OA | holds | 4 / 4 |
| SysfsAlone | sysfs write, no OA | holds | 13 / 11 |
| OaAlone | 2 OA cycles, no extension, no sysfs | holds | 1224 / 579 |
| BugOwnerOa | extension + 1 OA cycle | RestoreKeepsOwner broken | 225 / 125 |
| BugSysfsOa | sysfs + 1 OA cycle | RestoreKeepsOwner broken | 866 / 420 |
| Fix | save q value at enable, restore it; extension + sysfs + 2 cycles | holds | 3026 / 1158 |

Trace BugOwnerOa (log-OaRestore_BugOwnerOa.txt): Create q=5000; Submit; OaStart; set 0; OaStop; set 1000; Register GuC=1000; 2 messages send 1000. State 18 breaks.

Ablation on Fix: write-before-message order removed (xe_guc_submit.c:2378 before :2379) -> GucAgrees broken (298 / 147); init_policies at registration removed (xe_guc_submit.c:1088-1089) -> GucAgrees broken (12 / 10). Both protections exist in source, so GuC always ends equal to q value; wrong value is in q itself.

## Already fixed or reported?
- a79543c10b20: lines xe_oa.c:1602-1603 unchanged since start of local history (2025-05-28); `git log -S` on `stream->hwe->eclass->sched_props.timeslice_us` and `set_preempt_timeout(q, stream` since 2025-06 shows only graft-boundary merges, no change. 61 non-merge xe_oa.c commits since 2025-06 read by title: none touch no-preempt restore.
- WebSearch titles: only 2024 series "drm/xe/oa: Add NO_PREEMPT property", "Exec queue op's to enable/disable preemption and timeslicing". Nothing about restoring queue's own value.
- Not checked (blocked): lore, intel-xe list bodies, patchwork, drm-xe-next, drm-tip, gitlab issues. github commit page for 406d058dc323 was rate-limited twice, not read.

## Fix idea and limits
- Save `q->sched_props.timeslice_us` and `preempt_timeout_us` in stream inside `xe_oa_disable_preempt_timeslice`, restore those 2 numbers. Or i915 shape: a per-queue no-preempt flag that `init_policies` reads.
- Not proven: what GuC does with each value; whether shipped user space combines TIMESLICE extension with NO_PREEMPT; impact needs privileged OA (perf paranoid check).
