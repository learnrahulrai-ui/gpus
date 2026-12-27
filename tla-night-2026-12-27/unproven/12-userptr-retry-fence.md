# 12 i915 execbuf: userptr "retry" attempt still signals out-syncobjs with an empty request

Model and source only, Linux master a79543c10b20. Not run on hardware. Paths relative to drivers/gpu/drm/i915 unless named.

## Answer
- When execbuf finds that an mmu notifier fired on a userptr buffer during submission, it returns -EAGAIN ("need to retry"), emits no batch, but still queues request and puts its fence into every signal syncobj and timeline point (gem/i915_gem_execbuffer.c:3501-3506). Request completes with no work done; anyone waiting on that point (CPU wait or another GPU job) is released before retry's real batch even exists. sync_file out-fence of same ioctl is withheld on error (:3515-3524).
- Dependent GPU job is not stopped: error -EAGAIN is passed to it (:781-782) but -EAGAIN is listed non-fatal (i915_request.c:546), so its batch runs (:639-640).
- Proven by source and TLC: `ReadAfterWrite` breaks in 59 states with 1 attempt; producer alone holds; gated publish holds.

## Terms
- userptr: GEM buffer backed by process memory (`DRM_IOCTL_I915_GEM_USERPTR`).
- mmu notifier: kernel callback run when page tables of that range change (fork COW write-protect, mprotect, NUMA balancing, THP collapse, migration).
- syncobj: kernel object holding a fence; timeline syncobj holds a chain of points. Execbuf signals one with flag `I915_EXEC_FENCE_SIGNAL`, uAPI text: "Return request completion fence as output" (include/uapi/drm/i915_drm.h:1337-1338).
- WAIT_FOR_SUBMIT: syncobj wait that first waits for a fence to appear, then for it to signal; drm_syncobj.c:118-126 says it lets "a client ... do a host wait in one thread ... which waits on GPU work submitted in another thread".
- empty request: request with no batch start, only its completion write.

## What author wanted to guarantee
- Commit ed29c2691188 (Mar 2021, userptr rework): "As a final check before installing the fences, we ensure that the mmu notifier was not called; if it is, we return -EAGAIN to userspace to signal it has to start over." Promise: an -EAGAIN attempt installs nothing; retry starts clean.
- Code does otherwise: dma-resv fences are added in `eb_move_to_gpu` loop (:2154) before check (:2165-2176), and syncobjs are signalled after it (:3503-3506) for every `err`.
- Syncobj signalling on error predates userptr retry (2017 syncobj support; this layout kept since). Errors after request creation were all fatal then: request skipped, fence carried error. Userptr rework added first late error that is non-fatal, expected on a healthy machine, and answered by repeating same ioctl. sync_file gate exists because fd goes back through `args->rsvd2`, which a failing ioctl cannot return (reading of :3515-3524; author intent not documented).
- `fatal_error` comment (i915_request.c:546): "-EAGAIN: innocent victim of a GT reset": request layer reads -EAGAIN as "run me anyway". Userptr path uses same number for "nothing was run".

## Problem statement
1. Producer thread calls `DRM_IOCTL_I915_GEM_EXECBUFFER2` with a userptr buffer and a timeline signal point. `eb_lookup_vmas` -> `i915_gem_object_userptr_submit_init` (:972 -> gem/i915_gem_userptr.c:234-306) records notifier sequence, pins pages.
2. Another thread of same process forks. Notifier callback only stores new sequence (gem/i915_gem_userptr.c:60-66).
3. `eb_submit` -> `eb_move_to_gpu`: request added to each buffer's reservation (:2154); `i915_gem_object_userptr_submit_done` sees changed sequence -> -EAGAIN (gem/i915_gem_userptr.c:311-318); `err_skip` marks request error -EAGAIN (:2189-2194). `eb_submit` emits no batch start (:2449-2452).
4. `eb_requests_add(&eb, err)` queues request (:3501); `signal_fence_array` (:3503-3506) -> `drm_syncobj_add_point` (:3050-3054): wakes WAIT_FOR_SUBMIT waiters, which bind to this point (drm_syncobj.c:364-365, :1024-1044).
5. Ioctl returns -EAGAIN. libdrm `drmIoctl` repeats ioctl on errno 4 (EINTR) and 11 (EAGAIN): checked by disassembly of installed libdrm 2.4.125 (Ubuntu 24.04, /usr/lib/x86_64-linux-gnu/libdrm.so.2, `drmIoctl` at 0x7b30: `cmp $0x4` / `cmp $0xb` jump back to `ioctl`). libdrm source not read (gitlab blocked).
6. Retry: sequence differs from stored one, slow path `i915_gem_object_userptr_unbind` -> `i915_gem_object_unbind(UNBIND_ACTIVE)` (gem/i915_gem_userptr.c:256, :218) waits until vma idle, which includes empty request. So empty request has completed before real request is built.
7. Waiter: fence signalled; wait ioctl tests only "signalled" (drm_syncobj.c:1112, :1156), returns 0.

