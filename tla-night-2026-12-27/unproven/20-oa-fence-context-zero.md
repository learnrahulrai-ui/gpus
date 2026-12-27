# 20 xe OA out-fence uses fence context 0; exec keeps only 1 of several OA fences as dependency

Model and source only, Linux master a79543c10b20 (checked against Linux master only). Not run on hardware.

## Answer
- xe OA "configuration active" fence is created with context 0, seqno 0 (xe_oa.c:1130). Core says context comes from `dma_fence_context_alloc` (dma-fence.h:39-40), which starts at 1 (dma-fence.c:35, :180). drm_sched keeps 1 dependency per context and drops a new fence that is not later (sched_main.c:681-696). xe exec passes every in-sync fence to it (xe_sync.c:253-263, xe_exec.c:332-333).
- Result: exec waiting on 2 OA out-fences keeps first, drops second; job may run before second OA configuration is active. No error, no warning.
- Proven by TLC: `JobAfterInputs` breaks at depth 7 (34 states generated, 23 distinct); holds with 1 stream, with unique contexts, or without dedup.

## Terms
- fence context: 64-bit id of an ordered timeline; fences of 1 context must signal in seqno order.
- OA stream: perf counter stream of 1 OA unit; config ioctl `DRM_XE_OBSERVATION_IOCTL_CONFIG` (xe_drm.h:1796-1797).
- in-sync: `drm_xe_sync` without SIGNAL flag; exec waits on its fence.
- dedup: drm_sched rule "1 dependency per context, keep later seqno".

## What author wanted to guarantee
- uAPI `DRM_XE_OA_PROPERTY_SYNCS` (xe_drm.h:2010-2016): "Output fences will signal after the new OA configuration takes effect."
- drm_sched comment (sched_main.c:681-684): "Deduplicate if we already depend on a fence from the same context. This lets the size of the array of deps scale with the number of engines involved". Built for job fences whose context is a real ordered timeline.
- i915 knew context 0 means "no timeline": it skips its own per-context shortcut when `fence->context` is 0 (i915_request.c:1535, :1551). drm_sched has no such test.
- OA fence context 0 predates history kept here (blame boundary 9d5558649f6, 2025-05-28); OA fence series "drm/xe/oa: Signal output fences" (title seen, Aug 2024).

## Problem statement
1. User opens 2 OA streams on 2 OA units (for example render OAG and media OAM), each config ioctl with a binary syncobj out-sync S1, S2.
2. `xe_oa_emit_oa_config` creates ofence 1 with `dma_fence_init(..., 0, 0, 0)` (xe_oa.c:1129-1130) and stores it in S1 via `xe_sync_entry_signal` -> `drm_syncobj_replace_fence` (xe_sync.c:308-309). Same for ofence 2 in S2. Each signals 500 us after its config batch, from a delayed work (xe_oa.c:1063-1083).
3. User calls `DRM_IOCTL_XE_EXEC` with in-syncs S1, S2. `xe_sync_entry_parse` takes each syncobj fence (xe_sync.c:150-155).
4. `xe_sync_entry_add_deps` for S1: ofence 1 not done -> `drm_sched_job_add_dependency(ofence 1)` -> stored.
5. Same for S2: loop finds stored ofence 1 with same context 0; `dma_fence_is_later(ofence 2, ofence 1)` compares seqno 0 with 0, false; ofence 2 is put and dropped (sched_main.c:685-695).
6. drm_sched runs job when ofence 1 is done. ofence 2 is never consulted.
Same drop happens for 2 OA fences inside 1 timeline point (unwrap gives both, xe_sync.c:253), and in `dma_fence_dedup_array` used by sync_file merge and syncobj transfer (dma-fence-unwrap.c:96-117).

## Worked example
2 OA streams; OAM config batch waits behind a media job on its exec queue (queue chosen by user, xe_oa.c:684). Times chosen for arithmetic; order from source.

| time (us) | actor | before | after |
|---|---|---|---|
| 0 | OAG config ioctl | - | ofence 1 (context 0, seqno 0) in S1 |
| 10 | OAM config ioctl | - | ofence 2 (context 0, seqno 0) in S2; batch queued behind 3000 us media job |
| 20 | exec ioctl, in-syncs S1, S2 | deps {} | deps {ofence 1}; ofence 2 dropped |
| 50 | OAG batch done | - | delayed work armed, 500 us |
| 550 | delayed work | ofence 1 pending | ofence 1 done |
| 551 | drm_sched | job waiting | job starts on GPU |
| 3010 | OAM batch done | old OAM config | new OAM config written |
| 3510 | delayed work | ofence 2 pending | ofence 2 done |

- Job ran 3510 us - 551 us = 2959 us before uAPI said OAM config is active; with 2000 us job, OAM counters for whole job come from old config.
- Arithmetic of step 5: seqno 0 > seqno 0 is false, so second fence loses.

