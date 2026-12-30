How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: 64-bit and/or/xor with sub_group_broadcast in SIMD32: lanes 16 to 31 use the value of lane 16

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
__attribute__((intel_reqd_sub_group_size(32)))
kernel void k(global const ulong *a, global ulong *r) {
   size_t i = get_global_id(0);
   r[i] = a[i] ^ sub_group_broadcast(a[i], 0u);
}
```

a is 5 in lane 0, 100 in lane 16, 200 in lane 17. Lane 17 should get 200 ^ 5 = **205**. IGC 2.44.5 gives 200 ^ 100 = **172**. Lanes 0 to 15 are right.

Battlemage:

```
mov (16|M0)   r21.0<1>:d  r17.1<2;1,0>:d
mov (16|M16)  r22.0<1>:d  r19.1<2;1,0>:d
xor (16|M0)   r7.0<1>:d   r17.1<2;1,0>:d  r21.0<0;1,0>:d         <- lane 0
xor (16|M16)  r8.0<1>:d   r19.1<2;1,0>:d  r22.0<0;1,0>:d         <- lane 16, should be r21.0
```

## Versions

Battlemage and Panther Lake with 32 lanes, 2.40.14, 2.43.10, 2.43.11, 2.44.5. Right with 16 lanes and on platforms with 32-byte GRFs. The code is the same in master 17a09073. We could not link this kernel with our own build of master.

## Cause

`EmitBitwiseI64Halves()`, `EmitPackI64()`, `EmitPackI64Not()`, `EmitPackPair()` and `EmitPackBfnI64()` split into two SIMD16 instructions. For the second one they move the source on by 16 lanes, unless `src->IsUniform()`. A broadcast which was folded into the operand is not a uniform variable. It is a normal variable read with region `<0;1,0>`, and must not be moved.

## Possible fix

Do not move the source when its region is `<0;1,0>`. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-broadcast.patch . It compiles and applies to 17a09073. We could not run a test with it, because our build of master cannot link `sub_group_broadcast`.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/broadcast.cl . Tests B1, B2 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
