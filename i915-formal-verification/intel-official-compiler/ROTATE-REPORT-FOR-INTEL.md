# IGC miscompiles a rotate of a negated value (negation silently dropped)

State on 2026-12-24. Verified against a build from current `master`. Not yet reported to intel/intel-graphics-compiler. Found with the help of an AI coding assistant; wrong answers reproduced through a software model of the EU, and corroborated on real hardware by a third party (see below).

## Summary

IGC drops the negation on `rotate(-x, k)` and related forms, emitting a rotate of `+x`. The result is wrong for essentially every input, not just edge values. It is present on current `master`. Intel's own commit `dcb92cc` (25 Nov 2026) fixed the sibling `abs` form; the negate form was not touched.

## Affected forms (OpenCL C; the same lowering serves SYCL / oneAPI)

| form | result |
|---|---|
| `rotate((uint)(0u - x), k)` — rotate of a negated value, 32-bit | WRONG |
| `rotate(-x, k)` with 64-bit `x` | WRONG |
| `rotate(x, 32 - y)` and `rotate(x, -y)` — the usual "rotate right by y" idiom | WRONG |
| `rotate(x, y)` — plain | right (control) |
| `rotate(abs(x), k)` | wrong through 2.44.5; right on current master, as a side effect of `dcb92cc` |

## Minimal reproducer

```c
__kernel void k(__global const uint *a, __global uint *r) {
    uint x = a[get_global_id(0)];
    r[get_global_id(0)] = rotate((uint)(0u - x), 7u);   /* rotate of -x, left by 7 */
}
```

| input `x` | expected (rotate of `-x`) | IGC (negation dropped → rotate of `+x`) |
|---|---|---|
| `0x1` | `4294967295` (`0xffffffff`) | `128` (`0x80`) |
| `0x5` | `4294966783` (`0xfffffdff`) | `640` (`0x280`) |
| `0x12345678` | `3855926390` (`0xe5d4c476`) | `439041033` (`0x1a2b3c09`) |

## Root cause

`CodeGenPatternMatch::MatchFunnelShiftRotate()` (`IGC/Compiler/CISACodeGen/PatternMatchPass.cpp:5373`–`5374`) builds the rotate with its sources taken as modifier-allowed:

```cpp
pattern->sources[0] = GetSource(A,   true, false, IsSourceOfSample(&I));
pattern->sources[1] = GetSource(Amt, true, false, IsSourceOfSample(&I));
```

The `true` (second argument) lets a `neg` or `abs` on the input fold into a source modifier on the emitted `rol` / `ror`. `rol` / `ror` do not honor a source modifier, so the negation is silently dropped and the rotate runs on the unmodified value. In the EU dump the intermediate carries `rol ... (-)V60` but the final machine code is `rol ... r12` with no negate and no separate `mov`/`add` that would have materialized `-x`.

That `true` is the defect, and the same file shows the correct choice next door:

- `MatchDp4a()` passes `false` for all three of its sources (`PatternMatchPass.cpp` near `6738`), precisely because `dp4a` cannot carry the modifier.
- Every other `GetSource(..., true, ...)` caller in the file targets an instruction that does honor modifiers: `add3`, `sel`, `mad`, `shl`, and the float ops (`frc`, `rndd`, `pow`, `rsqrt`, fp ext/trunc, gradient). We checked each. The rotate matcher is the only `true`-caller whose target instruction ignores the modifier.

## Fix (two source lines)

```diff
-  pattern->sources[0] = GetSource(A, true, false, IsSourceOfSample(&I));
-  pattern->sources[1] = GetSource(Amt, true, false, IsSourceOfSample(&I));
+  // rol / ror do not support source modifiers.
+  pattern->sources[0] = GetSource(A, false, false, IsSourceOfSample(&I));
+  pattern->sources[1] = GetSource(Amt, false, false, IsSourceOfSample(&I));
```

Applies clean on current `master` (`f690610`) and tip (`7f64d48`). With it, `-x` and the computed amount are materialized before the rotate, and every form above is correct.

## Verification

- Built IGC from current `master`, untouched and patched (LLVM 17). Ran a check through a software model of the EU on Battlemage and Panther Lake: the untouched build is wrong for the forms above; the patched build is correct; plain rotate and the controls stay correct.
- Cross-checked packaged compilers 2.43.10, 2.43.11 and 2.44.5: all wrong on the negate forms. `rotate(abs(x), k)` is wrong on those three and right only on current `master`, which pins `dcb92cc` (it postdates 2.44.5) as what fixed the `abs` form.
- Independent real-hardware corroboration: TornadoVM issue #1339 (Intel UHD 770, IGC 1.0.16510) reports exactly this — a rotate of a negated value yields the rotate of `+x` — found by fuzzing. PR #1338 reports the `rotate(x, abs(a))` sibling on the same hardware.

## Limits, stated plainly

Not run on our own Intel silicon. Wrong answers were produced by a software model of the EU and matched against a third party's real-hardware reports (TornadoVM). The fix has been built and run through that model, not shipped through Intel CI.