## What TLC says
Model `models/20-oa-fence-context-zero/OaCtxZero.tla`, `run.sh`, `results.txt`, trace `trace-OZ_Real.txt`. Actors: Oa streams (emit config, publish ofence), Sig (delayed works, any order), Exec (adds deps in user array order, runs when kept deps done). Invariant `JobAfterInputs`: job starts only after every in-sync fence is done.

| config | meaning | result | distinct states |
|---|---|---|---|
| Real | 2 streams, context 0 both | violated | 23 |
| RealRev | user lists stream 2 first | violated | 23 |
| OneStream | 1 OA fence | holds | 8 |
| FixUniqueCtx | each ofence own context | holds | 28 |
| NoDedup | drm_sched without dedup (ablation) | holds | 28 |
| SameQueueJobs | 2 job fences, 1 real context, signal in order | holds | 20 |

Each side alone holds: OA alone (OneStream) and dedup with a real ordered context (SameQueueJobs). Together break.

## Already fixed or reported?
- Linux master a79543c10b20: `git log --since=2025-06-01 -- xe_oa.c` (OAM, wedging, unbind, buffer fixes) and sched_main.c: none changes ofence context or dedup.
- WebSearch titles: "[PATCH 4/7] drm/xe/oa: Signal output fences", "[PATCH 2/8] drm/xe/oa: Introduce 'struct xe_oa_fence'" (Aug 2024); nothing on context 0. Content not read (blocked).
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-xe-next, drm-tip.

## Fix idea and limits
- Give each ofence its own context: `dma_fence_context_alloc(1)` per fence (a per-stream context with rising seqno is wrong too: ofences can signal out of order, see writeup 19 step 4).
- Not proven: which tool opens 2 OA units and waits on both out-fences in 1 exec; same flaw for i915 context-0 fences arriving via sync_file (i915_sw_fence_work.c:88, gem/i915_gem_ttm_move.c:440) not followed.
- Kill-test note: fix is 1 argument at fence init; substance is 2 groups using "context" with 2 meanings.

## Hostile review (2026-12-27)
Source re-read at a79543c10b20 (drm-xe-next / drm-tip not readable here). TLC re-run: same 6 verdicts; counts above corrected.

| # | item | result |
|---|---|---|
| 1 | code quoted | holds: xe_oa.c:1130 `dma_fence_init(..., 0, 0, 0)` (args: context, seqno, flags); dma-fence.c:35 counter starts at 1; sched_main.c:681-696; dma-fence.h:612-618 + :592-601 (0 - 0 > 0 false) |
| 2 | trace to code | holds, table below |
| 3 | ablation | holds but thin: FixUniqueCtx and NoDedup pass, Real fails; model writes dedup rule in directly, so TLC adds little beyond reading sched_main.c |
| 4 | real trigger | path is real: OA ofence reaches drm_sched deps of an exec. Sequence: `DRM_IOCTL_XE_OBSERVATION` OP_STREAM_OPEN on OA unit 0 and on OA unit 1; `DRM_XE_OBSERVATION_IOCTL_CONFIG` on each with 1 `drm_xe_sync` {SYNCOBJ, SIGNAL} (S1, S2); `DRM_IOCTL_XE_EXEC` with in-syncs S1, S2 (no SIGNAL). Also 1 stream, 2 configs, S1 then S2, exec lists S2 second: keeps ofence 1 only. No user space found that waits 2 OA out-fences in 1 exec (Mesa unreadable here; compute-runtime has no OA config path) |
| 5 | harm | job runs with old OA configuration on unit 1: counters of that job read under wrong metric set; only a profiler sees it |
| 6 | hostile read | no compensating wait: exec does not wait CPU-side; `dma_fence_is_signaled` skip (xe_sync.c:259) only skips done fences; dedup loop does not skip done entries, so a done ofence 1 still eats ofence 2. Timeline-unwrap route (xe_sync.c:253) comes from e2cdad51ec5 (2026-10-29, newest 2 months: soft ban); binary-syncobj route does not need it. No fix since 2025-06. Fix is 1 argument (`dma_fence_context_alloc(1)`), close to banned "grep-findable one-liner" |

Trace (OZ_Real, 7 states):

| TLC step | function | file:line |
|---|---|---|
| Emit(1) | config ioctl stream 1: ofence 1 context 0 into S1 | xe_oa.c:1130-1135, xe_sync.c:309 |
| Emit(2) | same for stream 2 into S2 | same |
| AddDep (S1) | exec: parse S1 fence; add_deps -> stored | xe_sync.c:150, :259-262, xe_exec.c:333, sched_main.c:698 |
| Signal(1) | delayed work signals ofence 1 | xe_oa.c:1063-1069 |
| AddDep (S2) | context 0 = 0, seqno 0 not later: ofence 2 put | sched_main.c:685-694 |
| Run | job runs, ofence 2 pending | sched_main.c deps all done |

Verdict: UNPROVEN. Items 1, 2, 6 hold; item 4 has no real user space, item 5 harm is narrow, item 3 model is thin; fix is 1 argument.
