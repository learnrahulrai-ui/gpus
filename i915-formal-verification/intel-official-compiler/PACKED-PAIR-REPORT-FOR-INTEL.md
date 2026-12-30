How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: MatchPackPair ignores the extract mask: wrong 64-bit values from read_imageui().zw and from as_ulong2(v).s1 (Xe2/Xe3, regression in 2.44)

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it (second kernel).

## Problem

```c
__attribute__((intel_reqd_sub_group_size(16)))
kernel void picture64(read_only image2d_t im, global const ulong *a, global ulong *r) {
   int i = get_global_id(0);
   uint4 p = read_imageui(im, (int2)(i, 0));
   ulong v = ((ulong)p.z << 32) | p.w;          // a 64-bit value stored in .zw
   r[i] = v + a[i];                             // v does not depend on the image at all
}

__attribute__((intel_reqd_sub_group_size(16)))
kernel void vector64(global const uint4 *a, global ulong *r) {
   int i = get_global_id(0);
   uint4 v = a[i];
   r[i] = as_ulong2(v.xzyw).s1 + 1;             // element 0 is used instead of element 1
}
```

IGC 2.44.5 (2.44.0 to 2.44.6 have the same code), `ocloc compile -file k.cl -device bmg -options "-cl-std=CL3.0"` with `IGC_ShaderDumpEnable=1`.

picture64: the read returns z and w in r8 and r9. The code takes r11 and r10, before the read, and nothing ever writes them:

```
mov (16|M0)        r11.0<2>:ud  r11.0<1;1,0>:ud
mov (16|M0)        r11.1<2>:ud  r10.0<1;1,0>:ud
send.smpl (16|M0)  r8   r4  r7:1  a0.0  0x022BA0FC                 <- response length 2: r8, r9
add (16|M0)        r20.0<1>:q   r11.0<1;1,0>:q  r18.0<1;1,0>:q
```

vector64: V0057 has room for one 64-bit element. Two are written, and the one that is read is element 0:

```
.decl V0057 v_type=G type=q num_elts=16
.decl V0058 v_type=G type=ud num_elts=32 alias=<V0057, 0>
mov (M1, 16) V0058(0,0)<2> V0059(0,0)<1;1,0>
mov (M1, 16) V0058(0,1)<2> V0059(1,0)<1;1,0>
mov (M1, 16) V0058(2,0)<2> V0059(1,0)<1;1,0>      <- outside of V0057
mov (M1, 16) V0058(2,1)<2> V0059(3,0)<1;1,0>      <- outside of V0057, clobbers what is allocated behind it
add (M1, 16) V0060(0,0)<1> V0057(0,0)<1;1,0> 0x1:q
```

What is clobbered can be an address. In this kernel it is the address of the store, so the result goes to a garbage address (2.44.5; master generates other IR for it):

```c
kernel void block64(global const uint16 *a, global uint16 *r) {
   uint i = get_global_id(0);
   uint16 block = a[i];
   uint *w = (uint *)&block;  ulong *q = (ulong *)&block;
   w[1] = i;
   q[0] = q[1] + 1;
   r[i] = block;
}
```

## How wide

Battlemage and Panther Lake, 16 and 32 lanes, IGC 2.44.5 and a build of master f690610:

| | wrong with 2.44.5 and master | with 2.40.14, 2.43.10, 2.43.11 |
|---|---|---|
| `as_ulong2(v.ORDER).sK + 1`, all 256 orders of xyzw, K = 0, 1 | 96 of 512 | 0 |
| `as_ulong(p.AB) + 1`, p from `read_imageui` without a sampler, all 16 pairs AB | 7 of 16: xw yw zz wx wy wz ww | 0 (2.43.10, 2.43.11) |

`((ulong)p.z << 32) | p.w` is wrong when it is used in an add, a right shift, as a pointer, in `atom_max`, in a conversion to float or in `sub_group_reduce_add`. We saw no wrong code when it is only compared, stored or multiplied by a constant. Platforms with 32-byte GRFs do not take this path.

## Cause

`3ffd3ee2` "Pack i32 pairs into i64 in place in PatternMatch" (29 October 2026). It is in 2.44.0 and not in 2.43.11. `MatchPackPair()` and `EmitPackPair()` are the same in 2.44.6 and in master 17a09073 (29 December 2026).

`GetNbVectorElementAndMask()` gives a vector whose users are all constant-index extracts only as much room as these extracts need, and stores the mask in `extractMasks`. `emitVectorBitCast()` looks at that mask for its result and calls `AdjustExtractIndex()` for its source. The new path does neither:

- `EmitPackPair()` writes all `numHalves` halves at their full position. A `<m x i64>` bitcast with m > 1 whose elements are not all used has no room for them.
- `getElementSource()` in `MatchPackPair()` sets `SIMDOffset = idx`. If the vector is the result of `ldptr`, only the used channels are returned, packed.

## Possible fix (not built, not tested)

In `EmitPackPair()`: take an `ExtractMaskWrapper` for the bitcast, skip halves of elements which are not set, and use `AdjustExtractIndex()` for the destination element and for the row of a source vector which is read in place. The mask does not exist yet when the pattern is matched, so this belongs in the emitter. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-packed-pair.patch

An assert would have caught both sides: every region of a vISA operand has to end inside of its declared variable. A small script which checks this on `.visaasm` dumps (`oob.py`) found all cases above.

Kernels, raw results and tools: https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check (`pair-*.cl`), `raw-results-pair-2026-12-30.txt` in the folder above it, and https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/tools/intel-compiler-fuzzer .
