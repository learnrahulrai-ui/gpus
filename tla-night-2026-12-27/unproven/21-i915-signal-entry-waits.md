# 21 i915 execbuf: signal-only timeline entry makes request wait for syncobj's earlier work

Model and source only, Linux master a79543c10b20 (checked against Linux master only). Not run on hardware. Paths relative to drivers/gpu/drm/i915.

## Answer
- In timeline-fences extension, an entry with only `I915_EXEC_FENCE_SIGNAL` still reads syncobj's current fence (gem/i915_gem_execbuffer.c:2869), keeps it when requested point is not yet on timeline (:2879-2880, chain lookup returns -EINVAL without touching fence, dma-fence-chain.c:96-98), stores it (:2929), and `await_fence_array` waits on every stored fence (:3019-3035, called :3274-3275). uAPI says SIGNAL means "Return request completion fence as output" (include/uapi/drm/i915_drm.h:1337-1338); only WAIT means wait.
- Result: request signalling point 2 cannot start until whatever signalled point 1 (any engine, any process) has finished. Same for point 0 (binary syncobj): new signaller waits on old fence. Legacy `I915_EXEC_FENCE_ARRAY` path (:2988-2995) and xe (xe_sync.c:171-177) fetch nothing for signal entries.
- Nothing fails; GPU engines that should overlap run one after another.
- Proven by TLC: `AwaitOnlyWait` breaks at depth 3 (4 states); legacy, xe and fixed timeline path hold.

## Terms
- timeline syncobj: kernel object holding a chain of points (u64 values); point n is done when its fence and all earlier points' fences are done.
- head: newest chain node in syncobj.
- request: i915 unit of GPU work on 1 engine; `i915_request_await_dma_fence` makes it start only after a fence.

## What author wanted to guarantee
- uAPI text (i915_drm.h:1334-1338): WAIT = "Wait for the input fence before request submission", SIGNAL = "Return request completion fence as output".
- Code comment at :2902-2908 says signal entries need a preallocated chain; nothing says signal entries wait. Ordering of points is already kept by chain itself (dma-fence-chain.c:164-176: node done only when all earlier contained fences done), so extra wait protects nothing.
- Code is old (blame boundary ^ce924116e43, 2025-05-28; timeline support from 2020, title "drm/i915: add syncobj timeline support" seen in search).

## Problem statement
1. Process P1, render engine: `DRM_IOCTL_I915_GEM_EXECBUFFER2` with timeline extension entry {syncobj T, point 1, SIGNAL}. Request A built, `signal_fence_array` adds point 1 = A (:3037-3062). A runs 4000 us.
2. Process P2 (Vulkan queue on copy engine, same shared timeline semaphore), execbuf with entry {T, point 2, SIGNAL}.
3. `add_timeline_fence_array`: `fence = drm_syncobj_fence_get(T)` = node 1 (:2869). Flags has SIGNAL, so missing-fence and missing-point errors are skipped (:2871-2887). `dma_fence_chain_find_seqno(&fence, 2)`: head seqno 1 < 2, returns -EINVAL, fence still node 1. Stored as `f->dma_fence` (:2929).
4. `eb_fences_add` -> `await_fence_array` -> `i915_request_await_dma_fence(B, node 1)` (:3025-3031) -> chain unwrapped, B waits on A (i915_request.c:1357-1376).
5. B starts only after A completes. Point 2 is published as B (:3050-3054).

## Worked example
Timeline T shared by 2 Vulkan queues (render, copy). Times chosen for arithmetic; order from source.

| time (us) | actor | before | after |
|---|---|---|---|
| 0 | P1 execbuf, signal T=1 | T empty | T head = node 1 (A) |
| 0-4000 | render engine | - | A runs |
| 100 | P2 execbuf, signal T=2 only | - | B stored fence = node 1, B waits on A |
| 4000 | render engine | A running | A done |
| 4000-5500 | copy engine | B waiting | B runs 1500 us |

- Real: B finishes at 4000 us + 1500 us = 5500 us.
- uAPI behaviour (legacy path, xe): B starts at 100 us, finishes 100 us + 1500 us = 1600 us; point 2 still reports done only at 4000 us because chain waits for point 1.
- Delay added to copy work: 5500 us - 1600 us = 3900 us, with no change in what any waiter observes.

## What TLC says
Model `models/21-i915-signal-entry-waits/I915SignalAwait.tla`, `run.sh`, `results.txt`, trace `trace-IS_Timeline.txt`. Actors: ClientA (signals T=1), ClientB (signal-only T=2), GpuA, GpuB. `AwaitOnlyWait`: B waits on nothing (it has no WAIT entry). `NeverOverlap` (witness): when B follows A, B never runs while A is unfinished.

