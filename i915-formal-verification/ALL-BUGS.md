# All 55 bugs found from 19 to 30 December 2026: 53 in Intel GPU software, 2 in Linux code for virtual machines

State of 2026-12-30. Honest limits: **no GPU bug here was run on a real Intel GPU.** Each of them is shown by a
formal model, by the driver's own code on a test kernel, or in machine code. Bugs 53 and 54 were run on unmodified,
released kernels. Found and written with help
of an AI coding assistant. Tests which trigger kernel bugs are not in this repository; kernel rules ask to keep
them private and to hand them to maintainers who ask.

Kernel bugs 1 to 14 were checked against titles on Intel's and dri-devel's lists on 25 and 30 December: nobody else had posted them.
Bug 49 was already known, see its row.

**Corrected on 31 December, after a second look at each bug by another agent:** 19, 33 and 34 are repaired by now. 44 and 49 are known at Intel. 25, 37, 38 and 42 never showed a wrong result in many thousand test programs. So 55 - 3 - 2 - 4 = **46 are left to report**. Do not send those 9. Bug 15 went to Intel later that day, as pull request 528.

"Steps" is a file for a coding agent: it prepares and checks everything and stops where a human signs and sends.

## Linux kernel

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 1 | Page-fault worker: a request waits behind a busy worker while another worker sleeps | version 1 mailed, a maintainer at Intel proposed a simpler way, version 2 follows it | [explanation](xe-multi-queue/1-BUG-AND-FIX.md) | [patch](xe-multi-queue/version-2/v2-0001-drm-xe-pagefault-Wake-a-worker-which-is-asleep-fo.patch) | [steps](xe-multi-queue/version-2/AGENT-INSTRUCTIONS.txt) |
| 2 | Userptr: memory goes back to the system while the GPU can still reach it | version 1 mailed, [reviewed](https://lists.freedesktop.org/archives/intel-xe/2026-December/156889.html) by its maintainer at Intel on 28 December, version 2 ready | [explanation](xe-userptr-tlb/README.md) | [patch](xe-userptr-tlb/v2-0001-drm-xe-userptr-Wait-for-the-deferred-TLB-invalida.patch) | [steps](xe-userptr-tlb/AGENT-INSTRUCTIONS-v2.txt) |
| 3 | Timeout runs on the wrong queue | version 1 mailed, version 2 ready | [explanation](xe-tlb-timeout/README.md) | [patch](xe-tlb-timeout/v2-0001-drm-xe-Re-arm-TLB-invalidation-timeout-on-timeout.patch) | [steps](xe-tlb-timeout/AGENT-INSTRUCTIONS.txt) |
| 4 | Reply credits are never given back, until a sender hangs | mailed, not visible in the archive of intel-xe | [explanation](xe-g2h-credits/README.md) | [patch](xe-g2h-credits/0001-drm-xe-guc-Return-G2H-credits-when-the-CT-is-stopped.patch) | [steps](xe-g2h-credits/AGENT-INSTRUCTIONS-SEND-AGAIN.txt) |
| 5 | GPU cache is told to save the wrong pages (Nova Lake P) | not mailed | [explanation](xe-page-reclaim/1-BUG-AND-FIX.md) | [patch](xe-page-reclaim/0001-drm-xe-Don-t-build-a-page-reclaim-list-from-entries-.patch) | [steps](xe-page-reclaim/AGENT-INSTRUCTIONS.txt) |
| 6 | Video memory: protection is skipped when two groups share no parent group | not mailed | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/0001-cgroup-dmem-Respect-protection-if-only-the-root-cgro.patch) | [steps](dmem-protection/AGENT-INSTRUCTIONS.txt) |
| 7 | Video memory: parallel requests overwrite each other's verdict | not mailed | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/0002-cgroup-dmem-Don-t-store-the-calculated-protection-in.patch) | [steps](dmem-protection/AGENT-INSTRUCTIONS.txt) |
| 8 | Video memory: asker and owner are judged by different rules, programs throw each other out without end | not mailed | [explanation](dmem-protection/1-BUG-AND-FIX.md) | [patch](dmem-protection/0003-drm-ttm-Check-the-protection-of-the-evictor-against-.patch) | [steps](dmem-protection/AGENT-INSTRUCTIONS.txt) |
| 9 | Page tables: after a hint about part of a buffer, the GPU can write into memory of somebody else | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0001-drm-xe-madvise-Flush-the-TLB-for-everything-that-get.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 10 | Page tables: after a hint nobody writes erased entries back | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0002-drm-xe-madvise-Rebind-zapped-VMAs-in-VMs-without-pag.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 11 | Page tables: what is left of a cut mapping forgets that it was erased | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0003-drm-xe-Keep-tile_invalidated-when-a-remap-leaves-PTE.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 12 | Page tables: a hint cuts an empty mapping, a buffer placed there later is invisible to the GPU | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0004-drm-gpuvm-Don-t-split-DRM_GPUVA_SPARSE-mappings-for-.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 13 | Page tables: shared memory plus filler pages reads zeros and loses writes | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0005-drm-xe-Reject-a-CPU-address-mirror-in-VMs-with-scrat.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 14 | Page tables: a cut mapping never gets its entries | not mailed | [explanation](xe-pte-notes/1-BUG-AND-FIX.md) | [patch](xe-pte-notes/0006-drm-xe-Don-t-skip-the-rebind-of-a-VMA-which-has-no-P.patch) | [steps](xe-pte-notes/AGENT-INSTRUCTIONS.txt) |
| 49 | **Shared memory: a prefetch writes old pages into GPU page tables** when a GPU page fault maps same range again in between. GPU reads old data, its writes get lost. In released Linux 7.4 | **known**: Intel posted [its own repair](https://lists.freedesktop.org/archives/intel-xe/2026-December/156309.html) on 22 December, before this find. [Tested](xe-svm-stale-map/4-TEST-OF-INTELS-REPAIR.md): it is right | [explanation](xe-svm-stale-map/1-BUG-AND-FIX.md) | own [patch](xe-svm-stale-map/0001-drm-xe-Hold-range-lock-of-prefetched-ranges-until-th.patch), do not send | [steps](xe-svm-stale-map/AGENT-INSTRUCTIONS.txt) for a test report |
| 55 | **Shared GPU: memory is taken from a virtual machine, but 1 address cache (MERT) is not told.** It can still reach memory which belongs to somebody else by then. Newest data center chip (Crescent Island), Linux 7.0 to 7.4 | not mailed, nobody else has posted it | [explanation](xe-mert-flush/1-BUG-AND-FIX.md) | [patch, 1 word, compiles](xe-mert-flush/0001-drm-xe-pf-Invalidate-the-MERT-TLB-before-freeing-LMT.patch) | human signs and mails it to intel-xe |

## Linux kernel, virtual machines and storage

| nr | bug | state | explanation | patch or report | steps |
|---|---|---|---|---|---|
| 53 | **vsock: sender and receiver wait for each other forever.** Sender may only use its own room since January 2026, receiver still sleeps until more than that is there. Ran on 6.18.71, 7.0-rc4, 7.4; 6.18.0 is right | not mailed, nobody else has posted it | [explanation](vsock-virtual-machines/1-BUG-AND-FIX.md) | [patch, tested on 7.4](vsock-virtual-machines/0001-vsock-virtio-don-t-wait-for-more-data-than-the-peer-.patch) | [steps](vsock-virtual-machines/AGENT-INSTRUCTIONS.txt) |
| 54 | **vsock: 456 small messages accepted, 0 delivered, connection closed**, with normal settings and 17 % of promised room. Ran on 6.18.71 and 7.4; 6.18.0 and 7.0-rc4 are right | not mailed. Its cause is known to authors, its effect is not written anywhere | [explanation](vsock-virtual-machines/1-BUG-AND-FIX.md) | [report](vsock-virtual-machines/SEQPACKET-REPORT.txt) | [steps](vsock-virtual-machines/AGENT-INSTRUCTIONS.txt) |

## Intel's official compiler (IGC)

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 15 | Rotate loses a minus, or goes in the wrong direction. TornadoVM (Java on graphics chips) is hit, on a real Intel chip | repair sent on 31 December, [pull request 528](https://github.com/intel/intel-graphics-compiler/pull/528) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (A) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-rotate.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 16 | Byte swap inside an `if` destroys data; **a real program is hit: hashcat misses passwords** | not reported, [report ready](intel-official-compiler/BYTE-SWAP-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (B) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-byte-swap.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 17 | Broadcast: some lanes take a value from a wrong lane | not reported, [report ready](intel-official-compiler/BROADCAST-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (C) | [patch, compiled, test could not run here](intel-official-compiler/draft-fix/DRAFT-broadcast.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 18 | **`add_sat(7, 7)` gives 9223372036854775807**: 64-bit `add_sat(x, x)` is wrong for every x except 0. Packages built with LLVM 22 (2.43.10, 2.44.5) | not reported, [report ready](intel-official-compiler/ADD-SAT-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 19 | `mad_sat(negative, 0, z)`, 64 bit | **repaired** in source of 25 November, no release has it yet. Do not send | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | - |
| 20 | Dot product of widened 16-bit numbers loses its sign | not reported | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (small ones) | - | - |
| 43 | **Minus sign gets lost**: `v = -q; s = 1 - q;` with 16-bit numbers inside an `if`. Every chip, every version | not reported, [report ready](intel-official-compiler/LOST-MINUS-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (D) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-lost-minus.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 44 | **Clustered reduction destroys values of sleeping lanes** inside an `if`. Every chip, every version | **known at Intel**: repaired on 16 December, taken back, tried again on 18 December, taken back. Do not send as new | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (E) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-clustered-reduction.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 45 | **Swap red and blue of a pixel destroys colors** inside an `if`: bytes are moved inside same register, piece by piece. Versions 2.40.14, 2.43.10, 2.44.5, nearly every chip; mixing bytes of two numbers also in today's source | not reported, [report ready](intel-official-compiler/PIECES-IN-PLACE-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (F) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-pieces-in-place.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 46 | **Halves of a 64-bit number get mixed up** inside an `if` or a loop, for example `x = (x << 32) \| next`. Newer versions, newest chips and data center | not reported, [report ready](intel-official-compiler/PIECES-IN-PLACE-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (G) | same patch as 45 | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 47 | **Sign of an 8-bit product is taken from wide product**: `q = x * 3; q / 4`, also `p < 0` and `p == 0`. Every version, Skylake to Meteor Lake and Arc A-series | not reported, [report ready](intel-official-compiler/BYTE-PRODUCT-SIGN-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (H) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-byte-product-sign.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 48 | **Dot product reads a 16-bit input as if it had 32 bits**, in a form Intel's own documentation does not allow. Every version, Tiger Lake and newer (Lunar Lake, Battlemage, Panther Lake only if number was in a register before) | not reported, [report ready](intel-official-compiler/DOT-PRODUCT-REPORT-FOR-INTEL.md) | [explanation](intel-official-compiler/1-BUG-AND-FIX.md) (I) | [patch, tested](intel-official-compiler/draft-fix/DRAFT-dot-product-input.patch) | [steps](intel-official-compiler/INTEL-COMPILER-CHECK.md) |
| 50 | **Lane number is lost when a byte of another lane's value is used**: `(sub_group_broadcast(x, 4) >> 8) & 0xff` takes lane 0. Every chip and version tested, newest source too. **OpenVINO, Intel's own AI toolkit, is hit**: its 8-bit matrix product (`mmad.cl`) comes out wrong with 2.43.10 and newer | not reported, report ready | [explanation](intel-official-compiler/6-LOST-LANE.md) | [cause and proposal](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md), not built | [report](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md) |
| 51 | **64-bit minus ignores a broadcast**: `y - sub_group_broadcast(x, 0)` computes `y - x` of own lane. Tiger Lake to Arrow Lake and Arc A-series, every version tested, newest source too | not reported, report ready | [explanation](intel-official-compiler/6-LOST-LANE.md) | [cause and proposal](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md), not built | [report](intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md) |
| 52 | **2 numbers of 32 bits put together to 1 of 64 bits: wrong places are used.** `((ulong)p.z << 32) \| p.w` of a picture element takes 2 registers which nobody filled; `as_ulong2(v.xzyw).s1` takes part 0; a 64-byte block used in both sizes can send a write to a random address. New since October: releases 2.44.0 to 2.44.6 and newest source, Battlemage and Panther Lake | not reported, report ready | [explanation](intel-official-compiler/7-PACKED-PAIR.md) | [draft](intel-official-compiler/draft-fix/DRAFT-packed-pair.patch), not built | [report](intel-official-compiler/PACKED-PAIR-REPORT-FOR-INTEL.md) |

## Mesa, old Intel shader compiler (brw)

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 21 | Clamped subtraction destroys an earlier yes / no answer | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (A) | [draft patch](shader-compiler/old-compiler-draft-fixes/0001-DRAFT-brw-clamped-subtraction-without-flag.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 22 | Compiler reads an ingredient again after it has changed | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (B) | [draft patch](shader-compiler/old-compiler-draft-fixes/0003-DRAFT-brw-only-look-through-ALU-when-its-registers-a.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 23 | "First lane decides for everybody" is ignored | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (C) | [draft patch](shader-compiler/old-compiler-draft-fixes/0004-DRAFT-brw-cmod-propagation-with-a-single-channel-as-.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 24 | Shuffle inside an `if` overwrites its own source | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (D) | [draft patch](shader-compiler/old-compiler-draft-fixes/0005-DRAFT-brw-shuffle-in-place-needs-its-own-register.patch) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 25 | A parked value gets destroyed (rare) | never showed a wrong result. Do not send | [explanation](shader-compiler/1-BUG-AND-FIX.md) (E) | [draft patch](shader-compiler/old-compiler-draft-fixes/0006-DRAFT-brw-SUB_SAT-of-any-size-can-write-accumulator.patch) | - |

## Mesa, new Intel shader compiler (Jay)

Trial repairs which show the causes: [shader-compiler/new-compiler-trial-repairs/](shader-compiler/new-compiler-trial-repairs/README.md). For study only, not for submission; its README says what Mesa allows.

| nr | bug | state | explanation | patch or small program | steps |
|---|---|---|---|---|---|
| 26 | Division inside a small `if` gives garbage | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (F) | [shader](shader-compiler/shaders/F-divide-by-ten-in-if.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 27 | Counting lanes inside an `if` counts lanes which never went in | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (G) | [shader](shader-compiler/shaders/G-ballot-in-if.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 28 | Missing waits after `if` and after loops | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (H) | [shader](shader-compiler/shaders/H1-value-after-loop.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 29 | A skipped store makes the compiler forget to wait for an older read | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (11) | [shader](shader-compiler/shaders/H2-fill-empty-slot.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 30 | Register which selects a buffer is overwritten without waiting | not reported | [explanation](shader-compiler/1-BUG-AND-FIX.md) (H) | - | - |
| 31 | Adding certain big constants uses a wrong sign | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (2) | [shader](shader-compiler/shaders/J-64bit-constant.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 32 | Counting lanes with a shared condition also counts sleeping lanes | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (3) | [shader](shader-compiler/shaders/J-ballot-same-for-all.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 33 | Compiler itself crashes on a choice between two constants | **repaired** on 29 December. Do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (5) | - | - |
| 34 | Lane count used as shift amount reads a wrong register | **repaired** on 26 December. Do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (6) | [shader](shader-compiler/shaders/J-ballot-as-shift.comp) | [steps](shader-compiler/chip-check/CHIP-CHECK.md) |
| 35 | "Not" of a zero constant is lost | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (7) | - | - |
| 36 | Yes / no value as input of some instructions gives illegal machine code | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (8) | - | - |
| 37 | Shuffle of a small value overwrites its neighbour | never showed a wrong result. Do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (9) | - | - |
| 38 | Lower part of a value is read where the upper part is needed (least checked) | never showed a wrong result. Do not send | [explanation](hunt-logs/shader-compiler.md) (22:57 UTC) | - | - |
| 39 | A constant "yes" counts for a single lane only | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (12) | [patch](shader-compiler/new-compiler-trial-repairs/0011-wip-12-1-bit-true-read-as-lane-mask.patch) for study | - |
| 40 | Comparison for all lanes runs for a single lane only | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (14) | [patch](shader-compiler/new-compiler-trial-repairs/0013-wip-14-per-lane-cmp-must-not-merge-into-scalar-def.patch) for study | - |
| 41 | Constant as third input of a dot product (only read in the code) | not reported | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (15) | [patch](shader-compiler/new-compiler-trial-repairs/0014-wip-15-no-dp4a-src2-bfe-src2-immediates.patch) for study | - |
| 42 | Absolute value of a constant (only read in the code) | never showed a wrong result. Do not send | [explanation](tools/shader-compiler-fuzzer/BUGS.md) (16) | [patch](shader-compiler/new-compiler-trial-repairs/0015-wip-16-no-immediates-into-abs-sources.patch) for study | - |

## Not counted

- Patch 2/2 of the TLB series (signal fences only after a GT reset): on hold, an automatic reviewer found holes in it.
- Bugs which Intel had already fixed or somebody else had already reported (some are listed in `hunt-logs/`).
- `xe-rediscovered/`: two known bugs which a model found again.
