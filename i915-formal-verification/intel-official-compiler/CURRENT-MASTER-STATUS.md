# What still reproduces on a build from current master (re-verified 24 Dec 2026)

The main list (`../ALL-BUGS.md`, `1-BUG-AND-FIX.md`) spans Intel compiler releases 2.40 through 2.44 and a build from current `master`. A reader who only cares what reproduces on today's source should start here.

"Current master" = IGC built from `master` at `f690610` (tip `7f64d48` is identical for the files involved), LLVM 17. Right/wrong was decided by running each kernel through a software model of the EU; for dp4a, by disassembly. Devices named are the `iga` targets disassembled; the EU model covers Battlemage and Panther Lake.

## Wrong on current master

| form | chips re-verified | test | fix |
|---|---|---|---|
| byte swap inside `if` | Battlemage, Panther Lake | S1–S4 | `draft-fix/DRAFT-byte-swap.patch` |
| rotate of a negated value or computed amount: `rotate(-x,k)`, `rotate(x,32-y)`, `rotate(x,-y)` | Battlemage, Panther Lake | R1, R2, R3, R5 | `draft-fix/DRAFT-rotate.patch` |
| minus sign lost inside `if` | Battlemage, Panther Lake | M1, M2 | `draft-fix/DRAFT-lost-minus.patch` |
| clustered reduction inside `if` | Battlemage, Panther Lake | C1 | `draft-fix/DRAFT-clustered-reduction.patch` |
| halves of a 64-bit number mixed up in a loop | Battlemage, Panther Lake | H2 | `draft-fix/DRAFT-pieces-in-place.patch` |
| dp4a reads a 16-bit source (out of spec per DP4A.md) | Tiger Lake, Rocket Lake, Alder Lake, Arc A-series (DG2), Meteor Lake, Arrow Lake | D1 (disassembly) | `draft-fix/DRAFT-dot-product-input.patch` |

The detailed docs claim some of these on more chips (for example byte swap on every chip). This table lists only what was re-verified on 24 Dec; the wider chip claims live in `1-BUG-AND-FIX.md` and are model/disassembly findings, not silicon runs.

**Broadcast (and/xor with `sub_group_broadcast`) at 32 lanes** is also wrong, but on a different footing: confirmed on 2.44.5 (arch, the newest packaged release) and conda, at 32 lanes on Battlemage and Panther Lake, right at 16 lanes (B1, B2). My from-source master build cannot link the SPIR-V broadcast builtin, so current master itself is unconfirmed; 2.44.5 is the newest packaged release and nothing in the history suggests a change. Fix: `draft-fix/DRAFT-broadcast.patch`.

## Fixed since, or not on these chips — do not report as current where noted

| form | status on current master |
|---|---|
| rotate of an absolute value `rotate(abs(x),k)` | **fixed on current master** by Intel commit `dcb92cc` (25 Nov 2026); wrong through 2.44.5 |
| red/blue pixel swap inside `if` | **right on current master** (Battlemage, Panther Lake); wrong on 2.43.10 and 2.44.5, right on conda 2.43.11 |
| 8-bit product sign `q = x*3; q/4` | right on Battlemage/Panther Lake; the bug is on Skylake … Meteor Lake and Arc A-series (older chips), consistent with its stated scope |

## Reproduce

- `5-BUILD-AND-TEST.md` builds IGC untouched and patched.
- The check program is in `check/`. Build both, run the kernels, compare to the arithmetic truth.
- For dp4a specifically: disassemble `check/dot.cl` with `-cl-std=CL3.0` on an affected device and read the third `dp4a` source type — `:uw` is the bug, `:d` is correct.

## Honest limit

Wrong answers were produced by a software model of the EU, not a run on Intel silicon. The rotate miscompile additionally has third-party real-hardware corroboration (TornadoVM issue #1339, Intel UHD 770).
