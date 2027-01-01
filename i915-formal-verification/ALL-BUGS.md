# 63 bugs, found from 19 December 2026 to 2 January 2027

State of 2 January 2027. **No GPU bug here was run on a real Intel GPU by us.** Proof is a formal model, driver code on a test kernel, or machine code in a chip model. Bugs 53 and 54 ran on released kernels, bug 6 on a real AMD chip. Found and written with help of an AI coding assistant.

- Sent: 1 to 4, 6, 15, 52 to 54, 57, 58, 60. Also a bug outside this list: deadline checker `nomiss` [misses a late task](https://lore.kernel.org/all/27eaa4d2-9526-4390-abe8-de50cd683a7f@gmail.com/).
- Do not send: 19, 25, 33, 34, 37, 38, 42, 44, 49.
- Test programs for kernel bugs are private. Maintainers get them on request.
- "Steps" is a file for a coding agent. It stops where a human signs and sends.

## Linux kernel

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 62 | **After a fork, a GPU writes into memory of original and copy**: 1024 of 1024 pages of the copy see new data. Intel and AMD. NVIDIA knows it and avoids it in its own driver | **new on 2 January, ready to send.** Proven with Linux's real GPU memory code on a fake device | [explanation](linux-fork-and-gpu/README.md), [model](linux-fork-and-gpu/model/ForkAndGpu.tla) | [patch 1](linux-fork-and-gpu/0001-drm-gpusvm-Copy-device-pages-that-are-shared-after-a.patch), [patch 2](linux-fork-and-gpu/0002-mm-hmm-document-that-device-private-pages-may-not-be.patch) | [`send.sh fork`](ready-to-send/README.md) |
| 61 | **Linux throws away what a GPU wrote** into normal RAM when RAM gets tight: 6483 of 8192 pages become zeros, without an error. AMD, Intel, nouveau, NVIDIA, **and RAM of virtual machines with Microsoft's hypervisor** | **new on 2 January, ready to send.** Proven on released Linux 7.4 with Linux's own test device. Design flaw since 2017 | [explanation](linux-loses-gpu-writes/README.md), [model](linux-loses-gpu-writes/model/WhoSaysWritten.tla) | [patch 1](linux-loses-gpu-writes/0001-mm-hmm-don-t-report-clean-pages-as-writable.patch), [patch 2](linux-loses-gpu-writes/0002-selftests-mm-test-that-reclaim-keeps-what-a-device-w.patch) | [`send.sh hmm`](ready-to-send/README.md) |
| 1 | Page fault waits for a busy worker while another sleeps | **version 2 [sent](https://lore.kernel.org/all/20261231-gift-1-1231-174212-v2-1-6f6e53567c0b@gmail.com/)**, [2 questions](https://lists.freedesktop.org/archives/intel-xe/2026-December/157122.html) by an automatic reviewer | [explanation](xe-multi-queue/1-BUG-AND-FIX.md) | [patch](xe-multi-queue/version-2/v2-0001-drm-xe-pagefault-Wake-a-worker-which-is-asleep-fo.patch) | [steps](xe-multi-queue/version-2/AGENT-INSTRUCTIONS.txt) |
| 2 | Program memory is freed while GPU can still reach it | **version 2 [sent](https://lore.kernel.org/all/20261231-gift-2-1231-173201-v2-1-e0a8d6f434e0@gmail.com/)**, [review of version 1](https://lists.freedesktop.org/archives/intel-xe/2026-December/156889.html) | [explanation](xe-userptr-tlb/README.md) | [patch](xe-userptr-tlb/v2-0001-drm-xe-userptr-Wait-for-the-deferred-TLB-invalida.patch) | [steps](xe-userptr-tlb/AGENT-INSTRUCTIONS-v2.txt) |
| 3 | Timeout runs in a wrong queue and can overlap a reset | version 1 mailed, version 2 ready | [explanation](xe-tlb-timeout/README.md) | [patch](xe-tlb-timeout/v2-0001-drm-xe-Re-arm-TLB-invalidation-timeout-on-timeout.patch) | [steps](xe-tlb-timeout/AGENT-INSTRUCTIONS.txt) |
| 4 | Reply credits get lost until a sender hangs | mailed, not in archive, ready to send again | [explanation](xe-g2h-credits/README.md) | [patch](xe-g2h-credits/0001-drm-xe-guc-Return-G2H-credits-when-the-CT-is-stopped.patch) | [steps](xe-g2h-credits/AGENT-INSTRUCTIONS-SEND-AGAIN.txt) |
| 5 | GPU cache flushes wrong pages (Nova Lake P) | ready | [explanation](xe-page-reclaim/1-BUG-AND-FIX.md) | [patch](xe-page-reclaim/0001-drm-xe-Don-t-build-a-page-reclaim-list-from-entries-.patch) | [steps](xe-page-reclaim/AGENT-INSTRUCTIONS.txt) |
| 6 | Video memory protection is skipped between top groups | **[sent](https://lore.kernel.org/all/20270101-gift-61-0101-113931-v1-1-c70e2a329dc1@gmail.com/)** on 1 January. Bug and repair shown on a real AMD chip: of 307 MB, Linux 7.4 leaves 0 to 59, with the patch all 307 | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/patch-1-alone/0001-cgroup-dmem-Respect-protection-if-only-the-root-cgro.patch) | - |
| 7 | Parallel evictions overwrite each other's result | ready, waits until patch for bug 6 is applied. Shown on a real AMD chip: with 12 programs at same time, a hard promise was ignored 17 and 38 times in 25 seconds, with patch never | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/after-patch-1/0001-cgroup-dmem-Don-t-store-the-calculated-protection-in.patch) | [`send.sh 7`](ready-to-send/README.md) |
| 8 | Unprotected programs throw each other out forever | ready, waits until patch for bug 6 is applied. Shown on a real AMD chip: a program took 198 and 154 MB from its neighbour in same group, with patch 0 | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/after-patch-1/0002-drm-ttm-Check-the-protection-of-the-evictor-against-.patch) | [`send.sh 7`](ready-to-send/README.md) |
| 9 | GPU can write to freed pages after a hint | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0001-drm-xe-madvise-Flush-the-TLB-for-everything-that-get.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 10 | Nobody writes page table entries back after a hint | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0002-drm-xe-madvise-Rebind-zapped-VMAs-in-VMs-without-pag.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 11 | Rest of a cut mapping: endless page faults | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0003-drm-xe-Keep-tile_invalidated-when-a-remap-leaves-PTE.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 12 | Old empty entries hide a new buffer | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0004-drm-gpuvm-Don-t-split-DRM_GPUVA_SPARSE-mappings-for-.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 13 | Shared memory with filler pages reads zeros, loses writes | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0005-drm-xe-Reject-a-CPU-address-mirror-in-VMs-with-scrat.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 14 | A cut mapping never gets its entries | ready | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0006-drm-xe-Don-t-skip-the-rebind-of-a-VMA-which-has-no-P.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 49 | Prefetch writes old pages into GPU page tables | **known**: Intel [repaired it](https://lists.freedesktop.org/archives/intel-xe/2026-December/156309.html) before this find, [tested](xe-svm-stale-map/4-TEST-OF-INTELS-REPAIR.md): right | [explanation](xe-svm-stale-map/1-BUG-AND-FIX.md) | own [patch](xe-svm-stale-map/0001-drm-xe-Hold-range-lock-of-prefetched-ranges-until-th.patch), do not send | [steps](xe-svm-stale-map/AGENT-INSTRUCTIONS.txt) for a test report |
| 55 | **MERT keeps addresses of memory taken from a virtual machine** (Crescent Island) | ready | [explanation](xe-mert-flush/1-BUG-AND-FIX.md) | [patch, 1 word, compiles](xe-mert-flush/0001-drm-xe-pf-Invalidate-the-MERT-TLB-before-freeing-LMT.patch) | human signs and mails it to intel-xe |
| 56 | **GPU may not read memory which is read-only**: constants, files | new on 1 January, ready as a proposal (RFC) | [explanation](xe-svm-read-only/README.md) | [patches](xe-svm-read-only/) | [`send.sh 56`](ready-to-send/README.md) |

## Linux kernel, virtual machines and storage

| nr | bug | state | explanation | patch or report | steps |
|---|---|---|---|---|---|
| 53 | **vsock: sender and receiver wait for each other forever** | **[sent](https://lore.kernel.org/all/20270101-gift-53-0101-121718-v1-1-3484b5297c75@gmail.com/)** on 1 January. Bug and repair shown on released Linux 7.4 on a real computer | [explanation](vsock-virtual-machines/1-BUG-AND-FIX.md) | [patch, tested on 7.4](vsock-virtual-machines/0001-vsock-virtio-don-t-wait-for-more-data-than-the-peer-.patch) | [steps](vsock-virtual-machines/AGENT-INSTRUCTIONS.txt) |
| 54 | **vsock: 456 messages accepted, 0 delivered** | **[sent](https://lore.kernel.org/all/1090bb48-924d-4582-b090-1d705f69e931@gmail.com/)** | [explanation](vsock-virtual-machines/1-BUG-AND-FIX.md) | [report](vsock-virtual-machines/SEQPACKET-REPORT.txt) | [steps](vsock-virtual-machines/AGENT-INSTRUCTIONS.txt) |

## NVIDIA

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 58 | **Upper part of a small number is its lower part**: 5 instead of 0. Newest version, all chips from Turing to B300, normal settings | **sent** on 1 January: [NVIDIA bug 7372347](https://developer.nvidia.com/bugs/7372347). Shown on a real Turing chip: 256 of 256 numbers wrong | [explanation](nvidia-cuda-upper-half/README.md) | [program](nvidia-cuda-upper-half/repro.cu) | [report](nvidia-cuda-upper-half/REPORT.md) |
| 60 | **Containers which start together lose their promise of GPU memory, and a few do not start**, as in Kubernetes | **sent** on 2 January: [issue 2317](https://github.com/NVIDIA/nvidia-container-toolkit/issues/2317). Shown on a real Turing chip with real containers: 83 of 300 rounds wrong, 4 of 2400 containers did not start. With a lock 0 and 0 | [explanation](nvidia-lost-promises/README.md) | [test](nvidia-lost-promises/real-containers.sh), [patch](nvidia-lost-promises/repair.patch) | patch comes after NVIDIA has accepted this issue |
| 59 | `mad_sat` with 64-bit numbers does not stop at the biggest number. Small | ready, shown on a real Turing chip: 122 of 4096 | [explanation](nvidia-opencl-mad-sat/README.md) | [program](nvidia-opencl-mad-sat/repro.py) | [report](nvidia-opencl-mad-sat/REPORT.md) |

## Kubernetes (GPUs of AMD, Intel and NVIDIA)

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 63 | **1 odd machine keeps a GPU pod waiting in a whole cluster.** 4 free machines fit, 0 are used. Also: plan B is ignored, order of lines decides. Since August 2024, newest version too | new on 2 January, **ready to send**. Shown on official Kubernetes v1.38.0; repaired scheduler runs all 4 cases; 128 896 random questions without a difference | [explanation](kubernetes-one-odd-machine/README.md) | [patch](kubernetes-one-odd-machine/repair.patch), [script](kubernetes-one-odd-machine/show.py) | [issue text](kubernetes-one-odd-machine/ISSUE.md) |

## LLVM, code inside Clang and many GPU compilers

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 57 | **Clang reads a number before it has written it**: a plain `omp simd` loop moves 1020 of 1024 particles to a wrong place. Clang 18 to 24 | **sent** on 1 January: [issue 258087](https://github.com/llvm/llvm-project/issues/258087) and [pull request 258118](https://github.com/llvm/llvm-project/pull/258118) with the repair. Shown on a real computer with Ubuntu's Clang 21.1.8 | [explanation](llvm-omp-simd/README.md) | [program](llvm-omp-simd/particles.c), [patch with test](llvm-omp-simd/0001-LV-dependences-within-an-iteration.patch) | [text for LLVM](llvm-omp-simd/ISSUE-TEXT.md) |

## Intel's official compiler (IGC)

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 15 | Rotate loses a minus. **TornadoVM is hit, on a real Intel chip** | **sent**: [pull request 528](https://github.com/intel/intel-graphics-compiler/pull/528) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (A) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-rotate.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 16 | Byte swap inside `if` loses half of a number. **hashcat misses passwords** | ready: [text](intel-official-compiler/to-send/16.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (B) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-byte-swap.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 17 | Broadcast: lanes 16 to 31 take a wrong lane | ready: [text](intel-official-compiler/to-send/17.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (C) | [patch, compiled, test could not run here](intel-official-compiler/draft-fix/DRAFT-broadcast.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 18 | `add_sat(7, 7)` gives 9223372036854775807 | ready: [text](intel-official-compiler/to-send/18.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 19 | `mad_sat(negative, 0, z)`, 64 bit | **repaired**, do not send | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | - |
| 20 | Dot product of 16-bit numbers loses its sign | not reported | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | - |
| 43 | Both minus signs get lost in `v = -q; s = 1 - q` | ready: [text](intel-official-compiler/to-send/43.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (D) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-lost-minus.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 44 | Clustered reduction destroys values of sleeping lanes | **known at Intel**, do not send | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (E) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-clustered-reduction.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 45 | Red/blue swap loses a color | ready: [text](intel-official-compiler/to-send/45.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (F) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-pieces-in-place.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 46 | Halves of a 64-bit number get mixed up | ready: [text](intel-official-compiler/to-send/45.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (G) | same patch as 45 | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 47 | `char y = x * 3; y / 4` uses a wrong sign | ready: [text](intel-official-compiler/to-send/47.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (H) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-byte-product-sign.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 48 | Dot product gets a 16-bit input it does not support | ready: [text](intel-official-compiler/to-send/48.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (I) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-dot-product-input.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 50 | Byte of another lane's value comes from lane 0. **OpenVINO is hit** | ready: [text](intel-official-compiler/to-send/50.md) | [explanation](intel-official-compiler/6-LOST-LANE.md) | [cause and proposal](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md), not built | [report](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md) |
| 51 | 64-bit minus ignores a broadcast | ready: [text](intel-official-compiler/to-send/50.md) | [explanation](intel-official-compiler/6-LOST-LANE.md) | [cause and proposal](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md), not built | [report](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md) |
| 52 | 2 numbers put together to 64 bits: wrong registers. New since 2.44 | **sent**: [issue 527](https://github.com/intel/intel-graphics-compiler/issues/527) | [explanation](intel-official-compiler/7-PACKED-PAIR.md) | [draft](intel-official-compiler/draft-fix/DRAFT-packed-pair.patch), not built | [report](intel-official-compiler/PACKED-PAIR-REPORT-FOR-INTEL.md) |

## Mesa, old Intel shader compiler (brw)

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 21 | Clamped subtraction destroys an earlier yes / no answer | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (A) | [draft patch](shader-compiler/old-compiler-draft-fixes/0001-DRAFT-brw-clamped-subtraction-without-flag.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 22 | An ingredient is read again after it changed | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (B) | [draft patch](shader-compiler/old-compiler-draft-fixes/0003-DRAFT-brw-only-look-through-ALU-when-its-registers-a.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 23 | "First lane decides" is ignored | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (C) | [draft patch](shader-compiler/old-compiler-draft-fixes/0004-DRAFT-brw-cmod-propagation-with-a-single-channel-as-.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 24 | Shuffle inside `if` overwrites its source | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (D) | [draft patch](shader-compiler/old-compiler-draft-fixes/0005-DRAFT-brw-shuffle-in-place-needs-its-own-register.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 25 | A parked value gets destroyed (rare) | never gave a wrong result, do not send | [explanation](shader-compiler/1-BUG-AND-FIX.md) (E) | [draft patch](shader-compiler/old-compiler-draft-fixes/0006-DRAFT-brw-SUB_SAT-of-any-size-can-write-accumulator.patch) | - |

## Mesa, new Intel shader compiler (Jay)

Trial repairs which show the causes: [shader-compiler/new-compiler-trial-repairs/](shader-compiler/new-compiler-trial-repairs/README.md). For study only, not for submission; its README says what Mesa allows.

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 26 | Division inside a small `if` gives garbage | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (F) | [shader](shader-compiler/shaders/F-divide-by-ten-in-if.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 27 | Counting lanes inside `if` counts absent lanes | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (G) | [shader](shader-compiler/shaders/G-ballot-in-if.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 28 | Missing waits after `if` and loops | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (H) | [shader](shader-compiler/shaders/H1-value-after-loop.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 29 | Skipped store: wait for an older read is forgotten | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (11) | [shader](shader-compiler/shaders/H2-fill-empty-slot.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 30 | Buffer selector is overwritten without waiting | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (H) | - | - |
| 31 | Adding certain big constants uses a wrong sign | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (2) | [shader](shader-compiler/shaders/J-64bit-constant.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 32 | Counting lanes with a shared condition counts sleeping lanes | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (3) | [shader](shader-compiler/shaders/J-ballot-same-for-all.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 33 | Compiler crashes on a choice between 2 constants | **repaired**, do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (5) | - | - |
| 34 | Lane count as shift amount reads a wrong register | **repaired**, do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (6) | [shader](shader-compiler/shaders/J-ballot-as-shift.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 35 | "Not" of a constant 0 is lost | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (7) | - | - |
| 36 | Yes / no value as input gives illegal machine code | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (8) | - | - |
| 37 | Shuffle of a small value overwrites its neighbour | never gave a wrong result, do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (9) | - | - |
| 38 | Lower part is read instead of upper part | never gave a wrong result, do not send | [explanation](hunt-logs/shader-compiler.md) (22:57 UTC) | - | - |
| 39 | A constant "yes" counts for 1 lane only | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (12) | [patch](shader-compiler/new-compiler-trial-repairs/0011-wip-12-1-bit-true-read-as-lane-mask.patch) for study | - |
| 40 | Comparison for all lanes runs for 1 lane only | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (14) | [patch](shader-compiler/new-compiler-trial-repairs/0013-wip-14-per-lane-cmp-must-not-merge-into-scalar-def.patch) for study | - |
| 41 | Constant as input 3 of a dot product | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (15) | [patch](shader-compiler/new-compiler-trial-repairs/0014-wip-15-no-dp4a-src2-bfe-src2-immediates.patch) for study | - |
| 42 | Absolute value of a constant | never gave a wrong result, do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (16) | [patch](shader-compiler/new-compiler-trial-repairs/0015-wip-16-no-immediates-into-abs-sources.patch) for study | - |

## Not counted

- Patch 2/2 of the TLB series (signal fences only after a GT reset): on hold, an automatic reviewer found holes in it.
- Bugs which Intel had already fixed or somebody else had already reported (some are listed in `hunt-logs/`).
- `xe-rediscovered/`: two known bugs which a model found again.
