# Facts, one by one

Checked on 2026-12-24. Everything was read from output or source, not guessed.
No real Intel chip was available here.

## Compiler builds used

| Name here | Compiler version | Built with LLVM | Where it comes from |
|---|---|---|---|
| Ubuntu stock | 1.0.15468.25-2ubuntu0.1 | 14 | normal archive of Ubuntu 24.04 (`apt install intel-opencl-icd`) |
| Debian | 2.40.14-1 | 16 | Debian archive |
| Ubuntu graphics archive | 2.43.10-1~24.04 | 22 | ppa:kobuk-team/intel-graphics |
| conda | 2.43.11 | 16 | conda-forge |
| Arch | 2.44.5-1 | 22 | Arch Linux |

Intel names LLVM 17 its "Production" version (documentation/build_ubuntu.md). No LLVM 17 build was available, Intel's own archive (repositories.intel.com) refused access. Source of today's `master` was read for all three faults.

Offline tool: Intel's `ocloc` 23.43 (Ubuntu stock), 26.27 and 26.44.

## A. Rotate

Kernel: `r[i] = rotate(a[i], 32u - b[i]);`

- Intel's own dump, in-between text (Ubuntu stock, Tiger Lake): `rol (M1, 16) V0050(0,0)<1> V0046(0,0)<1;1,0> (-)V0049(0,0)<1;1,0>`. The `(-)` is there.
- Final machine code, same run: `rol (16|M0) r11.0<1>:ud r5.0<8;8,1>:ud r9.0<8;8,1>:ud`. r9 is `b[i]` straight from memory. No minus, no subtraction anywhere.
- Intel's manual ROL.md: "**Source Modifier:** false". For ADD the same manual says "arithmetic".
- Source, today's master and v2.44.6: `pattern->sources[0] = GetSource(A, true, false, ...)`, `sources[1] = GetSource(Amt, true, false, ...)`. First `true` means: modifier allowed.

| Form | Ubuntu stock | Debian | conda | Ubuntu graphics archive | Arch |
|---|---|---|---|---|---|
| rotate(x, 32 - y), rotate(x, -y) | wrong | wrong | wrong | right | right |
| rotate(-x, 7) | wrong | wrong | wrong | wrong | wrong |

Chips read: Ice Lake, Tiger Lake, Rocket Lake, Alder Lake, Meteor Lake, Arrow Lake, Arc Alchemist, Ponte Vecchio, Lunar Lake, Battlemage, Panther Lake. Skylake has no rotate instruction, so it is not hit.

Why newest builds are right for first form: LLVM 21 and newer rewrite "rotate by minus y" (`OppositeShift` in InstCombineCalls.cpp). LLVM 16, 17, 18, 19, 20 do not have it (source of each read).

Is it defined at all? OpenCL says rotate amount follows "usual shift modulo rules". So yes.

**Seen on a real chip by somebody else**: TornadoVM issue 1339 (20 Nov 2026), Intel UHD Graphics 770, compiler 1.0.16510.2: rotate of -x gives rotate of +x. They did not know why, and no report at Intel is linked there. "Rotate right by y" and real cause are not mentioned.

**Real program: XMRig** (public source, read on 2026-12-24, `src/backend/opencl/cl/kawpow/` and `src/backend/opencl/runners/tools/OclKawPow.cpp`)

- `defs.h` has `#define ROTR32(x, n) rotate((x), (uint32_t)(32-n))`. Its generator writes lines like `data = ROTR32(mix[13], mix[17] % 32);`. Same macro in kawpowminer and ProgPOW (`ProgPow.cpp`).
- Generator functions were compiled unchanged, whole program was built with `-DPROGPOW_DAG_ELEMENTS=13631477 -DGROUP_SIZE=256`. Loop is written out twice by compiler, so each rotate must appear two times.

| Program number (period) | source: right by data | source: left by data | Build, chip | machine code: `ror` | machine code: `rol` | |
|---|---|---|---|---|---|---|
| 1000000 | 1 | 2 | Ubuntu stock, Alder Lake | 0 | 6 | wrong |
| 1000000 | 1 | 2 | Ubuntu stock, Arc Alchemist | 0 | 6 | wrong |
| 1000000 | 1 | 2 | conda, Battlemage | 0 | 6 | wrong |
| 1000000 | 1 | 2 | Ubuntu graphics archive, Alder Lake | 2 | 4 | right |
| 1000001 | 2 | 1 | Ubuntu stock, Alder Lake | 0 | 6 | wrong |
| 1000001 | 2 | 1 | Debian, Arc Alchemist | 0 | 6 | wrong |
| 1000002 | 1 | 3 | Ubuntu stock, Alder Lake | 0 | 8 | wrong |
| 1000003 | 0 | 1 | Ubuntu stock, Alder Lake | 0 | 2 | right |

  No instruction with a minus and no subtraction for it anywhere in wrong ones.
