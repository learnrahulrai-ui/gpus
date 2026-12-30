# What a build of today's source gets wrong

State on 25 December 2026. This page replaces my version of 24 December, which was wrong in places (see the end).

Build: IGC master `f690610`, LLVM 17 (IGC's build guide lists it as the production version), none of our fixes. Each program was compiled for 16 and 32 lanes, its machine code was run in our software model of the EU, and the result compared with the same calculation on the CPU. Nothing here was run on Intel hardware.

| Program (test name in `check/`) | Battlemage | Panther Lake | Arc A-series | with draft fixes |
|---|---|---|---|---|
| byte swap inside `if` (S1 to S4) | wrong | wrong | wrong | right |
| rotate of `-x`, 16 and 32 bit (R3) | wrong | wrong | wrong | right |
| rotate of `-x`, 64 bit (R5) | wrong | wrong | right | right |
| rotate by `32 - y` or `-y` (R1, R2) | wrong | wrong | wrong | right |
| rotate of, or by, a hand-written absolute value | wrong | wrong | wrong | right |
| minus lost inside `if` (M1, M2) | wrong | wrong | wrong | right |
| clustered reduction inside `if` (C1) | wrong | wrong | wrong | right |
| bytes of two numbers mixed inside `if` (39 of 300 random choices, for example `(q.x, p.w, q.y, p.z)`) | wrong | wrong | wrong | right |
| 64-bit halves in a loop (H2) | wrong | wrong | right | right |
| sign or zero test of an 8-bit product (K1, K2) | right | right | wrong | right |
| dot product with a 16-bit input (D1) | see note | see note | wrong in our model | right |

Dot product: `DP4A.md` allows only 32-bit inputs. On Tiger Lake to Arrow Lake and Arc A-series the compiler passes a 16-bit register (`:uw`) for a number loaded from memory. On Lunar Lake, Battlemage and Panther Lake it does so only when the number was already in a register, for example half of a 32-bit number: `dp4a (16|M0) r8.0<1>:d acc2.0<1;0>:d r25.0<1;0>:d r6.0<2>:uw`. What hardware does with this form is not documented.

Broadcast (B1, B2) cannot be linked in this build, because the helper library here is too old. It is wrong with every released version from 2.40.14 to 2.44.5, for 32 lanes.

## Right in this build, but not repaired

Whether these strike depends on what earlier steps hand over: the LLVM version inside, and other IGC passes. The functions at fault are still in today's source.

| Program | wrong with | right with |
|---|---|---|
| red/blue swap (`.zyxw`) inside `if` (P1) | 2.40.14, 2.43.10, 2.44.5 | 2.43.11, this build |
| swapped 64-bit halves inside `if` (H1) | 2.40.14, 2.43.10, 2.44.5 | 2.43.11, this build |
| `add_sat(x, x)`, 64 bit (A1) | 2.43.10, 2.44.5 (LLVM 22) | 2.43.11, this build |

`EmitRepack4i8()`, which does the red/blue swap, is the same in 2.44.5 and in master. Its neighbour `EmitPack4i8()` has the same fault, and the row "bytes of two numbers mixed" above shows it in this build.

## Really changed by Intel

`rotate(abs(x), k)` is wrong up to 2.44.5 and right since commit `dcb92cc` (committed 16 December). It is a partial repair: the hand-written form and `abs(x | 1)` are still wrong. Details: `ROTATE-REPORT-FOR-INTEL.md`.

## What was wrong here on 24 December

- It said that the red/blue swap is fixed in today's source. It is not; in my build this one program only takes another path.
- It said that a rotate of an absolute value is fixed. Only the `abs()` form is.
- It said that the dot product fault does not touch Lunar Lake, Battlemage and Panther Lake. It does, for a number which is already in a register.
- It listed the 8-bit product as not current. It is wrong today on Arc A-series.
