# Linux GPU driver bugs through 2019

The date limit applies to reports/fixes known before 2020. A merge request provides a credible fix description but does not by itself establish the complete root cause; an inspected patch provides code-level evidence. No exploit code or kernel crash was executed.

## Code-level confirmed cases

| ID / date | Source | Broken invariant | Code and outcome |
|---|---|---|---|
| L01, 2018-12-18 | [i915 Braswell stable patch](https://lists.openwall.net/linux-kernel/2018/12/18/845); [upstream commit](https://github.com/torvalds/linux/commit/cf66b8a0ba142fbd1bf10ac8f3ae92d1b0cb7b8f); [original discussion mirror](https://lore-kernel.gnuweeb.org/stable/20181206084431.9805-3-chris%40chris-wilson.co.uk/) | GPU observes context/page table writes before execution begins | Patch author reports stale PTEs and execution of wrong pages. In intel_lrc.c, execlists_update_context(), stable patch replaces wmb() with mb(); the cited prior commit is 987abd5c62f9. This is device-specific evidence, not a general prescription for DMA barriers. |
| L02, 2018-12-11 | [Nouveau MST patch](https://lists.openwall.net/linux-kernel/2018/12/11/1700) | Destroying an owner must also release its topology resources | nv50_mstm_del() adds drm_dp_mst_topology_mgr_destroy() before freeing the parent; patch identifies leaked topology manager children. Fixes f479c0ba4a17. |
| L03, 2019-02-26 | [VGEM use-after-free stable patch](https://lists.openwall.net/linux-kernel/2019/02/26/840) | Each reference is released once, including failed handle creation | syzkaller fault injection revealed a double destruction in vgem_gem_create(). Patch removes the extra destructor after dropping the reference. Fixes 5ba6c9ff961a. VGEM is a virtual GEM driver, not a physical GPU compute driver. |

## 2019-11-22 maintainer pull: additional individually named fixes

Primary evidence: [DRM fixes for Linux 5.4](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html), lines 18–33, 59–81 and 82–98. The maintainer describes causes at summary level and lists exact patch subjects and files. Individual commits and regression tests have not all been opened. Treat rows as maintainer-confirmed fixes, not fully reconstructed code traces.

| ID | Driver | Failure or correction | Source file / exact search subject |
|---|---|---|---|
| L04 | amdgpu | register read interface can hang with gfxoff | amdgpu_kms.c / disable gfxoff when using register read interface |
| L05 | amdgpu | Raven stability regression | gfx_v9_0.c / disable gfxoff on original raven |
| L06 | amdgpu display | Raven stability regression | Revert "drm/amd/display: enable S/G for RAVEN chip" |
| L07 | i915 | no CRTC leads to kernel oops in dumb_create | intel_display.c / Don't oops in dumb_create ioctl if we have no crtcs |
| L08 | i915 | colored flash on VLV/CHV during gamma LUT update | intel_color.c / Preload LUTs if the hw isn't currently using them |
| L09 | i915 | frequency metric uses accumulated cycles | i915_pmu.c / "Frequency" is reported as accumulated cycles |
| L10 | i915 | page dirtying triggers kernel oops | i915_gem_userptr.c / Try to acquire the page lock around set_page_dirty() |
| L11 | i915 | request pointer can be freed during peeking | i915_scheduler.c / Protect request peeking with RCU |
| L12 | i915 | engine-pool object access protection | intel_engine_pool.c / make pool objects read-only |
| L13 | i915 | framebuffer mapping can corrupt page tables | intel_fbdev.c / Restore physical addresses for fb_mmap() |
| L14 | AMD powerplay | unsupported power message | smu7_hwmgr.c / issue no PPSMC_MSG_GetCurrPkgPwr on unsupported ASICs |
| L15 | AMD powerplay | incorrect dynamic power management force level | navi10_ppt.c / correct fine grained dpm force level setting |

## Earlier fixes and additional research trails

- [2018-12-14 DRM merge with 23 commits](https://git.zx2c4.com/linux-rng/commit/drivers?id=92de1de51e99910ff0b45b340c95994573a1ad23): discovery lead: workaround reapplication after hangs, GPU relocation flushing, framebuffer flush, vmwgfx excessive kernel memory allocation, AMD locking warning. Open each individual patch before deriving causal claims.
- [Linux 4.19.11 stable review](https://lkml.rescloud.iu.edu/1812.2/02117.html): adjacent stable patches and test/review context.
- [Linux 4.19.90 official ChangeLog, 17 December 2019](https://www.kernel.org/pub/linux/kernel/v4.x/ChangeLog-4.19.90): archive entry point, not counted as an individual GPU bug.
- [Linux 4.19 i915 documentation](https://www.kernel.org/doc/html/v4.19/gpu/i915.html): context for batch submission, PPGTT and execution ordering.
- [Linux v4.19 source](https://github.com/torvalds/linux/tree/v4.19/drivers/gpu/drm): version-pinned historical tree, inspect the relevant source and compare the commit parent.
- [Linux 5.4 release announcement](https://lists.openwall.net/linux-kernel/2019/11/25/29): final release context for 2019 fixes.

## Numerical audit and diagrams

The following are original teaching diagrams, not measured kernel addresses, crash dumps or extracted hardware traces. Arrays/queues are vertical; event arrows are ordered. Do not infer hardware timing from their spacing. The source evidence above is the reference.

```text
01 / L01: CPU writes context -> GPU reads context -> executes
                 |                   ^
                 +-> visibility -----+
02 / L01: PTE old 0x1000 -> pending PTE 0x2000
           GPU reads [old]          -> wrong backing page
03 / L02: [parent | topology manager] -> [child A]
                                     -> [child B]
           destroy parent alone      -> outstanding child resources
04 / L03: ref=1 -> handle failure -> put -> ref=0
                                            |
                                            v
                                      second destroy -> violation
05 / L11: reader -> request pointer
           writer -> retire request
           fill: which event protects the reader? ______
06 / L13: framebuffer mapping
           [physical address]
                   |
                   v
           [userspace mapping]
           fill: identify which address class the callback expects
```

Exercises: see [ownership worksheet source](ownership_exercise.cpp). This is a user-space state model with TODOs, not a real driver, not a reproducer, and not verified by executing a kernel.

Fact-check: read patch body and diff for L01–L03; inspect maintainer pull message for L04–L15; avoid converting a merge title into a source-level proof; require matching hardware, kernel revision, logs, test results and the original fix before claiming reproduced behavior. Pending: inspect the individual fixes, regression tests, original review replies, affected branch range, and driver-specific hardware reproduction.
