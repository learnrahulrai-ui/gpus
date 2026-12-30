How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: add_sat(7, 7) on long returns LONG_MAX: select -> and in CustomSafeOptPass is not safe for poison

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
kernel void k(global const long *a, global long *r) {
   size_t i = get_global_id(0);
   r[i] = add_sat(a[i], a[i]);
}
```

| a | right | IGC 2.44.5 |
|---|---|---|
| 7 | 14 | 9223372036854775807 |
| 1 | 2 | 9223372036854775807 |
| -5 | -10 | -9223372036854775808 |
| 0 | 0 | 0 |

Every value except 0 saturates.

## Versions

Battlemage, Panther Lake, Arc A-series, 16 and 32 lanes, with 2.43.10 and 2.44.5 packages, which are built with LLVM 22. Right with 2.43.11 (LLVM 16), 2.40.14 and a build of master f690610 with LLVM 17. `int` and `short` are right. `add_sat(x, y)` with two different values is right in our tests, but it has the same unsafe step (see below), so another LLVM version may break it.

## Cause

The library function is

```c
if ((x > 0 && y > LONG_MAX - x) || (x < 0 && y < LONG_MIN - x)) return x > 0 ? LONG_MAX : LONG_MIN;
```

`LONG_MAX - x` overflows for x < 0, `LONG_MIN - x` for x > 0. The `&&` protects both. From the dumps:

```
afterUnification   %23 = sub nuw nsw i64 9223372036854775807, %21
                   %24 = icmp sgt i64 %21, %23
                   %25 = select i1 %22, i1 %24, i1 false            <- %22 is x > 0
optimized          %16 = or i1 %13, %15                             <- both guards are gone
```

`CustomSafeOptPass::visitSelectInst()` rewrites `select i1 %x, i1 %y, i1 false` to `and i1 %x, %y`, and `select i1 %x, i1 true, i1 %y` to `or`. A `select` hides a poison %y when %x is false, an `and` does not. For every x other than 0 one of the two subtractions is poison, so the whole condition is poison. LLVM may then drop the guards, and LLVM 22 does.

## Possible fix (not built, not tested)

Freeze the second value: `Builder.CreateAnd(I.getOperand(0), Builder.CreateFreeze(I.getOperand(1)))`, and the same for `or`. Or leave this to InstCombine, which only does it when it is safe.

Test A1 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compares the chip with the CPU.