- Math part of these four programs executed by my model (Battlemage, Panther Lake, 16 and 32 lanes), compared with my own calculation: first three wrong with Debian and conda, right with Ubuntu graphics archive and Arch. Fourth right everywhere.
- Not checked: whole miner on a real chip. Nobody seems to have reported wrong shares on Intel. XMRig's description names AMD only.

**Not hit**: PCG random generator of RandomCL. It writes its rotate with two shifts, compiler makes a correct `ror` of it (Ubuntu stock, Debian, conda, Ubuntu graphics archive, Arch).

## B. Byte swap

Kernel (4 lines, `check/swap.cl`):

    uint x = a[i];
    if (b[i] & 1) { x = (x << 24) | ((x << 8) & 0xff0000u) | ((x >> 8) & 0xff00u) | (x >> 24); s[i] = b[i]; }
    r[i] = x;

Machine code from Intel's own `ocloc disasm`, Ubuntu graphics archive 2.43.10, chip Alder Lake (adlp):

    mov (16|M0)    r34.3<4>:ub   r34.0<4;1,0>:ub
    mov (16|M0)    r34.0<4>:ub   r34.3<4;1,0>:ub
    mov (16|M0)    r34.2<4>:ub   r34.1<4;1,0>:ub
    mov (16|M0)    r34.1<4>:ub   r34.2<4;1,0>:ub

(`r34.3` is byte 3 of register r34; same again in r36 for lanes 16 to 31.)

In-place pattern found in machine code (16-bit and 32-bit swap, both):

| Build | Skylake | Ice Lake | Tiger Lake | Alder Lake | Meteor Lake | Arc Alchemist | Ponte Vecchio | Lunar Lake | Battlemage | Panther Lake |
|---|---|---|---|---|---|---|---|---|---|---|
| Ubuntu stock | yes | yes | yes | yes | yes | yes | yes | - | - | - |
| Debian | - | - | yes | yes | yes | yes | yes | yes | yes | yes |
| Ubuntu graphics archive | - | - | yes | yes | yes | yes | yes | yes | yes | yes |
| conda | - | - | yes | yes | yes | yes | yes | yes | yes | yes |
| Arch | - | - | yes | yes | yes | yes | yes | yes | yes | yes |

"-" means: that version does not know that chip. Same swap without `if` uses two different registers and is right (checked for four combinations).

Without any store inside `if`, only swaps of plain shifts, number used afterwards (Alder Lake with Ubuntu stock and graphics archive, Lunar Lake, Battlemage with Arch; flag different per item, and flag same for all):

| numbers swapped in that `if` | 1 | 2 | 3 | 4 | 8 | 16 |
|---|---|---|---|---|---|---|
| result | right | right | right | data lost | data lost | data lost |

Whole kernel followed by eye (Alder Lake, Ubuntu stock): load into r16, swap inside r16, store from r16. No spare copy.

Real programs, compiled for Alder Lake with Ubuntu graphics archive build, machine code searched for in-place swaps: hashcat 6.2.6 (21 modules), darktable 4.6.1, pyFAI, silx, pyopencl, ufo-filters, random123 examples (103 files, 496 kernels). No hit. My search tool does find the fault in `check/swap.cl`.

My model (Battlemage, Panther Lake, 16 and 32 lanes, four newer builds) executes it: wrong numbers for shifts, for `as_uchar4(x).s3210`, for 16-bit `as_uchar2(x).s10`. Right: 64-bit swap, swap in a simple loop, swap without `if`, `if` with nothing else inside.

Source, today's master, `emitLLVMbswap()`: comment `// swap bytes[i] with bytes[j].`, then two copies per pair straight from source to result. No check for a shared register. Comment in neighbour `emitSimdShuffle()`: "cannot write the result for the first 16 channels to `m_destionation` right away, because it may overwrite `src` values used by the last 16 channels" (spelling as in source).

