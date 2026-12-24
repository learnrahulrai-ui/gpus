# Facts, one by one

Checked on 2026-12-23 and 2026-12-24. Everything here was read from output, not guessed.

## Versions

| What | Which |
|---|---|
| Mesa main | f725b21c8d5c (2026-12-23 20:37 UTC). Main at 2026-12-24 02:28 UTC (afe4417302) has no further change in `src/intel/compiler` |
| Released Mesa | 26.3.3 (fdf425f6), built like a distribution does |
| Ubuntu 24.04 package | mesa-vulkan-drivers 25.2.8-0ubuntu0.24.04.5 |

No real chip was used. Driver ran on a fake device (Mesa's own "drm-shim"), which is enough to get final machine code. Machine code was executed in my model of Intel's execution unit.

## Fault A: clamped subtraction (old compiler)

- Place: `src/intel/compiler/brw/brw_lower.cpp`, `brw_lower_sub_sat()`, line 290: `/* a > b ? a - b : 0 */`, a CMP writes flag f0.0.
- List without it: `brw_flags_written()` in `brw_inst.cpp`, line 722.
- Shader: `shaders/A-clamped-subtraction.comp`.
- Machine code of released 26.3.3 for Tiger Lake (comments by me):

      and (16)       (ne)f0.0   null   r14   0x00000001     <- cond goes into f0.0
      (f0.0)  sel (16)          r15    r10   0x00000005     <- x = cond ? a : 5
      cmp (16)       (gt)f0.0   null   r15   r18            <- f0.0 overwritten
      add (16)                  r20    r15   -r18
      (f0.0)  sel (16)          r20    r20   0x00000000     <- left
      (f0.0)  sel (16)          r22    r20   0x0000004d     <- should ask cond, asks x > b

- Same sequence read in machine code for: Skylake, Ice Lake, Tiger Lake, Alder Lake, Raptor Lake, Arc Alchemist (DG2), Meteor Lake, Arrow Lake.
- Ubuntu package has same sequence.
- Who gives right answer: Mesa's CPU driver (lavapipe, truly executed), new compiler, old compiler with fix.
- Width matters: when compiler builds a shader for 8 lanes (16 on newest chips) another way without flag is used and result is right. Wider versions are wrong. Drivers normally use wider ones for most pixels.

## Fault B: looking back at a changed value (old compiler)

- Place: `src/intel/compiler/brw/brw_from_nir.cpp`, line 1315 `case nir_op_inot`. Same habit in `resolve_inot_sources()`, `brw_from_nir_emit_if()`, `try_emit_b2fi_of_inot()`, `optimize_extract_to_float()`, and discard handling.
- Shader: `shaders/B-not-of-changed-value.comp`.
- Released 26.3.3, Tiger Lake: `mov r19 0x18` inside `else`, then after `endif`: `xor r21 -r8 r19`. So "not xor" is calculated with 24, not with old value.
- Same mistake read in machine code for all eight chips listed under fault A.
- Shown with plain shader source: `~(a ^ b)`. Shown with random programs only: `~(a & b)`, `a & ~b`, `if (!x)`. Not shown failing: discard, float of a byte.
- Ubuntu package: same.

## Fault C: first lane decides (old compiler)

- Place: `brw_opt_cmod_propagation.cpp`, `opt_cmod_propagation_local()`: check misses that source is a single lane.
- Shader: `shaders/C-first-lane-decides.comp`. Released 26.3.3, all eight chips: `cmp (eq)f0.0 ...` and right after it `(f0.0) if`. No lane 0 anywhere.
- Ubuntu's 25.2.8 is NOT affected: there "mov.nz.f0.0 null g15<0,1,0>" (take lane 0) is still present.

## Fault D: shuffle in place (old compiler)

- Place: `brw_from_nir.cpp`, `case nir_intrinsic_shuffle`: result goes straight into variable it was read from. `brw_reg_allocate.cpp` knows that hazard, but can only separate two different variables.
- Shader: `shaders/D-shuffle-in-place.comp`. My model: lanes 16 to 31 wrong in 32 lane version, upper half wrong also in 16 lane version on Battlemage.

## Fault E: accumulator (old compiler)

- Place: `brw_opt_mac.cpp`, `accumulators_written()`: looks at exec_size before SIMD lowering. Found with random program only.

## Fault F: divide inside small if (new compiler)

- Place: `src/intel/compiler/jay/jay_simd_width.c`: `jay_add_predicate(&b, mac, ...)` returns a new copy, result is ignored, line 206 sets `mac->op = JAY_OPCODE_MACH` on old one.
- Shader: `shaders/F-divide-by-ten-in-if.comp`. Released 26.3.3: `(f0.0) macl r20 r16 0xcccccccd` (lower half), must be `mach` (upper half). Example: 1 / 10 gives 0x19999999 instead of 0.

## Fault G: ballot inside if (new compiler)

- Place: `jay_opt_propagate.c`, `propagate_cmod()`: merges into an instruction of an earlier block.
- Shader: `shaders/G-ballot-in-if.comp`: 23 lanes enter, 12 of them say yes, new compiler answers 16.

## Fault H: missing waits (new compiler)

- Place: `jay_lower_scoreboard.c`, line 793, comment there: "taking a branch stalls all ALU pipelines ... unreachable by falling through ... hence must be branch targets". `jay_opt_predicate.c`, line 105: removes jumps, "leaving the control flow graph intact for global data flow analysis".
- Checker rules come from old compiler and from Intel's IGC (`SWSB_G4IR.cpp`: "fall through dependencies are captured in the SBDDD linear scan already").
- Compute shaders in Mesa's own collection of real programs, 623 listings each:

  | Compiler | Listings with a missing wait |
  |---|---|
  | old, Battlemage | 3 (all: old compiler counts 10 instructions back for divide / log unit, IGC counts 18) |
  | new, Battlemage, main | 251 |
  | new, Lunar Lake, 26.3.3 | 251 |
  | new, Panther Lake, 26.3.3 | 254 |
  | new, with private experiment "never forget at block borders" | 1 (false alarm: unused part of a message) |

- By program: parallel-RDP (Nintendo 64 emulator) 129 of 279 and 95 of 197, its two large variants 7 of 13 and 6 of 8, Quake II RTX 11 of 35, Google Meet relight 2 of 81, Vulkan example "compute headless" 1 of 1.
- "Compute headless" ends with: `mov r3 r1.1` / `endif` / `send.ugm null r2 r3 {$3}`: store does not wait for r3.
- Pixel and vertex shaders of open programs (Mesa's shader-db), Battlemage: new compiler 681 of 9930 listings, old compiler 8 of 10354. Most hits: Blender, Skia (draws Chrome's interface), Godot, Dolphin emulator, GTK, Firefox's WebRender. I read some of these by hand, not all.
- Not proven: that a real chip shows a wrong result. A comment of Intel people says a jump that is not taken gives no guarantee (commit dcf70a0a2b).

## How often do old compiler faults A to E hit public shaders?

Not at all in what I have: 623 compute listings and 7236 listings from open games, browsers and toolkits for Tiger Lake. Two Firefox shaders changed with fixes, but both ways give same result there. So: certain, easy to show, but rare in practice.

## Tests

- Random programs, old compiler as it is: about 1 wrong in 900, even with clamped subtraction and shuffle left out.
- With private fixes: 84235 right, 14 not equal. Those looked at are NaN / infinity / last-digit float cases.
- 41 known failing programs: 37 right with fixes. Left: three NaN / infinity cases, one 16-bit constant which debug build rejects.
- Mesa's own unit tests for old compiler: 400 of 400 pass with fixes.
- Duplicates: 1424 merge requests (40000 and newer) fetched by git, titles read. None is about these faults.

## Something you should know

Mesa has a file `AGENTS.md`: it asks AI agents not to change `src/intel/compiler/jay`, and points to the policy of that folder. That policy allows LLMs for finding bugs and checking patches, and says no to "vibecoding". I read this only after I had already tried changes there in my private copy, to prove causes. I stopped then. Those trial changes are in `new-compiler-trial-repairs/`, for study only. They must not be sent to Mesa. Draft fixes in `old-compiler-draft-fixes` are only for old compiler, where that rule does not apply.
