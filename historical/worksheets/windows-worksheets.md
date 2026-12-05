# Windows historical bug worksheets (17)

All numerical inputs, addresses, times, rates and state transitions below are **synthetic teaching data**, not logs or historical measurements, unless a source fact is explicitly identified. Complete task 01 before task 02. No solution key. The diagrams model one discriminating relationship, not a full driver implementation. Tasks 01–02 vary independent dimensions; task 03 transfers the same reasoning to a non-GPU problem. Read [research protocol](research-protocol.md) for evidence gates, source traversal and difficulty progression. Original reported symptoms and evidence levels remain in the parent catalog. Each section ends with failure predictions.

## W01 — Secondary display reconnect, 0x116

```text
clone mode; t=0 displays 1,2 connected
 t=5 disconnect 2; t=9 outputs off; t=12 reconnect 2
```
01. Calculate disconnected and output-off intervals; fill the event order.
02. Compare a control where reconnect occurs t=7 before output-off t=9; record changed ordering and the missing actual evidence.
03. Non-GPU transfer: reconnect a peripheral before vs after controller sleep; compare state sequences.
04. Extract: clone mode; secondary port; outputs off; reconnect
05. Source: [KB971572](https://support.microsoft.com/en-us/topic/error-message-when-you-hot-plug-a-display-to-the-secondary-display-port-on-a-computer-that-is-running-windows-vista-or-windows-server-2008-stop-0x00000116-2563486a-31a2-b25d-8b10-d587c4042726) — DIRECT: documented trigger and hotfix, not internal cause.
06. Verify: Compare Vista/Server 2008 build and dxgkrnl.sys 6.0.6002.22175 x64 file table; do not infer all 0x116 cases identical.
07. Pending: Matched dump, pre/post binary, private source and validation logs.
08. Failure predictions: F1 identify cause by stop code alone; F2 omit clone mode or sleep order.

## W02 — Heavy load reset, 0x7E

```text
submitted=37; completed=29 at t=10
reset t=12; new submit t=13; restoration state=?
```
01. Calculate outstanding work before reset; record unknown fate of those jobs rather than assuming replay or loss.
02. Compare hypothetical restoration completion t=11 vs t=14; mark which overlaps new submit; fill independent diagnostic observation.
03. Non-GPU transfer: controller reset with 8 pending requests; list reconciliation evidence.
04. Extract: heavy GPU load; timeout; reset; inconsistent state
05. Source: [Microsoft heavy-load 0x7E hotfix](https://support.microsoft.com/en-us/topic/-stop-0x0000007e-system-thread-exception-not-handled-error-when-the-gpu-is-under-heavy-load-conditions-in-windows-7-or-windows-server-2008-r2-504fd560-a6db-89b9-b4f3-f18567d76aee) — DIRECT: Microsoft cause describes inconsistent state after timeout/reset; no private diff.
06. Verify: Check dxgkrnl.sys 6.1.7600.20714 x64, actual dump and reset contract; use reset_exercise.cpp after worksheet.
07. Pending: Actual queue contents, reset callback ordering, dump parameters, patch implementation.
08. Failure predictions: F1 outstanding count is proof of lost jobs; F2 invent reset callback names; F3 equate 0x7E with all TDRs.

## W03 — Hybrid GPU allocation failure, 0x10E

```text
GPU A free=96 MiB; GPU B free=32 MiB
request=48 MiB on B; alternate verifier failure with free=96 MiB
```
01. Calculate free minus request per GPU; record which device was selected; do not sum incompatible pools.
02. Compare natural shortage and forced allocation failure with 100 trials each; design equal trigger controls and count actual allocation failures.
03. Non-GPU transfer: two independent storage pools 96/32 MiB; select target before checking capacity.
04. Extract: heterogeneous GPUs; low memory or injected allocation failure
05. Source: [Microsoft hybrid graphics 0x10E hotfix](https://support.microsoft.com/en-us/topic/-0x0000010e-stop-error-occurs-on-a-computer-that-uses-hybrid-graphics-in-a-heterogeneous-gpu-configuration-and-that-is-running-windows-7-or-windows-server-2008-r2-f98e5e58-23ab-546b-e0f9-95fc130d67a7) — DIRECT: documented allocation failure triggers and hotfix, no internal diff.
06. Verify: Compare x64 dxgkrnl.sys/dxgmms1.sys 6.1.7601.21730 and exact stop parameters; distinguish physical and budget limits.
07. Pending: Matching dump, allocation call, original internal report, actual memory budgets.
08. Failure predictions: F1 sum free memory across devices; F2 assume every 0x10E is this bug; F3 run fault injection on daily system.

## W04 — 406244 accelerated online video crash

```text
100 playbacks: acceleration on=8 crashes; off=1
same video/driver (model)
```
01. Calculate failure rates and difference.
02. Repeat with 25 on/200 off and counts 2/2; compare counts against rates.
03. Non-GPU transfer: hardware vs software decoding on a separate device; match input.
04. Extract: online video; acceleration; crash; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match video codec/browser, driver version, acceleration setting and crash evidence.
07. Pending: Actual vendor report, minidump, patch, codec data.
08. Failure predictions: F1 acceleration implies root cause; F2 unequal denominators.

## W05 — 406590 Flash/Chrome hang

```text
playback progress t=0:0 frames; t=2:120; t=4:120; t=6:120
browser heartbeat t=6:present
```
01. Calculate frame-rate per interval and time without progress.
02. Compare second model where browser heartbeat also stops; record evidence needed to distinguish browser hang from video pipeline stall.
03. Non-GPU transfer: UI responsive while worker queue stops advancing; measure separately.
04. Extract: Flash; Chrome; hardware acceleration; hang; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Capture browser process/thread state, GPU process state, acceleration and Flash version.
07. Pending: Internal report, dump, hang signature, fix.
08. Failure predictions: F1 equate frame stall with whole browser hang; F2 apply obsolete Flash setup to modern browser.

## W06 — 406493 display fails to wake

```text
sleep t=0; wake request t=100; signal t=104; first frame t=112
failed trial: first frame absent at t=130
```
01. Calculate signal and first-frame latency for control; mark failure observation interval.
02. Compare display signal present vs absent when frame missing; specify separate measurements.
03. Non-GPU transfer: sensor powers on but first sample missing; record ready vs data.
04. Extract: display sleep; intermittent wake failure; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Identify power mode, monitor signal, OS state and driver build.
07. Pending: Actual wake logs, link state, internal issue/fix.
08. Failure predictions: F1 confuse system sleep with display sleep; F2 assume no image proves no signal.

## W07 — 405807 144 Hz CrossFire launch crash

```text
refresh=144 Hz vs 60 Hz; GPU count=1 or 2
D3D launch trials=20 per cell
```
01. Calculate frame periods in ms; draw the four-cell comparison matrix.
02. For model failures [0,1,0,5] in order 60/1,60/2,144/1,144/2, compute rates; compare within refresh and GPU count.
03. Non-GPU transfer: two input rates and one/two workers; test interaction.
04. Extract: 144 Hz; CrossFire; D3D startup; intermittent crash; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match display timing, application version, driver, multi-GPU mode and exact crash.
07. Pending: Actual dump and issue history.
08. Failure predictions: F1 change both factors at once; F2 claim refresh timing caused the crash.

## W08 — 403996 Quad CrossFire stutter/tear

```text
frame intervals ms:
[8]
[9]
[30]
[7]
[26]
```
01. Calculate mean and range; compare with constant 16 ms intervals; preserve time ordering.
02. For refresh period 16.667 ms, count intervals exceeding one period; distinguish stutter from tearing using additional scanout evidence.
03. Non-GPU transfer: packets delivered at irregular intervals despite similar average throughput.
04. Extract: quad CrossFire; stutter or tearing; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Record presentation timestamps, scanout and four-GPU configuration; do not conflate artifacts.
07. Pending: Vendor trace, affected workloads, fix.
08. Failure predictions: F1 average FPS alone proves smoothness; F2 long intervals prove tearing.

## W09 — 402133 texture corruption

```text
expected 4×4 texture, 4 B/pixel
row pitch=24 B; row=2,col=3
buffer=96 B (model)
```
01. Calculate byte position with pitch vs packed width; compare addresses.
02. Repeat row=3,col=3 and col=4; test logical coordinate bounds separately from allocated bytes.
03. Non-GPU transfer: padded matrix rows in a file; calculate record position.
04. Extract: State of Decay; texture boundary/corruption; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Record resource dimensions, captures, driver and application version; pitch arithmetic is hypothesis exercise only.
07. Pending: Actual shader/resource capture, internal root cause.
08. Failure predictions: F1 assert pitch bug from texture symptom; F2 treat allocated padding as valid logical pixels.

## W10 — 405738 HDMI audio stays off

```text
TV enable=1,audio=1 → disable at t=2 → enable at t=7
video restored t=9; audio absent through t=20
```
01. Calculate disable duration and observation interval after video restoration.
02. Compare model control with audio restored t=11; distinguish display presence from audio endpoint availability.
03. Non-GPU transfer: reconnect dock with network active but audio missing; trace separate endpoints.
04. Extract: HDMI; TV disable/re-enable; audio remains off; resolved
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match display topology, audio endpoint state, driver version and reconnect order.
07. Pending: Audio/graphics traces, issue and fix.
08. Failure predictions: F1 video recovered implies audio recovered; F2 infer codec fault without evidence.

## W11 — 410367 R9 285 sleep-resume

```text
R9 285; CrossFire=1; S3 trials=40, failures=3; S4=40,failures=5 (model)
```
01. Calculate rates for S3 and S4 separately; distinguish black hang and BSOD counts.
02. Repeat with CrossFire off at matched trial counts; draw four comparison cells.
03. Non-GPU transfer: suspend-to-RAM vs hibernate on a controller; compare separately.
04. Extract: R9 285; CrossFire; S3/S4; black hang/BSOD; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Record actual sleep state, dump if any, GPU configuration and driver version; known does not mean fixed.
07. Pending: Later release notes, original issue, trace/dump.
08. Failure predictions: F1 pool S3/S4; F2 treat black hang as BSOD; F3 claim fix from known list.

## W12 — 410293 CrossFire game + Firefox transition

```text
game frames completed at t=0:1000,t=1:1060,t=2:1060
Firefox track switch t=1.2; GPU queue outstanding=4
```
01. Calculate frame deltas and bracket no-progress onset; compare track-switch timestamp.
02. Draw four control cells: gameplay on/off × track transition on/off, fixed CrossFire; identify further factor for a second comparison.
03. Non-GPU transfer: concurrent media and worker queue transitions; distinguish coincidence from cause.
04. Extract: CrossFire; gameplay; Firefox YouTube Mix transition; TDR; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match browser, media transition, workload, TDR evidence and multi-GPU mode.
07. Pending: Actual timeline, dump, subsequent fixed release.
08. Failure predictions: F1 temporal correlation proves cause; F2 assume browser alone triggers bug.

## W13 — 410255 sleep/resume while transcoding

```text
total frames=1800; completed before sleep=1170
resume completed counter=unknown; t_sleep=30,t_resume=90
```
01. Calculate outstanding frames and sleep duration; fill unknown resume progress only after evidence.
02. Compare transcoding inactive vs active, then S3 vs S4, matched workload; define distinct restart/hang outcomes.
03. Non-GPU transfer: resume interrupted file compression; count unfinished blocks.
04. Extract: Media Espresso; transcoding; sleep/resume; restart or hang; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match media workload, sleep state, hardware and driver; collect shutdown/resume logs.
07. Pending: Actual job state and dump, internal report, later fix status.
08. Failure predictions: F1 restart equals hang; F2 assume pending work automatically survives sleep.

## W14 — 410398 Eyefinity after orientation change

```text
two displays each 1920×1080 landscape
one rotated to 1080×1920; group enable after rotation
```
01. Calculate pixel counts before/after rotation; draw side-by-side bounding boxes with origins at y=0.
02. Reverse enable/rotate order as control; record observed black-display count per sequence.
03. Non-GPU transfer: rotate rectangular canvas before grouping; compare coordinate transforms.
04. Extract: portrait/landscape transition; enable Eyefinity; black screen; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match actual topology and rotation; do not assume sample geometry is driver layout.
07. Pending: Mode-set trace, internal issue and later fix.
08. Failure predictions: F1 equal pixel count implies identical geometry; F2 assume layout cause proven.

## W15 — 410391 primary display not retained

```text
outputs:
[ID 31 primary=0]
[ID 48 primary=1]
[ID 72 primary=0]
CrossFire disable → post IDs/order=?
```
01. Count primary flags and record primary ID independently of array position.
02. Control model reorder [72,31,48]; fill position of ID48 and compare with old position.
03. Non-GPU transfer: reorder list of network adapters; compare persistent ID and ordinal.
04. Extract: Eyefinity; disable CrossFire; primary display identity; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Record pre/post stable output IDs, primary selection and driver version.
07. Pending: Actual topology snapshot, fix and original issue.
08. Failure predictions: F1 conflate primary ID and index; F2 infer reorder as root cause.

## W16 — 409705 half 4K MST display black

```text
model 3840×2160; two equal horizontal tiles
left visible=1; right visible=0
```
01. Calculate pixels per tile and visible fraction; draw tile IDs.
02. Repeat with right visible and left absent; compare total pixels but distinct failed path; test enable vs disable separately.
03. Non-GPU transfer: two independent data channels each carry half a frame; count missing payload.
04. Extract: 4K MST; one side black; CrossFire toggle; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Confirm real tile topology, MST links, toggle direction, mode and driver.
07. Pending: Link/stream logs, topology, later fix.
08. Failure predictions: F1 4K always means 3840×2160; F2 assume actual display has the model's tiling; F3 same visible fraction implies same failed path.

## W17 — 408368 Fluid Motion artifacts

```text
model input 24 fps; output 60 fps; duration 5 s
artifact frames=9 with feature on,1 with feature off (equal output count assumed)
```
01. Calculate frame counts, output/input ratio and artifact rates.
02. Repeat with 30 fps input and 60 fps output; calculate ratio; compare on/off using matching clip and output count.
03. Non-GPU transfer: resample 24 samples/s to 60 samples/s; record output/input ratio.
04. Extract: Fluid Motion enabled; some scenarios; artifacts; known
05. Source: [AMD Catalyst Omega, resolved/known issues](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-OMEGA.html) — DIRECT: vendor-reported symptom/status only; internal mechanism unverified.
06. Verify: Match source cadence, output cadence, clip and driver; distinguish actual artifact counts from sample values.
07. Pending: Actual affected scenarios, video capture, internal report and later fix.
08. Failure predictions: F1 assume interpolation ratio proves defect; F2 claim all content affected.

