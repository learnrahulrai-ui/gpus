How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: Sign and zero of an 8-bit product are taken from the 16-bit product (char y = x * 3; y / 4)

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
char x = a[i];
char y = x * 3;
r[i] = y / 4;
```

x = 50: the product is 150, as a `char` that is -106, and -106 / 4 = **-26**. IGC 2.44.5 for Arc A-series gives **-27**. The code rounds as if y were positive. In the same way `uchar p = x * y; if (p == 0)` misses products like 256.

```
vISA      mul (M1, 16)     V0072(0,0)<1>  V0069(0,0)<1;1,0>  0x3:b
          cmp.lt (M1, 16)  P1  V0072(0,0)<1;1,0>  0x0:b

final     mul (16|M0)  (lt)f0.0  r25.0<1>:w  r18.0<4;1,0>:b  3:w       <- asks the sign of 150
          mov (16|M0)            r3.0<1>:b   r25.0<2;1,0>:b            <- only now it becomes -106
  (f0.0)  add (16|M0)            r26.0<2>:b  r3.0<1;1,0>:b   3:w
```

## Versions

Wrong with 2.40.14, 2.43.10, 2.43.11, 2.44.5 and master f690610 on Arc A-series, 16 and 32 lanes. The same code is generated for the older platforms with 32-byte GRFs, Skylake to Meteor Lake, also by 1.0.15468. Right on platforms with 64-byte GRFs.

## Cause

1. The compare is folded into the `mul` as a conditional modifier. `G4_INST::canSupportCondMod()` allows it. At this point the destination is a byte, so it is right.
2. `HWConformity::fixDstAlignment()` changes the byte destination to a word and adds a `mov`. The modifier stays on the `mul` and now tests the word.

For platforms after Xe3 `canSupportCondMod()` has a check on destination and source sizes which prevents this.

## Possible fix

No conditional modifier on a `mul` with a byte destination. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-byte-product-sign.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/bytesign.cl . Tests K1, K2 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
