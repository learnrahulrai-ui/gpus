# Lane of a constant-index broadcast/shuffle is lost in byte unpack, byte pack and 64-bit sub: wrong results, OpenVINO's mmad.cl is hit

State on 29 December 2026. Found and written with the help of an AI coding assistant. We have not run it on Intel hardware. The evidence is the generated machine code, shown below, and a software model of the EU that runs it.

**Title for the issue:** `Constant-lane sub_group_broadcast/shuffle: lane is lost in EmitUnpack4i8, EmitPack4i8 and EmitSubPair (wrong results, OpenVINO mmad.cl affected)`

## What goes wrong

```c
r[i] = (sub_group_broadcast(a[i], 4) >> 8) & 0xff;      // every lane gets a byte of lane 0, not of lane 4
r[i] = b[i] - sub_group_broadcast(a[i], 0);             // long: every lane subtracts its own a[i]
```

No control flow, no special values. Same with `intel_sub_group_shuffle(x, <constant>)`. The kernels are in `check/lane-byte.cl`, `lane-dot.cl` and `lane-minus.cl`; compile with `ocloc compile -file lane-byte.cl -device bmg -options "-cl-std=CL3.0"` and `IGC_ShaderDumpEnable=1`.

IGC 2.44.5:

```
lane-byte.cl, bmg          load.ugm.d32.a64 (16|M0)  r11:1 ...
                     (W)   mov (1|M0)   r1.8<1>:ud    r11.1<0;1,0>:ub        lane 0, byte 1. Lane 4 is r11.17

lane-dot.cl, bmg     (W)   shr (1|M0)   r1.8<1>:ud    r12.4<0;1,0>:ud  8:w   bytes 1 to 3: lane 4, right
                     (W)   mov (1|M0)   r1.44<4>:b    r12.0<0;1,0>:d         byte 0: lane 0, should be r12.4

lane-minus.cl, dg2         subb (8|M0)  r18.0<1>:ud   r10.0<2;1,0>:ud  r14.0<2;1,0>:ud    no scalar region left
```

## OpenVINO

`mmad16x16()` from OpenVINO's `kernel_selector/cl_kernels/include/mmad.cl` (f6f5b86, 29 December 2026), compiled unchanged for Battlemage, 16 lanes:

| | IGC 2.40.14 | IGC 2.44.5 |
|---|---|---|
| scalar bytes read, by lane | none (whole dwords, lanes 0 to 15) | 240, **all from lane 0** |
| result in the software model, 4 signed/unsigned combinations | right | wrong |

2.43.10, 2.43.11 and a build of master f690610 are wrong as well. Control: with a lane number the compiler cannot know (`n + get_global_offset(0)`), all 32 runs are right. We did not run OpenVINO itself.

## Which chips, which versions

- Byte unpack and pack: Arc A-series, Battlemage, Panther Lake; 16 and 32 lanes. 2.40.14, 2.43.10, 2.43.11, 2.44.5, master f690610.
- 64-bit sub: chips where IGC emulates 64-bit integers. Wrong code for tgllp, dg1, adls, adlp, dg2, mtl-u, arl-h. Same versions. `y - x` is also wrong for lane 0 here.
- The functions named below are unchanged in master e64993d (29 December 2026).

## Cause

`CodeGenPatternMatch::GetRegionModifier()` folds a `WaveShuffleIndex` / `WaveBroadcast` with a constant lane below 16 into the source: the value becomes the shuffled variable, and the lane goes into `elementOffset` with a `<0;1,0>` region. It does so even when the caller passed `regioning = false`.

`MatchUnpack4i8()`, `MatchPack4i8()` and `matchSubPair()` call `GetSource(..., false, false, ...)`. Their emitters `EmitUnpack4i8()`, `EmitPack4i8()` and `EmitSubPair()` take only `GetSrcVariable(source)` and set a region of their own or none, so region and lane are dropped.

`EmitAddPair()` calls `SetSourceModifiers()` for its four sources and is right. `EmitSubPair()` has no such loop.

## Possible fix (not built, not tested)

Either honour `regioning == false` in `GetRegionModifier()` and let callers which apply the region ask for it, or apply it in the three emitters: the loop from `EmitAddPair()` in `EmitSubPair()`, `SetSourceModifiers(0, sources0[i])` (and `sources1[i]`) in `EmitPack4i8()`, and `elementOffset * 4 + index` with the scalar region in `EmitUnpack4i8()`. The first closes the class: other emitters which only use `GetSrcVariable()` have the same trap.

## Also wrong, cause not looked at yet

With such a value as an operand: 64-bit multiply on Arc A-series; the upper half of `(ulong)x * y + z` on Arc A-series, and with 32 lanes on Battlemage.

## Known?

We searched the issue list of this repository and of compute-runtime for broadcast and shuffle and found no report of it. Nearest: #402 and #451, both about other shuffles.
