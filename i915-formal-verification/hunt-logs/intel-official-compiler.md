# Hunt log: Intel's official graphics compiler (IGC)

Used by Windows drivers, OpenCL, oneAPI, AI frameworks. Version here: 2.43.11 (package of 2026-11-23), driven by Intel's
offline tool ocloc 26.27. No Intel chip here: machine code is executed in my own model of an Intel execution unit.

## 2026-12-24 05:22 UTC start
- Newest package 2.44.6 (2026-12-22) is broken by its packager (library without its entry point), so 2.43.11 is used.
- Compiler builds a small kernel for Tiger Lake, Arc Alchemist, Battlemage, Lunar Lake, Panther Lake. Machine code read: close to what my model knows.
- Next: random kernel generator with its own right-answer calculator, loader for Intel's binary format.

## 2026-12-24 05:35 UTC chain works, first real faults
- Switched to newest complete package: compiler 2.44.5 (December 2026) with offline tool 26.44, from Arch Linux.
- First 800 random kernels for Battlemage: all but a handful give right answer in my model. So chain (generator, Intel's compiler, loader, model) is sound.
- Automatic shrinker written. First small kernels, read by hand in machine code:
  1. rotate(-x) on 16-bit numbers: minus sign is gone in machine code. Result is rotate(x).
  2. add_sat(x, x) on 64-bit signed numbers: guard "x > 0" was dropped. Every negative x gives smallest number instead of 2x.
- Seen and already repaired by Intel in this version: dot product instruction with a constant in last place (was in 2.43.11).
- Generator tightened: signed overflow inside mad_hi, mul24, mad24 is outside of language rules, not used any more.

## 2026-12-24 05:42 UTC big one: rotate goes in wrong direction
- rotate(x, 32 - y) and rotate(x, -y), usual way to write "rotate right by y", loses its minus sign: numbers get rotated left by y.
  Shown in Intel's own dump: in-between text has "rol ... (-)V60", final machine code has "rol ... r12" without minus.
  Compiler build 2.43.11 (LLVM 16). Build 2.44.5 (LLVM 22) is right here, because newer LLVM rewrites this form before.
- rotate(-x, k), rotate(abs(x), k), rotate(x, abs(y)): wrong in both builds, for 16, 32 and 64 bit numbers.
  [Update 2026-12-24: on a build from current master (after dcb92cc, 25 Nov, which gates abs-as-modifier) rotate(abs(x)) and rotate(x,abs(y)) are RIGHT; only rotate(-x) and rotate(x,32-y)/(x,-y) stay wrong there. 2.43.11 and 2.44.5 both predate that gate, so this line holds for them. Re-verified on Battlemage and Panther Lake.]
- Cause in newest source: PatternMatchPass.cpp, MatchFunnelShiftRotate(), asks for its sources with "modifiers allowed", but rotate instruction has no place for them.
- add_sat(x, x) for 64 bit: Intel's step "select a, b, false -> and a, b" (CustomSafeOptPass.cpp) is only safe if b has a defined value. Newer LLVM then drops question "x > 0". Wrong only in build with new LLVM.
- One wrong result was my model's own mistake (helper registers mixed up), repaired.

## 2026-12-24 05:46 UTC rotate: cause, versions, chips
- Intel's own manual for its in-between language (documentation/visa/instructions/ROL.md) says "Source Modifier: false".
  Pattern matcher in same project asks for modifiers all the same: MatchFunnelShiftRotate() calls GetSource(A, true, ...). Later stage drops it silently.
- rotate(-x, 7) wrong: Debian 2.40.14, Ubuntu graphics archive 2.43.10, conda 2.43.11, Arch 2.44.5. Source of 2.44.6 and today's master unchanged at that place.
- rotate(x, 32 - y) wrong: Debian 2.40.14 and conda 2.43.11 (both LLVM 16). Right in builds with LLVM 22, because LLVM 21 and newer rewrite it. Intel calls LLVM 17 its production version; LLVM 17 source has no such rewrite. (No LLVM 17 build here to try.)
- Chips where minus is lost in machine code: Tiger Lake, Arc Alchemist, Lunar Lake, Battlemage, Panther Lake. Meteor Lake still to be read.
- Web search: no public report found.

## 2026-12-24 05:54 UTC second big one: broadcast takes wrong lane
- x ^ (ulong)sub_group_broadcast(u, 0), also with & and |: with 32 lanes, upper half of lanes gets value of a wrong lane.
  Machine code: first half reads r27.15, second half reads r28.15. Source should stay same for both halves.
  Wrong in every build: Debian 2.40.14, Ubuntu archive 2.43.10, conda 2.43.11, Arch 2.44.5. Battlemage and Panther Lake tried. 16 lanes: right.
- Duplicate check so far:
  - Compiler crash on mul_hi of a widened 32-bit number: already Intel issue 496 (4 Dec 2026). Dropped.
  - mul_hi of two 16-bit numbers: wrong in all releases, already repaired in today's source. Dropped.
  - rotate(-x, k): symptom reported on 20 Nov 2026 in another project (TornadoVM 1339) from a real UHD 770, with a wrong guess about cause, not told to Intel. Cause and "rotate right by variable amount" are not mentioned anywhere.

## 2026-12-24 05:56 UTC broadcast fault: cause found in today's source
- Function EmitPass::EmitBitwiseI64Halves() (IGC/Compiler/CISACodeGen/EmitVISAPass.cpp). 64-bit and/or/xor is done as pairs of 32-bit steps.
  With 32 lanes each step is split into halves. For second half it moves source on by 16 lanes, unless variable is "uniform".
  A broadcast source is a normal per-lane variable that is only READ as "one lane for all". So check asks about wrong thing.
- Same unguarded line sits in EmitPackPair() and EmitPackBfnI64().
- Simplest victim: x ^ sub_group_broadcast(x, 0u) with 64-bit x. Lunar Lake, Battlemage, Panther Lake; all four builds.
- Intel's issue list searched for: broadcast, SIMD32 wrong, xor, rol, rotr, rotate, function name. No entry about it.

## 2026-12-24 06:01 UTC biggest one: byte swap inside an "if"
- Kernel:  if (y & 1) { x = byteswap(x); r[..] = y; }   with byteswap written as plain shifts, or as_uint(as_uchar4(x).s3210), or 16 bit as_uchar2(x).s10.
- Machine code swaps in place without a spare register: byte 3 := byte 0, then byte 0 := byte 3 (old byte 3 is already lost), same for middle bytes.
  AABBCCDD becomes DDCCCCDD instead of DDCCBBAA.
- Read by eye: Tiger Lake and Arc with Ubuntu 24.04 stock package (1.0.15468), Alder Lake with Ubuntu graphics archive (2.43.10), Battlemage with 2.44.5.
- Model says wrong for Battlemage and Panther Lake with all four newer builds, 16 and 32 lanes.
- Without a store inside "if" compiler removes jump and result is right. Same in a simple loop: right.
- Rotate fault is also in Ubuntu 24.04 stock package, on every chip from Ice Lake (2019) on.

## 2026-12-24 06:16 UTC package finished
- Check program for a real chip written. Its kernels were sent through Intel's compiler (four builds) and my model (two chips, 16 and 32 lanes): faulty ones wrong, all control tests right.
- Same program on a processor-only OpenCL: everything right, so expected values are right.
- Draft repairs for three faults apply to today's source. Not compiled.

## 2026-12-24 07:13 UTC I attacked my own finds ("are these slop?")
- Byte swap: natural form (four numbers swapped in a plain "if") loses data on every chip and version I tried. With one to three numbers it is right. About 120 real kernel files compiled (hashcat, darktable, pyFAI, silx, ufo-filters): no victim.
- Rotate: XMRig, kawpowminer, ProgPoW have exactly dangerous line. XMRig's own unchanged generator wrote four programs. Three ask for "rotate right" by data: wrong in Ubuntu stock, Debian, conda. Fourth has none: right. Newest builds right.
- Math part of these four programs executed by my model against own calculation: same picture.
- PCG random generator (RandomCL) writes rotate with shifts: right.
- New order for reports: rotate, then byte swap, then broadcast.
- Check program has one more test (S4), predictions verified again.
