How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: rotate() silently drops a minus or an absolute value on its inputs (source modifier on rol/ror)

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run it on Intel hardware; what the evidence is, is listed below.

No hardware is needed to see it: with IGC 2.44.5, `rotate(0u - x, 7u)` and `rotate(x, 7u)` compile to the same instructions for bmg, dg2 and ptl. For `x = 1` they have to give 4294967295 and 128, so at least one of the two kernels is wrong.

## Problem

`MatchFunnelShiftRotate()` lets `-x` and `abs(x)` fold into a source modifier of `rol` / `ror`. These instructions have no source modifiers: IGC's own pages `documentation/visa/instructions/ROL.md` and `ROR.md` say `Source Modifier: false`. The modifier is still there in the vISA text and gone in the machine code, so the program gets the rotate of `x`.

`rotate((uint)(0u - x), 7u)`, IGC built from master `f690610`, Battlemage:

    vISA text      rol (M1, 32)  V0069(0,0)<1>  (-)V0068(0,0)<1;1,0>  0x7:d
    machine code   rol (32|M0)   r14.0<1>:ud    r12.0<1;1,0>:ud       0x7:uw

Nothing else in the kernel negates `r12`. Almost every input gives a wrong result, not only corner values.

## Reproducer

```c
__kernel void k(__global const uint *a, __global uint *r) {
    uint x = a[get_global_id(0)];
    r[get_global_id(0)] = rotate((uint)(0u - x), 7u);
}
```

| `x` | right | IGC |
|---|---|---|
| `0x1` | `0xffffffff` | `0x80` |
| `0x5` | `0xfffffdff` | `0x280` |
| `0x12345678` | `0xe5d4c476` | `0x1a2b3c09` |

## Which forms, which builds

Checked for Battlemage, Panther Lake and Arc A-series, 16 and 32 lanes. All three chips agree, except where noted.

| Form | 2.43.11, LLVM 16 | 2.43.10, LLVM 22 | 2.44.5, LLVM 22 | master `f690610`, LLVM 17 | master + patch below |
|---|---|---|---|---|---|
| `rotate(-x, k)`, 16 and 32 bit | wrong | wrong | wrong | wrong | right |
| `rotate(-x, k)`, 64 bit (Arc A-series: always right) | wrong | wrong | wrong | wrong | right |
| `rotate(x, 32 - y)`, `rotate(x, -y)` | wrong | right | right | wrong | right |
| `int v`: `rotate(v < 0 ? -v : v, k)`, and rotate by it | wrong | wrong | wrong | wrong | right |
| `rotate(abs(x), k)`, `rotate(x, abs(y))` | wrong | wrong | wrong | right | right |
| `rotate(abs(x \| 1), k)` | wrong | wrong | wrong | wrong | right |
| `rotate(x, y)` (control) | right | right | right | right | right |

- `rotate(x, 32 - y)` is the usual way to write "rotate right by y". LLVM 21 and newer rewrite it before IGC sees it, which hides the fault. LLVM 17 does not, and `documentation/build_ubuntu.md` lists LLVM 17 as the production version.
- Commit `dcb92cc` ("Limit usage of `abs` srcMod", committed 16 December, not in 2.44.5) closes only a part of this. It stops folding `abs` where `INT_MIN` would matter, and that also makes `rotate(abs(x), k)` right. `canFoldIntAbsAsModifier()` still returns true when `INT_MIN` cannot occur: for `v < 0 ? -v : v` on a signed number, and when a low bit is known to be set. For a rotate the question is not `INT_MIN`; the instruction has no place for any modifier. Negation is not touched by that commit.

## Cause and fix

`IGC/Compiler/CISACodeGen/PatternMatchPass.cpp`, `MatchFunnelShiftRotate()`. The second argument of `GetSource()` means "a source modifier is allowed":

```diff
-  pattern->sources[0] = GetSource(A, true, false, IsSourceOfSample(&I));
-  pattern->sources[1] = GetSource(Amt, true, false, IsSourceOfSample(&I));
+  // rol / ror do not support source modifiers.
+  pattern->sources[0] = GetSource(A, false, false, IsSourceOfSample(&I));
+  pattern->sources[1] = GetSource(Amt, false, false, IsSourceOfSample(&I));
```

`MatchDp4a()` in the same file already passes `false`, and `DP4A.md` also says `Source Modifier: false`. We went through all 44 call sites (in 28 matchers of this file) which can hand a modifier to an instruction, and looked up each target instruction in the vISA documentation. `rol` and `ror` are the only targets whose page does not allow one.

## Evidence

- Machine code and vISA text, read for every build in the table.
- Results: the generated machine code was run in a software model of the EU (https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/tools/gpu-core-model) and compared with the same calculation on the CPU.
- The patch was built and tested alone: master with only the lines above changed. All rotate forms become right on all three chips. The other 27 tests of our check program give the same result as before, so nothing else moves. It also applies to master `17a09073` (29 December).
- Real hardware, by a third party: TornadoVM issue [#1339](https://github.com/beehive-lab/TornadoVM/issues/1339), Intel UHD 770, IGC 1.0.16510.2. For `x = 127`, `n = 6` both columns of their program should print `134217726`, the rotate of -127 to the right by 6. The chip printed `-67108863` and `8128`. `-67108863` is the rotate of +127: the minus of the value is lost. `8128` is 127 rotated to the *left* by 6: there the minus in `(32 - n) & 31` is lost too. Their second pair (`x = 1`, `n = 1`: `-2147483648` and `2`) fits the same explanation. In their pull request [#1338](https://github.com/beehive-lab/TornadoVM/pull/1338), `rotateLeft(5, abs(-29))` gave `40`, which is the rotate by -29.
- The same program, rebuilt on 31 December from the description in issue #1339 (`tools/real-programs/tornadovm-1339.cl`) and run in the software model, prints the same wrong numbers as their UHD 770 with 2.40.14, 2.43.11 and master `f690610` (LLVM 17): `-67108863 8128` for `127, 6` and `-2147483648 2` for `1, 1`. With 2.43.10 and 2.44.5 (LLVM 22) it prints `-67108863 -67108863` and `-2147483648 -2147483648`, still wrong. With the patch: `134217726 134217726` and `-1 -1`, right. Checked for dg2 and bmg; the machine code for adl-s, the chip with the UHD 770, has the same rotates without any negation.

## Not done

- Not run on Intel hardware by us, and not on Windows.
- No lit test is included. A check that no `rol` / `ror` in the vISA text carries a modifier would catch all rows above.
- We searched IGC's issue list on 25 December 2026 for rotate, rol, negation, "source modifier" and miscompile and found no entry about this. #211 (2021, closed) is a different rotate fault.
