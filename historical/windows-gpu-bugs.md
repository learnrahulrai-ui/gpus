# Windows GPU driver bugs through 2019

Historical Windows graphics failures: original affected versions and documented fixes or vendor issue status. WDDM and vendor driver internals are often proprietary. A public hotfix, file version or release note is evidence of a failure and its reported status; it does not reveal the missing source diff.

## Microsoft-confirmed issues

| ID | Date evidence | Official primary source | Documented trigger and status |
|---|---|---|---|
| W01 | 2009-07-16 fixed binary date | [KB971572 — 0x116 on secondary display hot-plug](https://support.microsoft.com/en-us/topic/error-message-when-you-hot-plug-a-display-to-the-secondary-display-port-on-a-computer-that-is-running-windows-vista-or-windows-server-2008-stop-0x00000116-2563486a-31a2-b25d-8b10-d587c4042726) | Vista/Server 2008: clone mode, unplug secondary display, display output powers off, reconnect display -> 0x116. Microsoft confirms the defect; x64 dxgkrnl.sys hotfix 6.0.6002.22175. Internal cause not disclosed. |
| W02 | 2010-05-18 fixed binary date | [GPU heavy-load 0x7E](https://support.microsoft.com/en-us/topic/-stop-0x0000007e-system-thread-exception-not-handled-error-when-the-gpu-is-under-heavy-load-conditions-in-windows-7-or-windows-server-2008-r2-504fd560-a6db-89b9-b4f3-f18567d76aee) | Microsoft describes timeout followed by reset leaving inconsistent GPU state. Windows 7/Server 2008 R2; x64 dxgkrnl.sys 6.1.7600.20714. Confirmed and hotfixed; no public implementation diff. |
| W03 | 2011-05-19 fixed binary date | [Hybrid graphics 0x10E](https://support.microsoft.com/en-us/topic/-0x0000010e-stop-error-occurs-on-a-computer-that-uses-hybrid-graphics-in-a-heterogeneous-gpu-configuration-and-that-is-running-windows-7-or-windows-server-2008-r2-f98e5e58-23ab-546b-e0f9-95fc130d67a7) | Windows 7 SP1/Server 2008 R2 SP1 heterogeneous GPUs; actual memory shortage or Driver Verifier random allocation failure can trigger crash. x64 dxgkrnl.sys and dxgmms1.sys hotfix version 6.1.7601.21730. No public source-level root cause. |

All three support records' Symptoms, Resolution and file tables were inspected; W02 Cause section explicitly supports the timeout/reset relationship. Microsoft warns that the same stop code does not necessarily identify the same bug.

## AMD Catalyst Omega (14.12-era) vendor-documented issues

Primary source: [AMD Catalyst Omega Windows release notes](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html), Resolved Issues and Known Issues. Vendor-provided IDs are retained for searching. These are observed product issues, not all demonstrated kernel bugs; no root cause or source patch is claimed.

| ID | Vendor issue | Symptom | Status at release |
|---|---|---|---|
| W04 | 406244 | Hardware-accelerated online video crash | Resolved |
| W05 | 406590 | Hardware-accelerated Flash video hangs Chrome | Resolved |
| W06 | 406493 | Display sometimes fails to wake | Resolved |
| W07 | 405807 | 144 Hz CrossFire setup crashes when starting D3D application | Resolved |
| W08 | 403996 | Stutter/tearing with Quad CrossFire | Resolved |
| W09 | 402133 | Texture corruption in State of Decay | Resolved |
| W10 | 405738 | HDMI audio stays off after disabling/re-enabling TV | Resolved |
| W11 | 410367 | R9 285 CrossFire sleep-resume black hang or BSOD | Known, not fixed in these notes |
| W12 | 410293 | CrossFire TDR during gameplay and Firefox YouTube Mix transition | Known |
| W13 | 410255 | Restart or hang on sleep/resume while transcoding | Known |
| W14 | 410398 | Black screen enabling Eyefinity after orientation change | Known |
| W15 | 410391 | Primary display not retained after CrossFire disable in Eyefinity | Known |
| W16 | 409705 | Half of 4K MST display black when toggling CrossFire | Known |
| W17 | 408368 | Artifacts with Fluid Motion in some scenarios | Known |

## Other historical archives / leads

- [NVIDIA Windows 441.66 driver page](https://www.nvidia.com/en-us/drivers/details/155644/), December 2019 release; page opened but metadata rendered incompletely.
- [NVIDIA 441.66 release notes PDF](https://us.download.nvidia.com/Windows/441.66/441.66-win10-win8-win7-release-notes.pdf): retrieval blocked; not counted as verified fixed issues.
- [AMD Radeon Pro Enterprise 19.Q1.1 release notes PDF](https://drivers.amd.com/relnotes/amd-radeon-pro-software-for-enterprise-19.q1.1.pdf): indexed discovery lead, PDF not opened or visually verified.
- [WDDM historical feature documentation](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/what-s-new-for-prior-wddm-2-x-versions): includes 2018 DirectX graphics kernel and 2019 WDDM 2.1 entries; present-day document about older interfaces.
- [WDDM 1.2 reset semantics](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-changes-in-windows-8): useful background, not another historical bug.
- [WinDbg 0x116 analysis](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x116---video-tdr-failure); [0x10E](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x10e---video-memory-management-internal); [0x119](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x119---video-scheduler-internal-error). These reference pages classify failures; they are not individual bug reports.

## Numerical audit and diagrams

Original diagrams, not genuine traces. The symbolic order comes from the Microsoft reports; sample numeric values in the worksheet are synthetic. No proprietary calls or actual driver code are invented.

```text
07 / W01: clone mode -> unplug display 2 -> outputs off
               -> reconnect display 2 -> 0x116
08 / W02: heavy GPU load -> timeout -> reset
                                       |
                                       v
                             inconsistent state -> 0x7E
09 / W03: GPU A + GPU B
                |
                v
           allocation failure -> 0x10E
10 / W03: actual low memory -------+
                                     +-> same reported crash class
          verifier allocation fail -+
```

See [reset/diagnostic worksheet source](reset_exercise.cpp). A model cannot reproduce the historical Windows defect. Do not deliberately induce timeouts or use Driver Verifier on a daily-use computer. For an actual validation lab, use a recoverable test target and record OS build, GPU, driver, exact dump parameters, device state and matching KB.

Fact check order: (1) record trigger and affected release, (2) distinguish known/resolved status, (3) compare file versions and dates, (4) consult dump and symbols if available, (5) distinguish documented cause from speculation. CrossFire issues do not imply a single common mechanism. No actual WinDbg dumps or private Windows GPU source were available. No exploit or crash tests executed.
