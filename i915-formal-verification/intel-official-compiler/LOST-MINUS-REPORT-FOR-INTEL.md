How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: Both minus signs disappear in v = -q; s = 1 - q: propagateType() drops source modifiers

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
int v = a[i];
if (c[i] & 1) {
   short q = (short)v;
   v = -q;
   s[i] = 1 - q;
}
r[i] = v;
```

For v = 100: r should be -100, IGC 2.44.5 gives **100**. s should be -99, IGC gives **101**.

The minus is in the vISA text and gone in the machine code (Battlemage):

```
vISA      mov (M1, 32)  V0074(0,0)<1>  (-)V0083(0,0)<1;1,0>
          add (M1, 32)  V0084(0,0)<1>  0x1:w  (-)V0083(0,0)<1;1,0>

final     mov (32|M0)   r29.0<1>:w   r11.0<2;1,0>:w
          add (32|M0)   r19.0<1>:d   r29.0<1;1,0>:w  1:w          <- 1 + q
          mov (32|M0)   r11.0<1>:d   r29.0<1;1,0>:w               <- q
```

It needs a sign-extended 16-bit value which is used at least twice with a minus, and whose original is overwritten in between, here because `v` keeps its register. `y - q` is wrong as well.

## Versions

Wrong with 2.40.14, 2.43.10, 2.43.11, 2.44.5 and a build of master f690610, on Battlemage, Panther Lake and Arc A-series, with 16 and 32 lanes. Also wrong with 1.0.15468 on Tiger Lake and Alder Lake. This is in vISA, so it does not depend on OpenCL.

## Cause

`propagateType()` in `visa/Optimizer.cpp`, called from `localCopyPropagation()`. When a widening `mov` cannot be propagated, it narrows the type of the temporary and rebuilds every use:

```cpp
auto Opnd = Use->getOperand(OpndNum)->asSrcRegRegion();
auto NewOpnd = Builder.createSrcRegRegion(NewDcl, Opnd->getRegion());
Use->setSrc(NewOpnd, OpndNum - 1);
```

The new operand has the region of the old one, but not its modifier.

## Possible fix

Return false when a use has a modifier. Keeping the modifier would work too where the narrower type cannot overflow. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-lost-minus.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/minus.cl . Tests M1, M2 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