## C. Broadcast

Kernel: `r[i] = a[i] ^ sub_group_broadcast(a[i], 0u);` with 64-bit numbers, 32 lanes.

    xor (16|M0)    r13.0<2>:d    r5.0<2;1,0>:d     r11.0<0;1,0>:d
    xor (16|M16)   r15.0<2>:d    r7.0<2;1,0>:d     r12.0<0;1,0>:d     <- must be r11.0 again

(Ponte Vecchio, builds Debian, Ubuntu graphics archive, Arch.) My model: wrong for Lunar Lake, Battlemage, Panther Lake with four builds, 32 lanes. With 16 lanes: right. `+` in place of `^`: right.

Source, today's master: `if (needsSplit && part > 0 && !src[i]->IsUniform())` followed by `SetSrcSubReg(i, base + 16)`, in EmitBitwiseI64Halves, EmitPackI64, EmitPackI64Not, EmitPackPair, EmitPackBfnI64. First two are proven hit, other three only have same line.

## D. Lost minus

Kernel: `check/minus.cl`. Intel's own in-between text (Arch 2.44.5, Battlemage) still has both signs, final machine code has none:

    mov (M1, 32) V0074(0,0)<1> (-)V0083(0,0)<1;1,0>              mov (32|M0)  r11.0<1>:d  r29.0<1;1,0>:w
    add (M1, 32) V0084(0,0)<1> 0x1:w (-)V0083(0,0)<1;1,0>        add (32|M0)  r19.0<1>:d  r29.0<1;1,0>:w  1:w

- No minus in machine code: Ubuntu stock on Skylake, Ice Lake, Tiger Lake, Alder Lake, Arc Alchemist; Ubuntu graphics archive on Alder Lake,
  Meteor Lake; conda on Arc Alchemist; Debian on Ponte Vecchio; Arch on Lunar Lake, Battlemage.
- With option `-nocopyprop` for last stage (`IGC_VISAOptions`) both signs are there again.
- Source, today's master, `propagateType()`: `Builder.createSrcRegRegion(NewDcl, Opnd->getRegion())`. That short form calls long form with
  `Mod_src_undef`, "no sign" (`visa/BuildIRImpl.cpp`). Same line in 2.5.6, 2.16.0, 2.28.4, 2.40.14, 2.43.10, 2.44.6.
- My model: wrong numbers for Battlemage and Panther Lake with four builds, 16 and 32 lanes. Controls right.

## E. Clustered reduction

Kernel: `check/clustered.cl`. Machine code, Ubuntu stock, Tiger Lake. `(W)` means: written in all lanes, asleep or not. r5 is `x`:

    (~f0.0) if (16|M0)
    (W)     mov (16|M0)   r11.0<1>:f    0.0:f
            mov (16|M0)   r11.0<1>:f    r5.0<8;8,1>:f
    (W)     xor (16|M0)   r5.0<1>:d     r11.0<2;2,0>:ud   r11.1<2;2,0>:ud
            endif (16|M0)

- Same `(W)` on last instruction: Ubuntu stock on Skylake, Ice Lake, Tiger Lake, Alder Lake, Arc Alchemist; Ubuntu graphics archive on Alder
  Lake, Meteor Lake; Debian on Ponte Vecchio; Arch on Lunar Lake, Battlemage. Groups of 2, 4 and 8 lanes. Groups of 16 in a subgroup of 16: right.
- My model: wrong for Battlemage and Panther Lake with four builds. Without `if`: right.
- Source: `m_encoder->SetNoMask()` before `GenericAlu(op, dst, src, src)` in `ReductionClusteredExpandHelper()`; same in 2.5.6 to 2.44.6 and master.
- OpenCL text: `OpenCL_C.adoc`, "Built-in Sub-Group Clustered Reduction Functions".

## F. Red and blue

Kernel: `check/redblue.cl`. Two machine code lines above are from Arch 2.44.5, Battlemage. Same shape: Ubuntu graphics archive on Alder Lake and Meteor Lake
(`r34.0 <- r34.2`, `r34.2 <- r34.0`), Arch on Arc Alchemist and Ponte Vecchio. Ubuntu 24.04's stock package copies into a spare register first.