## Worked example
Example timings chosen for arithmetic; order of steps is from source. 1 userptr buffer of 2 MiB = 2097152 bytes = 512 pages of 4096 bytes. Producer context: request 40 on GPU until 1000 us. Timeline syncobj point 5. Waiter thread already in TIMELINE_WAIT(point 5, WAIT_FOR_SUBMIT). GPU consumer on another engine submitted at 500 us waiting on point 5.

| time (us) | actor | before | after |
|---|---|---|---|
| 0 | producer attempt 1 | pages pinned, sequence 6 | request 41 created |
| 50 | fork in other thread | sequence 6 | sequence 7 |
| 80 | submit_done | 6 != 7 | -EAGAIN, request 41: no batch |
| 80 | signal_fence_array | point 5 absent | point 5 -> request 41; waiter bound to 41 |
| 81 | ioctl returns | - | libdrm repeats ioctl |
| 82 | retry submit_init | 7 != 6 | waits for request 41 idle |
| 500 | consumer execbuf | - | awaits point 5 = request 41 |
| 1000 | GPU | request 40 running | request 40 done |
| 1002 | GPU | request 41 queued | request 41 done (error -EAGAIN) |
| 1002 | waiter | waiting | returns 0, reads 2097152 bytes |
| 1002 | consumer | waiting | gets error -EAGAIN, not fatal, batch starts |
| 1100 | retry | - | request 42 built, point 5 added again |
| 1100-3100 | GPU | - | request 42 batch writes buffer (2000 us) |

- Waiter and consumer read at 1002 us; real batch starts at 1100 us: 1100 - 1002 = 98 us before first write, 3100 - 1002 = 2098 us before last.
- Point 5 is signalled twice; 2nd `add_point` only prints a debug line "unorder point" (drm_syncobj.c:358-360).
- Waiter that starts after retry returned 0 is safe: chain walk from point 5 covers request 42 (i915_request.c:1365-1376).

## What TLC says
Model `models/12-userptr-retry-fence/UserptrSignal.tla`, `run.sh`, `results.txt`, traces `log-US_Real.txt`, `log-US_RealOneTry.txt` (11 states: init, build, notifier, check, submit, add, signal, GPU, bind, read). Actors: producer with retry loop, mmu notifier, GPU, syncobj waiter. `ReadAfterWrite`: waiter released by producer's point sees producer's write.

| config | meaning | result | distinct states |
|---|---|---|---|
| US_RealOneTry | 1 attempt, 1 notifier event | violated | 59 |
| US_Real | 3 attempts, 2 notifier events | violated | 113 |
| US_NoInval | producer alone, no notifier event | holds | 17 |
| US_RealWaitLate | waiter starts after producer's last ioctl | holds | 165 |
| US_FixGate | signal syncobjs only when err == 0 | holds | 195 |

Ablation: retry's wait for empty request (step 6) is not a protection of this promise; gating publication is only protection, and real code (gate absent) breaks. GPU consumer and dma-resv readers are source reading only, not modelled.

## Already fixed or reported?
- Linux master a79543c10b20: since 2025-06, execbuf commits are fence-entry `err` reset (31643dc8981), presumed_offset write-back, exec array bound, RO userptr relocation, VM check; none touches :3497-3524 or userptr submit_done.
- WebSearch titles: nothing on errored execbuf publishing to syncobj. Round 1 of this hunt listed it as a find (hunt-D 3).
- Not checked (blocked): lore, freedesktop lists/patchwork/gitlab, drm-tip, Mesa source.

