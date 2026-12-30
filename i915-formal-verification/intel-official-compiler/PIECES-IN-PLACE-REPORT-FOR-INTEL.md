How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: Red/blue swap and 64-bit halves are mixed up inside an if or a loop: Repack4i8, Pack4i8 and PackI64 write in place

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
if (flag[i] & 1) px = as_uint(as_uchar4(px).zyxw), count[i] = 1;           // swap red and blue
if (c[i] & 1)    x = as_ulong(as_uint2(x).yx ^ as_uint2(key[i])), t[i] = 1;   // swap 32-bit halves, then xor
for (uint k = 0; k < n[i]; k++) x = (x << 32) | b[i + k];                  // take in 32 new bits
```

| | input | right | IGC 2.44.5 |
|---|---|---|---|
| red/blue | px = 0xFF112233 | 0xFF332211 | 0xFF**11**2211, one colour is lost |
| halves | x = 0x1111111122222222, key = 0x000000010F0F0F0F | 0x222222231E1E1E1E | 0x**1E1E1E1F**1E1E1E1E |
| new bits | x = 0x1111111122222222, b = 0x33333333 | 0x2222222233333333 | 0x**33333333**33333333 |

Battlemage, 2.44.5:

```
mov (32|M0)  r11.0<4>:ub  r11.2<4;1,0>:ub
mov (32|M0)  r11.2<4>:ub  r11.0<4;1,0>:ub                       <- byte 0 was just overwritten

xor (16|M0)  r11.0<2>:d   r11.1<2;1,0>:d   r25.0<1;1,0>:d
xor (16|M0)  r11.1<2>:d   r11.0<2;1,0>:d   r27.0<1;1,0>:d       <- dword 0 was just overwritten

mov (16|M0)  r11.0<2>:ud  r25.0<1;1,0>:ud
mov (16|M0)  r11.1<2>:ud  r11.0<2;1,0>:ud                       <- dword 0 was just overwritten
```

## Versions (16 and 32 lanes)

| | 2.40.14 | 2.43.10 | 2.43.11 (LLVM 16) | 2.44.5 | master f690610 (LLVM 17) |
|---|---|---|---|---|---|
| red/blue swap, Battlemage, Panther Lake, Arc A-series | wrong | wrong | right | wrong | right |
| bytes of two values mixed, 300 random choices of 4 bytes | 107 wrong | 107 wrong | 39 wrong | 107 wrong | 39 wrong |
| halves, Battlemage and Panther Lake | wrong | wrong | right | wrong | right |
| new bits in a loop, Battlemage and Panther Lake | right | right | right | wrong | wrong |

"Right" only means that another path was taken for this kernel. The functions are the same in 17a09073. A kernel of the second row which is wrong in every column, p are the bytes of x: `if (c) { x = as_uint((uchar4)(q.x, p.w, q.y, p.z)); s[i] = 1; }`.

## Cause

One LLVM instruction reads all its inputs before it writes, so its input and result may share a register. `EmitRepack4i8()`, `EmitPack4i8()`, `EmitPackI64()`, `EmitPackI64Not()`, `EmitPackBfnI64()` and `EmitPackPair()` expand it into several instructions and write the result piece by piece, while later pieces still read the shared register. `emitLLVMbswap()` has the same problem, that is a separate report.

## Possible fix

If a source shares its base variable with the result, read it from a copy. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-pieces-in-place.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/redblue.cl . Tests P1, H1, H2 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU. More kernels in the same folder: halves.cl, refill.cl.