- My model, `.zyxw .wxyz .yxwz` and bytes from two numbers mixed: wrong with 2.40.14, 2.43.10, 2.44.5, for 16 and 32 lanes. Same without `if`: right.
- Function `EmitRepack4i8` is in 2.16.0, not in 2.10.8.
- Whether it strikes depends on public compiler kit (LLVM) inside: conda's 2.43.11 (LLVM 16) is right for `.zyxw`, wrong for bytes of two numbers mixed.

## G. Halves

Kernels: `check/halves.cl`, `check/refill.cl`.

- `halves`: in-place xor in machine code with Debian 2.40.14, Ubuntu graphics archive 2.43.10, Arch 2.44.5 on Battlemage, Debian on Ponte Vecchio. conda: right here.
- `refill`: Arch 2.44.5 on Ponte Vecchio, Battlemage, Panther Lake: `mov r11.0<2>:ud r25` then `mov r11.1<2>:ud r11.0<2;1,0>:ud`. 2.43.10 and older: right.
- My model: wrong in all those cases, controls right. Also `~` of swapped halves, and `and`/`or`/three inputs.
- Source: functions absent in 2.32.7, present in 2.34.4. `EmitPackPair` absent in 2.43.11, present in 2.44.5. All in today's master.

## H. Sign of a byte product

Kernel: `check/bytesign.cl`. `mul (16|M0) (lt)f0.0 r25.0<1>:w r18.0<4;1,0>:b 3:w`, then `mov r3.0<1>:b r25.0<2;1,0>:b`.

- Same in machine code: Ubuntu 24.04 stock on Skylake, Ice Lake, Tiger Lake, Alder Lake, Arc Alchemist; Ubuntu graphics archive on Tiger Lake, Alder Lake,
  Meteor Lake, Arc Alchemist; my build of today's master on Arc Alchemist. Not on Ponte Vecchio, Battlemage, Panther Lake: there a separate instruction asks
  8-bit number (HWConformity does it differently there).
- My model for Arc A-series: tests K1, K2 wrong with six builds, right with repair. Same with 16-bit numbers: right.
- Source: question is attached in `foldCmpToCondMod()` (`visa/Optimizer.cpp`), 8 bits become 16 in `HWConformity::fixDstAlignment()`, comment there: "Byte can
  not be used as dstination of INT*INT".
- Rule for newer chips: `G4_INST::canSupportCondMod()`, `getPlatform() > Xe3`: "This results in undefined Overflow and Sign flags. Therefore, conditional
  modifiers and saturation (.sat) cannot be used in this case."

## I. Dot product

Kernel: `check/dot.cl`. `dp4a (16|M0) r26.0<1>:d 0:w r21.0<1;0>:d r24.0<2>:uw`.

- Seen: Ubuntu 24.04 stock on Alder Lake, Arc Alchemist; Ubuntu graphics archive on Meteor Lake; my build of today's master on Arc Alchemist. Also `:ub` and `:w`.
- Documentation: "Each source's 32-bit channel value is treated as four element vector of 8-bit integer values", "Supported Types: D,UD".
- Source: `canPropagateTo()` in `visa/G4_IR.cpp` has special rules for many instructions, none for `dp4a`.
- I checked all other bit instructions (bfe, bfrev, fbh, fbl, lzd, mach, bfi) for same thing: none of them is written with a wrong type.

## Known already? (searched on 2026-12-24)

- D and E: Intel's issue list searched for clustered, propagateType, negate, minus, "source modifier", short wrong result, inactive lanes, copy
  propagation, subgroup reduce wrong. Nothing about them.