| config | meaning | AwaitOnlyWait | NeverOverlap | distinct states |
|---|---|---|---|---|
| Timeline | real timeline path | violated | holds (forced serial) | 4 / 19 |
| Legacy | FENCE_ARRAY path | holds | violated (overlap possible) | 18 / 9 |
| Xe | xe signal entry | holds | violated | 18 / 9 |
| TimelineFix | store fence only for WAIT | holds | violated | 18 / 9 |

Ablation: removing fetch for signal entries (TimelineFix) restores overlap; it is only piece causing wait.

## Already fixed or reported?
- Linux master a79543c10b20: blame of :2866-2900 and :3019-3035 is history boundary (unchanged since 2025-05-28); execbuf commits since 2025-06 (fence-entry err reset 31643dc8981, bounds, relocation) do not touch it.
- WebSearch titles: Lionel Landwerlin "drm/i915: timeline semaphore support" series (2020); nothing on signal entries waiting. Content not read (blocked).
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-tip, Mesa source (whether anv uses this extension for every syncobj).

## Fix idea and limits
- In `add_timeline_fence_array` fetch/store fence only when `I915_EXEC_FENCE_WAIT` is set, as `add_fence_array` does (:2988-2995).
- Not proven: share of real workloads that signal 1 timeline from several engines (D3D12 fences in vkd3d-proton, from memory, unverified); no deadlock found: awaited fences always exist before request, so cycle is impossible except with I915_EXEC_FENCE_SUBMIT pairs whose batches wait on each other (not modelled).
- Impact class: lost overlap (performance), plus uAPI sentence false. No wrong data.

## Hostile review (2026-12-27)
Source re-read at a79543c10b20 (drm-tip not readable here; Mesa not readable: gitlab.freedesktop.org blocked, GitHub mirror not enabled for this session). TLC re-run: same 8 verdicts; counts above corrected.

| # | item | result |
|---|---|---|
| 1 | code quoted | holds: gem/i915_gem_execbuffer.c:2869 fetch for every entry, :2880 find_seqno leaves head on -EINVAL, :2882 error only without SIGNAL, :2929 stored, :3019-3031 await every stored fence, :3275 call; legacy :2988-2995 fetches only with WAIT |
| 2 | trace to code | holds, table below |
| 3 | ablation | holds but thin: model writes "Timeline + head pending -> await A" into SubmitB, so AwaitOnlyWait failing restates source; TimelineFix just deletes that line |
| 4 | real trigger | ioctl sequence real: P1 `DRM_IOCTL_I915_GEM_EXECBUFFER2` + `I915_EXEC_USE_EXTENSIONS` + `DRM_I915_GEM_EXECBUFFER_EXT_TIMELINE_FENCES` {T, point 1, SIGNAL} on render; P2 same ext {T, point 2, SIGNAL} on copy engine. Signal entries whose point is past head are normal traffic: commit 31643dc8981 (2026-10-27) fixed an error leak on exactly this find_seqno failure. Whether anv / iris send signal-only entries on a syncobj whose head is unfinished work of another engine: not checked (Mesa unreadable) |
| 5 | harm | performance only: copy request starts after render request ends (3900 us lost in example). No wrong data, no hang. Same-engine case costs nothing: i915 skips fences of own context (i915_request.c:1531-1532) |
| 6 | hostile read | no later step drops await: `await_fence_array` has no flag test (:3023-3029); chain await walks all earlier points (i915_request.c:1357-1376). Extra wait protects nothing: chain node 2 already waits for node 1 (dma-fence-chain.c:164-176). Original 2020 commit 13149e8bafc4 is outside history here, so intent cannot be shown (recollection that pre-2020 await loop tested WAIT: unverified). No fix since 2025-06 |

Trace (IS_Timeline, 4 states):

| TLC step | function | file:line |
|---|---|---|
| SubmitA | execbuf A, signal_fence_array adds point 1 = A | i915_gem_execbuffer.c:3037-3062 |
| SubmitB | parse {T, 2, SIGNAL}: fetch head (node 1), find_seqno -EINVAL, store | :2869, :2880, :2929 |
| (violation) | eb_fences_add -> await_fence_array -> await node 1 -> A | :3275, :3029, i915_request.c:1357-1376 |

Verdict: UNPROVEN. Items 1, 2, 6 hold and uAPI sentence ("SIGNAL = return completion fence as output") is false for this path; item 4 needs Mesa evidence, item 5 is lost overlap only, item 3 model is thin.