## Fix idea and limits
- Call `signal_fence_array` (and context syncobj replace :3508-3512) only when `err == 0`, as sync_file already does, or at least not for -EAGAIN; or check notifier before `_i915_vma_move_to_active` so -EAGAIN leaves no fence anywhere.
- Ban-list risk: lives on an error return path; fix shape is "gate on err". Kept because -EAGAIN here is designed normal flow with retry, and wrong result comes from 2 designs disagreeing about what an -EAGAIN attempt has published.
- Not proven: how often an invalidation lands inside 1 execbuf; which userspace combines userptr and out-syncobjs on one execbuf (Mesa anv host-pointer import with timeline semaphores, from memory, unverified).

## Hostile review (2026-12-27)
Verdict: UNPROVEN. Kernel chain holds; item 4 weak: no readable userspace puts a userptr BO and an out-syncobj in 1 execbuf; ban-list risk (error path).
1. Code: gem/i915_gem_execbuffer.c:2154, 2165-2176, 2189-2194, 2449-2452, 3037-3063, 3501-3524; gem/i915_gem_userptr.c:60-66, 214-220, 250-256, 311-318; i915_request.c:546, 639-640, 781-782; drm_syncobj.c:355-366, 1110-1113 re-read at a79543c10b20.
2. Trace `US_RealOneTry` (11 states):

| TLC step | function | file:line |
|---|---|---|
| 2 P_init | `eb_lookup_vmas` -> `i915_gem_object_userptr_submit_init`: sequence stored, pages pinned | gem/i915_gem_userptr.c:250-256 |
| 3 P_build | `eb_requests_create`, request 41 | :3487 |
| 4 M_inval | `i915_gem_userptr_invalidate`: only new sequence stored | gem/i915_gem_userptr.c:60-66 |
| 5 P_check | `eb_move_to_gpu`: request 41 on BO reservation, then `userptr_submit_done` -> -EAGAIN; `err_skip` sets error | :2154, 2165-2176, 2189-2194 |
| 6 P_submit | `eb_submit`: no batch start for err | :2449-2452 |
| 7 P_add | `eb_requests_add` queues request 41 | :3501 |
| 8 P_signal | `signal_fence_array` -> `drm_syncobj_add_point` for every err | :3503-3506, 3050-3054 |
| 9 G_run | request 41 completes, no work; error -EAGAIN not fatal | i915_request.c:546, 639-640 |
| 10-11 W_bind, W_read | waiter binds to point, sees signalled, reads before retry writes: ReadAfterWrite broken | drm_syncobj.c:364-365, 1110-1113 |

3. Ablation: 5 configs re-run 2026-12-27, identical verdicts and counts. Only 1 protection exists in a fixed design (gate on err), so ablation is `US_FixGate` holds vs `US_Real` breaks; `US_NoInval` and `US_RealWaitLate` show each actor alone holds.
4. Trigger, unprivileged: `DRM_IOCTL_I915_GEM_USERPTR`; `DRM_IOCTL_SYNCOBJ_CREATE`; thread 1 `EXECBUFFER2_WR` with `DRM_I915_GEM_EXECBUFFER_EXT_TIMELINE_FENCES` (`I915_EXEC_FENCE_SIGNAL`, point 5) listing userptr BO; thread 2 `fork()` or `mprotect()` on that range inside execbuf (microsecond window); thread 3 `DRM_IOCTL_SYNCOBJ_TIMELINE_WAIT` with `DRM_SYNCOBJ_WAIT_FLAGS_WAIT_FOR_SUBMIT`. libdrm retry verified (step 5). compute-runtime f1fc720 uses i915 userptr (ioctl_helper_i915.cpp:292) but passes no exec fences (no `I915_EXEC_FENCE` in os_interface/linux): not a trigger. Mesa anv (host-pointer import + timeline semaphores) is only candidate; Mesa not readable here (github.com/mesa3d/mesa refused, gitlab blocked): unverified.
5. Harm: waiter (CPU or GPU consumer) reads userptr memory up to 2098 us before producer's batch finishes writing it: wrong data for 1 frame or 1 result, no error reported (syncobj wait checks only signalled; consumer's -EAGAIN not fatal).
6. Second read: `signal_fence_array` has no error check (3037-3063); context syncobj replace same (3508-3512); only sync_file is gated (3515-3524). No fix since 2025-06 (log above). Ban-list: fix shape is a gate on err; substance kept is 2 meanings of -EAGAIN (request layer: "victim of reset, run anyway"; userptr: "nothing ran, repeat").
