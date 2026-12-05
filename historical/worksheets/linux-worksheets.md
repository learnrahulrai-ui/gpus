# Linux historical bug worksheets (15)

All numerical inputs, addresses, times, rates and state transitions below are **synthetic teaching data**, not logs or historical measurements, unless a source fact is explicitly identified. Complete task 01 before task 02. No solution key. The diagrams model one discriminating relationship, not a full driver implementation. Tasks 01–02 vary independent dimensions; task 03 transfers the same reasoning to a non-GPU problem. Read [research protocol](research-protocol.md) for evidence gates, source traversal and difficulty progression. Original reported symptoms and evidence levels remain in the parent catalog. Each section ends with failure predictions.

## L01 — Braswell context visibility

```text
CPU PTE: old 0x1000 → pending 0x2000
GPU read t=12; memory visible t=17; submit t=10
[virtual page 3] → [physical page ?]
```
01. Calculate 12−10 and 17−12; record the read and visibility order; fill which PTE value is observable under this model.
02. Swap visibility to t=9; trace read at t=12; compare both physical targets and record the invariant.
03. Non-GPU transfer: storage write visible at t=7, consumer read t=4; fill observed version.
04. Extract: stale translation; execution before visibility; device-specific barrier requirement
05. Source: [stable patch, lines 22–29 and diff 49–61](https://lists.openwall.net/linux-kernel/2018/12/18/845); [upstream commit](https://github.com/torvalds/linux/commit/cf66b8a0ba142fbd1bf10ac8f3ae92d1b0cb7b8f) — DIRECT: author and diff identify Braswell-specific visibility defect.
06. Verify: Compare context-update diff against introducing reference 987abd5c62f9; distinguish CPU visibility from GPU visibility.
07. Pending: Parent source, callers, original review replies, hardware trace and regression test.
08. Failure predictions: F1 CPU store time=GPU visibility time; F2 generalizing the device-specific ordering claim; F3 treating example addresses/times as recorded.

## L02 — Nouveau topology teardown

```text
[manager 0x100] → [branch 0x200: 96 B]
                → [port 0x300: 48 B]
                → [port 0x400: 48 B]
parent=128 B; 7 create/delete cycles
```
01. Calculate allocations per cycle and bytes remaining if only the 128 B parent is freed; record live objects after each of 7 cycles.
02. Repeat with 0 branches and 2 ports, then with 1 branch and 0 ports; list ownership edges requiring verification.
03. Non-GPU transfer: 3 directory entries × 64 B plus 1 parent; calculate unfreed bytes after parent-only delete.
04. Extract: topology manager; child ports/branches; parent free
05. Source: [2018 patch body and diff, lines 19–41](https://lists.openwall.net/linux-kernel/2018/12/11/1700) — DIRECT: patch describes omitted topology teardown and leaked descendants.
06. Verify: Trace nv50_mstm_del and the topology manager destroy contract; no real allocation sizes asserted.
07. Pending: Introducing f479c0ba4a17, helper internals, test and merge status.
08. Failure predictions: F1 parent free implies child free; F2 count only parent bytes; F3 use fabricated sizes as measured.

## L03 — VGEM failed handle ownership

```text
[object 0x100 | refs=1 | alive=1]
handle-create result: success / -12
handle success adds 1 reference; failure adds 0
```
01. Fill refs after handle creation and creator put for both cases; count releases and destructor entries.
02. Repeat failure with an independent existing reference in a hypothetical model; distinguish object alive from caller ownership.
03. Non-GPU transfer: file handle allocation fails after object construction; draw 2 independent ownership edges.
04. Extract: handle-create failure; reference drop; second destruction
05. Source: [2019 patch body and diff, lines 18–27, 37–53](https://lists.openwall.net/linux-kernel/2019/02/26/840) — DIRECT: syzkaller fault injection report and diff; VGEM is virtual.
06. Verify: Follow vgem_gem_create through success/failure; use the prior ownership_exercise.cpp only after manual trace.
07. Pending: syzbot e73f2fb5ed5a5df36d33 original report, helper ref contract, merge/backports.
08. Failure predictions: F1 release count confused with destructor count; F2 failure treated as owning a handle; F3 assume actual independent reference.

## L04 — AMDGPU register read versus gfxoff

```text
t=0 gfx domain active; t=3 power-gated
t=5 read requested; t=25 deadline; response absent
control: active, read t=5, response t=8
```
01. Calculate deadline budget and control read latency; mark which observation establishes a hang in the model.
02. Make read start at t=2 and response t=4 with gate at t=3; record overlap; specify one additional timestamp needed to discriminate a race.
03. Non-GPU transfer: peripheral asleep at t=3, bus transaction t=5; fill response state.
04. Extract: register-read interface; gfxoff; hang
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find amdgpu_kms.c diff; trace power-control references and read caller; compare with no-read idle control.
07. Pending: Individual patch, register access sequence, power state log and hardware.
08. Failure predictions: F1 treat timeout as proof of power gating; F2 confuse power flag with actual domain state.

## L05 — Original Raven gfxoff stability

```text
100 trials each: original Raven gfxoff on=9 failures/off=1
control ASIC on=2/off=2
```
01. Calculate four rates; calculate on−off percentage-point differences per ASIC.
02. Compute additional failures expected per 1,000 trials using the model rates; do not extrapolate beyond the model without confidence data.
03. Non-GPU transfer: two firmware revisions, 100 trials each; compare within revision.
04. Extract: original Raven; stability regression; gfxoff
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Locate gfx_v9_0.c exact ASIC predicate; compare stepping and driver version with same workload.
07. Pending: Individual patch, error signatures, regression origin, control data.
08. Failure predictions: F1 pool ASICs; F2 infer every Raven affected; F3 treat sample counts as evidence.

## L06 — Raven scatter/gather revert

```text
contiguous buffer: 3×4096 B
scatter pages: 0x1000,0x9000,0x4000
same logical length; same workload
```
01. Calculate total bytes and physical gaps; draw three logical page mappings in order.
02. Compare a synthetic 2×2 matrix: S/G enabled/disabled × contiguous/scattered; mark which tests must share hardware and workload.
03. Non-GPU transfer: file blocks 1,9,4 mapped to three logical blocks; draw translation.
04. Extract: Raven; S/G enablement reverted; stability
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find original enable commit and revert; check actual changed feature and affected configuration before inferring mechanism.
07. Pending: Diff pair, failure report, memory mapping trace, negative results.
08. Failure predictions: F1 assume S/G itself caused every regression; F2 equate noncontiguous pages with corrupt data.

## L07 — i915 dumb_create without CRTC

```text
CRTC list (case A):
 [id 31]
 [id 48]
case B: []
request: width=1920,height=1080,4 B/pixel
```
01. Calculate requested bytes before alignment; trace which list access is defined for A/B without dereferencing empty list.
02. Repeat with width=1,height=1 and no CRTC; separate size validity from display-resource availability.
03. Non-GPU transfer: valid 4 KiB request with 0 available devices; trace independent conditions.
04. Extract: dumb_create ioctl; no display controller; oops
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Locate intel_display.c patch; confirm exact failing access and contract, not a guessed pointer.
07. Pending: Individual diff, caller, affected display configuration, test.
08. Failure predictions: F1 nonempty allocation means nonempty CRTC list; F2 assume all displayless systems reject dumb buffers.

## L08 — i915 gamma lookup-table flash

```text
old LUT: [0,80,160,255] (vertical on paper)
new LUT: [0,64,192,255]
frame reads entries 1,2 at t=4,6; update entry 1 at t=3,2 at t=7
```
01. Fill observed entries at t=4,6; compare against all-old and all-new vectors.
02. Calculate absolute difference for each affected entry; repeat with updates complete at t=2.
03. Non-GPU transfer: two related configuration fields read across an update; trace mixed generation.
04. Extract: VLV/CHV; gamma LUT update; visible flash
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find intel_color.c diff, hardware-use predicate and update timing; model does not assert real LUT programming order.
07. Pending: Individual patch, hardware timing, affected modes and capture.
08. Failure predictions: F1 assume mixed values proven from flash; F2 infer precise hardware event from sample time.

## L09 — i915 PMU frequency units

```text
counter at 0 ms=100000 cycles
counter at 2 ms=1600000 cycles
counter at 5 ms=3400000 cycles
```
01. Calculate cycle deltas and delta/time in Hz for both windows.
02. Calculate weighted average over 5 ms; compare arithmetic mean of the two window frequencies.
03. Non-GPU transfer: odometer delta divided by elapsed seconds; preserve units.
04. Extract: accumulated cycles; frequency unit
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find i915_pmu.c diff; verify real counter scaling and ABI before applying formula.
07. Pending: Individual patch, counter representation, PMU reading comparison.
08. Failure predictions: F1 report cycles as Hz; F2 unweighted averaging unequal windows; F3 ignore counter rollover.

## L10 — i915 userptr page-lock conflict

```text
T1: page lock=1 → try_to_unmap → notifier → put_pages
T1: second lock request → ?
T2: mapped page lock=0, dirty=1
```
01. Draw the wait-for graph for T1 attempting the same nonrecursive lock; count distinct owners and outstanding requests.
02. For T2 and a contended T3 (lock held by another thread), fill the dirty-state and lock-state outcomes for a conditional acquisition model; identify evidence needed for correctness.
03. Non-GPU transfer: callback re-enters a nonrecursive mutex; draw owner/waiter edges.
04. Extract: page reference is insufficient; notifier re-entry; lock acquisition; risk of missed dirtying
05. Source: [July 2019 recursive-lock patch](https://lore-kernel.gnuweeb.org/intel-gfx/20190716124931.5870-1-chris%40chris-wilson.co.uk/); [November 2019 patch/review thread, lines 105–155, 710–734, 1827–1845](https://lore-kernel.gnuweeb.org/intel-gfx/20191111133204.4uofddIfj_SlenA18bQR_9TxVLmevQNmhEU2m1rnt1Q%40z/T/) — DIRECT: patch and selected review excerpts show mapped-page dirtying versus recursive locking; CI excerpt reports already-applied patches, not runtime test failure.
06. Verify: Trace July objection, prior cb6d7c7dc7ff and revert 505a8ec7e11a; November diff; separate lock ownership from refcount.
07. Pending: [kernel bug 203317](https://bugzilla.kernel.org/show_bug.cgi?id=203317), [freedesktop bug 112012](https://bugs.freedesktop.org/show_bug.cgi?id=112012), full thread, actual regression tests.
08. Failure predictions: F1 propose blocking lock without tracing re-entry; F2 call missed dirtying harmless; F3 interpret CI application failure as reproduced kernel crash.

## L11 — i915 request peeking lifetime

```text
reader t=3 → ptr 0x100
writer t=5 → retire 0x100
reader t=8 → dereference 0x100
case B: reclamation t=10
```
01. Calculate read-to-retirement and retirement-to-dereference intervals; classify lifetime overlap in each case.
02. Enumerate retire times 2,4,9 with read t=3/deref t=8; distinguish lookup visibility from safe dereference.
03. Non-GPU transfer: concurrent linked-list reader and node removal; draw ownership and read interval.
04. Extract: request pointer; peeking; reclamation race
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html); [Intel 2019-11-07 maintainer pull](https://lore-kernel.gnuweeb.org/intel-gfx/20191107145058.GA17401%40jlahtine-desk.ger.corp.intel.com/) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Inspect i915_scheduler.c actual RCU region and lifetime contract; distinguish removal from free.
07. Pending: Individual commit variants, caller, RCU grace-period evidence, tests.
08. Failure predictions: F1 pointer load implies owned reference; F2 retirement equals free; F3 assume every RCU read protects after unlock.

## L12 — i915 engine-pool access permissions

```text
[pool page 0x1000 | CPU write=1 | GPU write=?]
requested operations: R,R,W,R,W
intended access: read-only (model)
```
01. Count read and write operations; mark which conflict with the stated model contract.
02. Separate CPU mapping and GPU mapping permissions; fill a 2×2 allowed/denied table without assuming one controls the other.
03. Non-GPU transfer: read-only file descriptor and independent writable mapping; compare authority.
04. Extract: pool objects; read-only
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find intel_engine_pool.c diff and permission enforcement path; identify exact address space.
07. Pending: Individual patch and motivation, affected object type, tests.
08. Failure predictions: F1 assume CPU and GPU permissions identical; F2 assume enforcement hardware without source.

## L13 — i915 framebuffer physical-address mapping

```text
CPU physical=0x200000; GPU virtual=0x900000
page size=4096; requested offset=8192
mapping target address class=?
```
01. Calculate both candidate addresses and page-frame numbers; keep address classes separate.
02. Repeat offset=4095 then 4096; fill page index and within-page remainder for each; identify mapping API contract before choosing.
03. Non-GPU transfer: file offset vs disk block address; separate lookup from physical location.
04. Extract: fb_mmap; physical address; page-table corruption
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html); [Intel maintainer pull, 2019-11-21](https://lore-kernel.gnuweeb.org/intel-gfx/20191121165339.GA23920%40intel.com/) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Inspect commit 71d122629c04707eb7f65447fb2f5bd092d98ce3 and parent, intel_fbdev.c; validate address type from actual API.
07. Pending: Individual diff, exact corruption path, reproducer and hardware.
08. Failure predictions: F1 same numeric type means same address space; F2 invent actual page-table layout.

## L14 — AMD unsupported power message

```text
ASIC A supports query=1; B=0
A: 20 queries, 0 errors; B:20 queries,20 errors (model)
```
01. Calculate unsupported request and error rates per ASIC; distinguish capability failure from device failure.
02. Repeat with 0 queries for B; record denominator and which metric becomes undefined.
03. Non-GPU transfer: optional protocol command on two device versions; trace capability first.
04. Extract: unsupported ASIC; power message failures
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Find smu7_hwmgr.c capability predicate and firmware response; distinguish unsupported message from power reading.
07. Pending: Individual diff, firmware versions, supported ASIC list.
08. Failure predictions: F1 divide by zero; F2 classify expected unsupported response as hardware crash.

## L15 — AMD Navi10 fine-grained DPM force level

```text
levels in MHz (model):
[0:300]
[1:700]
[2:1100]
[3:1500]
requested range=700..1100
```
01. Fill allowed indices, corresponding bitmask and number of candidates under the model.
02. Repeat for singleton 1100..1100 and empty 1200..1000; identify invalid range without claiming real firmware encoding.
03. Non-GPU transfer: select permitted operating speeds from four discrete values.
04. Extract: fine-grained DPM; force level
05. Source: [2019 DRM maintainer pull, summary and file list](https://lkml.iu.edu/hypermail/linux/kernel/1911.2/06635.html) — DIRECT: maintainer summary only; mechanism beyond it is unverified.
06. Verify: Inspect navi10_ppt.c actual mask/range encoding before interpreting observed clock.
07. Pending: Individual diff, firmware contract, test traces.
08. Failure predictions: F1 confuse MHz, indices and masks; F2 assume sample table is Navi10 specification.

