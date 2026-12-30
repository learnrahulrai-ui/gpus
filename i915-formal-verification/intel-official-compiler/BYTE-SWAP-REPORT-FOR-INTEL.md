How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: Byte swap inside an if destroys data: emitLLVMbswap() swaps in place (hashcat misses passwords)

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
kernel void k(global const uint *a, global const uint *b, global uint *r, global uint *s) {
   size_t i = get_global_id(0);
   uint x = a[i];
   if (b[i] & 1) {
      x = (x << 24) | ((x << 8) & 0xff0000u) | ((x >> 8) & 0xff00u) | (x >> 24);
      s[i] = b[i];
   }
   r[i] = x;
}
```

| x | right | IGC 2.44.5 |
|---|---|---|
| 0xAABBCCDD | 0xDDCCBBAA | 0xDDCC**CCDD** |
| 0x12345678 | 0x78563412 | 0x7856**5678** |

Half of the value is lost, for every x whose bytes are not a palindrome. Battlemage, 2.44.5:

```
mov (32|M0)  r11.3<4>:ub  r11.0<4;1,0>:ub
mov (32|M0)  r11.0<4>:ub  r11.3<4;1,0>:ub      <- old byte 3 is already gone
mov (32|M0)  r11.2<4>:ub  r11.1<4;1,0>:ub
mov (32|M0)  r11.1<4>:ub  r11.2<4;1,0>:ub      <- old byte 2 is already gone
```

`as_uint(as_uchar4(x).s3210)` gives the same code. 16-bit values are wrong too, 64-bit values are right.

## A real program is hit

hashcat 6.2.6, unchanged `m00000_a0-optimized.cl` (MD5) and `m01000` (NTLM), rule `r` (word backwards). Its `reverse_block` does eight of these swaps. We asked for 32 passwords, each word was in the word list:

| | without a rule | rule `r` |
|---|---|---|
| MD5, 2.40.14, 2.43.10, 2.43.11, 2.44.5, master f690610 | 32 of 32 found | **17 of 32** |
| NTLM, 2.43.10, 2.44.5 | 32 of 32 | **21 of 32** |
| both, with the fix below | 32 of 32 | 32 of 32 |

hashcat prints no error. It ends with "Exhausted", as if the word were not in the list. (Arc A-series, software model. The destroyed block is also in the machine code for Tiger Lake, Alder Lake and Battlemage.)

On a chip, this shows it in a minute:

    printf yrettabesrohtcerroc | md5sum | cut -d' ' -f1 > hash.txt
    echo correcthorsebattery > words.txt; echo r > rule.txt
    hashcat -m 0 -a 0 -O -D 2 --potfile-disable hash.txt words.txt -r rule.txt      # "Exhausted" instead of "Cracked"

## Versions

Wrong with 2.40.14, 2.43.10, 2.43.11, 2.44.5 and a build of master f690610, on Battlemage, Panther Lake and Arc A-series, with 16 and 32 lanes. Also wrong with 1.0.15468, the package of Ubuntu 24.04. Without the `if` the result is right.

## Cause

Two assumptions which are each right alone:

- Register sharing: an instruction reads its sources before it writes its result. `x` and its swapped value may share a register, because the old `x` is not needed any more.
- `EmitPass::emitLLVMbswap()`: source and result are different registers. It expands the one `bswap` into four moves.

The shuffle code in the same file knows the trap: it does not write its destination right away, "because it may overwrite `src` values".

## Possible fix

If source and result share their base variable, copy the source first (one move). Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-byte-swap.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/swap.cl . Tests S1 to S4 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
