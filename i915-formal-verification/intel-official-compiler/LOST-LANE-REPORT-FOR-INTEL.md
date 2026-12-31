How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: Constant-lane sub_group_broadcast/shuffle loses its lane in byte unpack, byte pack and 64-bit sub (wrong results, OpenVINO mmad.cl is hit)

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated machine code shown below, and a software model of the EU that executes it.

No hardware is needed to see it: with IGC 2.44.5, `(sub_group_broadcast(x, 4) >> 8) & 0xff` and the same with lane 0 compile to the same instructions for bmg, dg2 and ptl. So do `y - sub_group_broadcast(x, 0)` and `y - x` (`ulong`) for dg2. In each pair at least one kernel is wrong.

## Problem

```c
#pragma OPENCL EXTENSION cl_khr_subgroups : enable
__attribute__((intel_reqd_sub_group_size(16)))
kernel void lane_byte(global const uint *a, global uint *r) {
   uint i = get_global_id(0);
   r[i] = (sub_group_broadcast(a[i], 4) >> 8) & 0xff;      // byte 1 of lane 4 is wanted, byte 1 of lane 0 is used
}

__attribute__((intel_reqd_sub_group_size(16)))
kernel void lane_minus(global const long *a, global const long *b, global long *r) {
   uint i = get_global_id(0);
   r[i] = b[i] - sub_group_broadcast(a[i], 0);             // a of lane 0 is wanted, every lane uses its own a
}
```

No control flow, no special values. `intel_sub_group_shuffle(x, <constant>)` behaves the same.

IGC 2.44.5 (`ocloc compile -file k.cl -device bmg -options "-cl-std=CL3.0"` with `IGC_ShaderDumpEnable=1`):

```
lane_byte, bmg          load.ugm.d32.a64 (16|M0)  r11:1 ...
                  (W)   mov (1|M0)    r1.8<1>:ud    r11.1<0;1,0>:ub      <- lane 0, byte 1. Lane 4 is r11.17

lane_minus, dg2         subb (8|M0)   r18.0<1>:ud   r10.0<2;1,0>:ud  r14.0<2;1,0>:ud     <- no scalar region left
```

Packing bytes has the same problem. In `as_char4(sub_group_broadcast(x, 4))[0] * as_char4(y)[0] + ... [3] * ... [3]`, byte 0 comes from lane 0 and bytes 1 to 3 from lane 4:

```
bmg               (W)   shr (1|M0)    r1.8<1>:ud    r12.4<0;1,0>:ud  8:w   <- byte 1, lane 4, right
                  (W)   mov (1|M0)    r1.44<4>:b    r12.0<0;1,0>:d         <- byte 0, lane 0, should be r12.4
```

## OpenVINO is hit

`mmad16x16()` from OpenVINO's `kernel_selector/cl_kernels/include/mmad.cl` (commit f6f5b86), compiled unchanged for Battlemage with 16 lanes. It broadcasts lanes 0 to 15 and uses the four bytes of each:

| | IGC 2.40.14 | IGC 2.44.5 |
|---|---|---|
| scalar bytes read | none, whole dwords of lanes 0 to 15 | 240, **all from lane 0** |
| result in the software model | right | wrong |

2.43.10, 2.43.11 and a build of master f690610 are wrong as well. Control: with a lane number the compiler cannot know (`n + get_global_offset(0)`) all runs are right. We did not run OpenVINO itself.

## Chips and versions

- Byte unpack and pack: wrong for Arc A-series, Battlemage and Panther Lake, 16 and 32 lanes, with 2.40.14, 2.43.10, 2.43.11, 2.44.5 and master. Right with 1.0.15468 (Ubuntu 24.04), which keeps the broadcast as an instruction of its own.
- 64-bit sub: chips where IGC emulates 64-bit integers. With 2.44.5 wrong code for tgllp, dg1, adls, adlp, dg2, mtl-u, arl-h. With 1.0.15468 also wrong, for icllp, tgllp, adlp, dg2. On Arc A-series we also ran 2.40.14, 2.43.10, 2.43.11 and master: wrong.

The functions named below are the same in master 17a09073 (29 December 2026).

## Cause

`CodeGenPatternMatch::GetRegionModifier()` folds a `WaveShuffleIndex` / `WaveBroadcast` with a constant lane below 16 into the source: the value becomes the shuffled variable, the lane goes into `elementOffset`, and the region becomes `<0;1,0>`. It does this even when the caller passed `regioning = false`.

`MatchUnpack4i8()`, `MatchPack4i8()` and `matchSubPair()` call `GetSource(..., false, false, ...)`. Their emitters `EmitUnpack4i8()`, `EmitPack4i8()` and `EmitSubPair()` only take `GetSrcVariable(source)`, so region and lane are dropped.

`EmitAddPair()` calls `SetSourceModifiers()` for its four sources and is right. `EmitSubPair()` has no such loop.

## Possible fix (not built, not tested)

- Honour `regioning == false` in `GetRegionModifier()`, and let the callers which apply the region ask for it. This closes the class: every emitter which only uses `GetSrcVariable()` has the same trap.
- Or apply it in the three emitters: the loop of `EmitAddPair()` in `EmitSubPair()`, `SetSourceModifiers()` in `EmitPack4i8()`, and `elementOffset * 4 + index` with the scalar region in `EmitUnpack4i8()`.

## Also wrong with such an operand, cause not looked at

64-bit multiply on Arc A-series; the upper half of `(ulong)x * y + z` on Arc A-series, and with 32 lanes on Battlemage.

Kernels, raw results and tools: https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check , `raw-results-lane-2026-12-29.txt` in the folder above it, and https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/tools/intel-compiler-fuzzer (`lane.py`).
