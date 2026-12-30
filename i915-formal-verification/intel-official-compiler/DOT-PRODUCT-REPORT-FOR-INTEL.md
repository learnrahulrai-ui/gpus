How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: dp4a gets a :uw source: the widening mov of a packed 4x8 operand is propagated into it

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
kernel void k(global const uint *a, global const ushort *b, global int *r) {
   size_t i = get_global_id(0);
   r[i] = dot_4x8packed_ss_int(a[i], b[i]);
}
```

a = 0x00000201 (bytes 1, 2), b = 0x03FF (bytes -1, 3): 1 * -1 + 2 * 3 = **5**.

Arc A-series, IGC 2.44.5:

```
load.ugm.d16u32.a32 (16|M0)  r24:2  ...
dp4a (16|M0)  r26.0<1>:d  0:w  r21.0<1;0>:d  r24.0<2>:uw
```

`documentation/visa/instructions/DP4A.md` lists "Supported Types: D,UD" for the sources. The operand is four packed bytes, and D or UD says how the bytes are extended. A `:uw` operand has neither four bytes nor that information. We do not know what the hardware does with it. Our model reads the bytes as unsigned and gets **261**.

## Versions

2.40.14, 2.43.10, 2.43.11, 2.44.5 and master f690610. On Tiger Lake to Arrow Lake and Arc A-series for a 16-bit value from memory. On Lunar Lake, Battlemage and Panther Lake only for a value which is already in a register, for example half of a 32-bit value: `dp4a (16|M0) r8.0<1>:d acc2.0<1;0>:d r25.0<1;0>:d r6.0<2>:uw`.

## Cause

`G4_INST::canPropagateTo()` in `visa/G4_IR.cpp` lets the source of a widening `mov` replace the operand. That is right for an operand which is a number, because the instruction extends it. An operand of `dp4a` is not a number.

## Possible fix

Do not propagate into src1 or src2 of `dp4a` when the type size changes. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-dot-product-input.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/dot.cl . Tests D1 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
