# Live Linux GPU-kernel driver bugs

Scope: actual runtime failures in GPU kernel drivers. These are issue reports with kernel logs or observed system failures, not synthetic unit-test failures. No reproduction has been run on the local laptop. A report is not proof that its proposed root cause is correct.

## L01 — AMDGPU display commit timeout on Renoir

Primary report: https://bugs.debian.org/1148534

Status: open Debian kernel report, tagged `moreinfo`; maintainer requested a bisect. No root-cause commit is identified in the report.

Observed failure:
- Bad build: Debian `7.1.8-1~bpo13+1`.
- Control build: Debian `7.1.3-1~bpo13+1`.
- On the same machine and workload, 7.1.3 had 0 freezes in 15 boots and 455 hours. 7.1.8 had 13 freezes in 25 boots and 596 hours.
- The display stops updating. The rest of the system continues to run; SSH and cron still work.
- Kernel log: `[drm] *ERROR* flip_done timed out`, followed by CRTC/plane/connector commit timeouts and a warning in `dm_arm_vblank_event()`.
- The reported laptop has a Ryzen 5 4600H and a Renoir iGPU driving its internal eDP panel. Its separate Navi 14 dGPU is not required for the iGPU-side failure; the report says the two devices failed independently.

Why this is a real kernel bug candidate:
- The failure occurs in a running display driver during normal desktop use.
- It has a good/bad kernel comparison on the same machine.
- The report includes the kernel call trace, not just a failed test assertion.
- It is close to a Renoir-based laptop target. Confirm that the target laptop's internal panel is driven by its Renoir iGPU before testing.

Code path to inspect:
- Source: https://github.com/torvalds/linux/blob/master/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
- `amdgpu_dm_atomic_commit_tail()` commits the new display state.
- `dm_arm_vblank_event()` manages the page-flip/cursor completion event.
- In current source, `dm_arm_vblank_event()` checks that an event exists and that active planes are present; for a page-flip update it checks the existing flip state, marks the flip submitted, and stores the event for later completion.
- The report's stack reaches `amdgpu_dm_atomic_commit_tail()` and warns in `dm_arm_vblank_event()`.

First reproduction plan:
1. Record the exact kernel, firmware, Mesa, display connector and active driver. Do not assume a Debian kernel package behaves exactly like an Ubuntu or vanilla kernel.
2. Keep a known-good kernel installed and selectable from the boot menu. The reported good/bad pair is Debian 7.1.3 and 7.1.8; the report does not prove that every 7.1.8 build reproduces.
3. Test the Renoir-driven internal eDP display on the reported bad kernel. Use the machine normally for several hours; the first reported freeze occurred 5.5 hours after boot. This is not a deterministic trigger.
4. Capture `journalctl -kf` from a second machine over SSH if possible. Search for `flip_done timed out`, `commit wait timed out`, and `dm_arm_vblank_event`.
5. Repeat on the known-good kernel. Do not claim reproduction from one boot or from a log line alone.

State to track while tracing:
- `base.state->event`: event attached to the new CRTC state.
- `acrtc->event`: event retained for later delivery.
- `acrtc->pflip_status`: page-flip state.
- `acrtc_state->active_planes`: whether active display planes remain.
- `pflip_update` and `cursor_update`: which update path arms the event.
- The event lock: `dm_arm_vblank_event()` asserts that this lock is held.

Hints and edge cases:
- “flip_done timed out” points to missing or delayed completion, not automatically to a failed GPU compute command.
- “SSH and cron still work” separates a display-pipeline wedge from a whole-kernel lockup.
- The report measured no suspend/resume during the failures.
- The report tried disabling PSR/stutter and lowering an external display refresh rate; neither was a complete fix.
- Internal eDP and external HDMI must be recorded separately. The target machine may have only the Renoir-driven internal display path.

Difficulty:
- Reproduction: hard; failure is intermittent and may take hours.
- Source tracing: medium; the reported call path is narrow enough to trace.
- Root-cause isolation: hard; the maintainer asked for a kernel bisect and the report has no identified fixing commit.

Do not write a patch yet. First establish whether the same failure occurs on the target Renoir display path and capture the exact state before and after the timeout.

## L02 — NVIDIA GTX 1650 VRAM / VA mapping failure

Primary report: https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1165

Status: open report. A second user reports seeing a similar failure. The proposed fragmentation explanation is not independently established.

Observed failure:
- GPU: GeForce GTX 1650, 4 GiB.
- Reported driver: NVIDIA open kernel modules 595.71.05.
- Reported kernel: 7.0.9-1-CachyOS.
- Under a VRAM-heavy Proton/DXVK workload, NVKMS display allocation fails. The log then shows mapping insertion errors and assertions in `gpu_vaspace.c` and `virt_mem_allocator_gm107.c`.
- The Wayland compositor loses its graphics context. Shutdown can hang while waiting for the driver.

Why it is not the first lab:
- It is an exact GPU-model match, but the reported driver differs from a 580-series driver.
- The failure can leave the machine unable to shut down cleanly. Do not trigger it on a machine without a tested recovery path.
- The reported failure path includes NVIDIA Resource Manager allocator code. Public source availability for the exact failing functions has not been established.
- This is a runtime report, not a confirmed source-level diagnosis.

Do not attempt the VRAM-exhaustion sequence on a daily-use laptop as the first exercise.

## L03 — AMDGPU page-table BUG after GPU reset

Primary report: https://github.com/zen-kernel/zen-kernel/issues/424

Status: closed as not planned. The reporter could not reproduce it on demand.

Observed failure:
- AMD Cezanne / Vega 7, kernel 7.2.6-zen2.
- After a GPU reset, a kernel BUG occurs in `gmc_v9_0_get_vm_pde()`.
- The stack includes `amdgpu_pt_info_read()`, which reads page-table information after the device is wedged.
- The reporter suspected a debugfs read during the wedged state; that explanation is not proven.

This is a useful source-reading exercise, but it is a weaker local reproduction target than L01 because the reported APU is Cezanne rather than Renoir and the trigger is random.

## Separate category: GPU compute-kernel defects

These are real GPU execution or compiler defects, but they are not Linux kernel-driver bugs:
- Triton #12384: https://github.com/triton-lang/triton/issues/12384 — unsigned loop bounds crossing 2^31 produce 0 iterations instead of 4. Draft fix: https://github.com/triton-lang/triton/pull/12411.
- PyTorch #207239: https://github.com/pytorch/pytorch/issues/207239 — cuDNN cache-key collision produces wrong `conv_transpose2d` output. Proposed fix: https://github.com/pytorch/pytorch/pull/207768.

Keep these categories separate when selecting a task. A GPU kernel compiler bug does not establish a Linux kernel-driver defect.

## Evidence rules

- Record the exact issue state and fix-PR state separately.
- Preserve the original report's kernel, driver, firmware, GPU and display details.
- A report author's explanation is a hypothesis until source analysis or independent reproduction supports it.
- Keep expected and observed output separate.
- Do not mark a case reproduced until the command, logs, kernel version and repeat count are saved.