- Intel's issue list searched for: rotate, rol, rotr, bswap, byteswap, endian, as_uchar4, swap, DeSSA, broadcast, xor, SIMD32 wrong, EmitBitwiseI64Halves. No entry about any of three faults. List of compute-runtime searched for bswap, endian, rotate: none.
- Nearest: issue 414 (closed July 2026) was about 64-bit byte swap with 16 lanes, another fault. Issue 451 (open) is about shuffle.
- Dropped because known: crash on `mul_hi` of a widened number (issue 496), wrong `mul_hi` of 16-bit numbers (already repaired in today's source), dot product with a constant in last place (repaired in 2.44.1).

## Not done

- Not run on a real Intel chip. `check/` does exactly that.
- Draft repairs were compiled and tested on 24 December (LLVM 17, today's master), all together. Each also applies alone.
- How many real programs are hit is unknown. One family is known for rotate, none for others.
- Windows driver not tested. It uses same compiler source, but I have no copy.

## A (rotate): primary evidence trail (deep check, 2026-12-24)

Independent confirmation on **real Intel silicon**, found by another team by fuzzing (not a model):

- **TornadoVM issue #1339** (github.com/beehive-lab/TornadoVM/issues/1339), author Michail Papadimitriou (`mikepapadim`), 20 Nov 2026, OPEN. Intel UHD Graphics 770, IGC 1.0.16510.2, driver 24.13.29138.7. A standalone OpenCL kernel rotating a negated value, `rotate((uint)(0u - x), ...)` and a hand-written rotate, gives the rotate of `+x`. Example: x=127, n=6 → UHD prints `-67108863`, a correct GPU (RTX 4090) prints `134217726`. Every spelling of negation fails (`0-x`, `~x+1`, `x*-1`); `5-x` and `x*3` are right. OpenCL built-in `rotate()` is wrong too. Workaround: put the rotate in a `noinline` helper. This is bug A exactly.
- **TornadoVM PR #1338**, same author. On the same UHD 770: `rotate(5, abs(a))` is lowered as `rotate(5, a)` (`Integer.rotateLeft(5, abs(-29))` gives 40 instead of 0xA0000000); and abs is treated as always non-negative. Their fix spells Java `abs` as `max(x, -x)`. Their fuzzing on UHD 770 (seeds 100001–101000): develop 389 pass / 16 wrong; with the abs workaround 400 pass / 5 wrong, and the 5 that remain are the rotate-of-negation of #1339.

What Intel has and has not fixed, from their own git (deepened clone of intel/intel-graphics-compiler, master up to 7f64d48):

- Commit **`dcb92cc` "Limit usage of `abs` srcMod"** (Elvin Wang, Intel, 25 Nov 2026) adds `canFoldIntAbsAsModifier()` and abs-int-min legalization. It limits folding **abs** as a source modifier in general ALU — the #1338 abs case. It does **not** touch the rotate matcher (no funnel/rotate lines in the diff). Measured side effect: because abs is no longer folded onto a rotate, `rotate(abs(x), k)` becomes correct on current master. The negate path has no such gate, so `rotate(-x, k)` is unaffected by it.
- The rotate matcher `MatchFunnelShiftRotate()` still calls `GetSource(A, true, ...)` and `GetSource(Amt, true, ...)` (allow source modifier) in current master. Searched 401 commits of history: those two lines were never changed.
- Built from current master (`f690610`, after `dcb92cc`) and run through an EU model on Battlemage and Panther Lake: `rotate(-x, k)` (32 and 64 bit), `rotate(x, 32 - y)`, and `rotate(x, -y)` give wrong answers; `rotate(abs(x), k)` and plain `rotate(x, y)` are correct. Older packages 2.43.10, 2.43.11 and 2.44.5 get `rotate(abs(x), k)` wrong as well, which pins dcb92cc (it postdates 2.44.5) as what fixed the abs form. Applying `draft-fix/DRAFT-rotate.patch` (source modifier `true`→`false`) makes every rotate form correct and keeps the controls correct. The negate case survives on current master.

Status: the rotate-of-negate case is present in today's source, confirmed on real hardware by a third party, and **not reported to intel/intel-graphics-compiler** (TornadoVM filed only on their own tracker). Reporting the compiler-side root cause and fix (`draft-fix/DRAFT-rotate.patch`) to Intel, citing TornadoVM #1339 as the hardware reproducer, would be novel.

### Crawl ledger (sources actually opened)
1. TornadoVM #1339 (issue body + state) — primary, hardware reproducer, OPEN 20 Nov 2026.
2. TornadoVM #1338 (PR body) — primary, rotate-by-abs + abs-always-nonneg on UHD 770, OPEN.
3. TornadoVM #1337 (PR body) — NVIDIA ptxas NaN fold; not Intel; listed to rule out.
4. intel/intel-graphics-compiler git, commit `dcb92cc` diff — primary, abs srcMod limit; its gate fixes rotate-of-abs as a side effect but not rotate-of-negate, and does not touch the rotate matcher.
5. intel/intel-graphics-compiler master `PatternMatchPass.cpp` lines 5373–5374 + 401-commit `git log -S` — primary, rotate modifier unchanged.
6. Local build of master: rotate miscompiles; `max(abs(x),2u)` builds (the earlier "crash" was an ill-typed `max(uint,int)` in a test kernel, not a compiler bug).
