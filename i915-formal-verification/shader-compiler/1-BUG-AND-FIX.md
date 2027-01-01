# Intel shader compiler gives wrong answers: what, why, how to fix

State on 2026-12-24: not reported yet, not run on a real Intel chip. Found and written with help of an AI coding assistant.

## Words

- **Shader**: a small program that runs on a graphics chip. Games, browsers and AI tools send thousands of them.
- **Mesa**: open driver on Linux for Intel graphics. It turns shader source into machine code. This part is called **compiler**.
- Intel's part of Mesa holds two compilers:
  - **old compiler** ("brw"): used for every Intel chip from Skylake (2015) up to Arrow Lake and Arc Alchemist.
  - **new compiler** ("Jay"): used since this autumn for newest chips (Lunar Lake, Battlemage, Panther Lake).
- **Lane**: a chip runs many copies of a shader side by side. Each copy is a lane with its own data.
- **Flag**: a tiny memory that keeps a yes / no answer for each lane. "If" and "choose" look at it. There are very few flags, so they get reused all the time.
- **Register**: a memory slot inside chip, for values.

## How I found it

1. I wrote a program that makes up random shaders.
2. Each one goes through Intel's compiler.
3. I wrote a model of an Intel chip which executes that machine code.
4. A second path calculates right answer directly from shader.
5. When answers differ, a tool shrinks that shader until only its failing heart is left.

This is differential testing, same idea validation teams use before a chip ships.

---

# Part 1: old compiler. Hits every Intel chip since Skylake

These faults are certain. You can read them in machine code, and they do not depend on luck or timing.

## Fault A: a yes / no answer gets stolen   (best one, report first)

What a programmer writes:

    bool cond = ...;                          // question 1
    uint x    = cond ? a : 5u;
    uint left = x >= b ? x - b : 0u;          // subtract, but never below zero
    out       = cond ? left : 77u;            // question 1 again

What compiler does, step by step:

1. It answers `cond` and keeps that answer in a flag.
2. It sees "subtract, but never below zero" and packs it into one internal instruction.
3. It sees `cond` used again. Flag still holds that answer, nobody seems to have touched it. So it saves work and does not ask again.
4. Very late, that packed instruction is unpacked into real machine instructions: compare, subtract, choose.
5. Compare needs a flag. It takes same flag. Answer to `cond` is gone.
6. Last line now chooses by "was x bigger than b?" instead of by `cond`.

Result: wrong value. If `cond` guards an `if`, wrong lanes go in, so a store can happen that must never happen.

How engineers fell into it: step 3 trusts a list which says "these instructions touch a flag" (`brw_flags_written()`). They knew this trap. They put ballot and vote instructions on that list, because those also unpack into something that touches a flag. Clamped subtraction does it too, but nobody put it there.

Fix: do not use a flag at all. "max(x, b) minus b" gives same result, needs no flag, and is one instruction shorter.

Same trap, second victim: minimum / maximum over a whole group of lanes with 64-bit numbers also unpacks into compares, and is missing in that list.

## Fault B: compiler looks back, but ingredient has changed

What a programmer writes:

    uint v = ...;
    uint m = k ^ v;            // uses v now
    if (c) v = 24u; else ...;  // v changes later
    out = ~m;                  // uses m

What compiler does: for `~m` it does not take finished `m`. It looks back how `m` was made and calculates "not" and "xor" together in one go, at this late place. It reads `v` again. But `v` is 24 by now.

How engineers fell into it: a rule in Mesa says "a variable may be read in place, because nobody writes it between reading and use". That is true for a direct use. Here compiler looks through one more step, and that rule never promised anything about a use of a use.

Same root opens several doors: `~(a ^ b)`, `~(a & b)`, `~(a | b)`, `a & ~b`, `if (!x)`.

Fix: before looking back, check that ingredient did not change in between.

## Fault C: "first lane decides for everybody" is ignored   (newest Mesa only)

    bool mine = ...;                             // each lane has its own answer
    bool his  = subgroupBroadcast(mine, 0u);     // take answer of lane 0
    if (his) ...                                 // everybody follows lane 0

Compiler sees "compare, then test that result again" and drops second test as useless. It misses that second test looks at one lane only. So every lane follows its own answer. Whole point of a broadcast is lost.

Fix: do not drop that test when it reads a single lane.

## Fault D: a shuffle overwrites its own source

    if (c) x = subgroupShuffle(x, who);          // fetch x from another lane

Source and result are same variable, so they get same register. Machine code does a shuffle in two halves. First half already overwrites values which second half still wants to fetch.

Engineers have a rule for it: register allocator keeps source and result apart. But that only works when both are different variables. Here it is one variable from start.

Fix: give result its own register, copy afterwards.

## Fault E: parked value destroyed   (rare)

A fast temporary register ("accumulator") holds a number between two steps. A signed clamped subtraction in between uses same register. A check for it exists, but it looks at instruction size before compiler splits big instructions into halves.

Fix: do not look at size there.

---

# Part 2: new compiler (Jay)

## Fault F: division inside a small `if` gives garbage   (certain, visible in machine code)

    if (c) out = x / 10u;

Division by a constant is done as a big multiplication, and only upper half of that product is wanted. For a small `if`, compiler removes jump and puts condition onto each instruction. While doing so it makes a fresh copy of multiplication, but afterwards it marks "upper half, please" on old copy, which is already thrown away. So lower half comes out.

## Fault G: ballot counts lanes which are not there   (certain)

    if (c) n = subgroupBallotBitCount(subgroupBallot(b));

Ballot means: which lanes that are awake here say yes? Compiler moves comparison of `b` to a place before `if`, where more lanes are awake. Lanes which never entered get counted.

## Fault H: missing waits   (found in shaders of real programs)

Intel's newer chips do not check by themselves whether a value is ready. Compiler must write "wait for that one" next to each instruction that needs it. If a wait is missing, an instruction may read an old value.

- After `if ... endif` and after a do-while loop, new compiler forgets such waits.
- Reason: one step removes jumps and says "I leave map of program as it was". Next step decides about waits. It believes that map: "there was a jump here, a jump drains everything, so nothing can be pending". But that jump is gone.
- In 623 public compute shaders (Quake II RTX, a Nintendo 64 emulator, Google Meet, well-known Vulkan examples) 251 have at least one missing wait with new compiler. With old compiler: 3, and those for another reason.
- One of them is most famous compute example of Vulkan, "compute headless", which calculates Fibonacci numbers. Its final result is stored without waiting for calculation.
- Two more kinds: a store that gets skipped "forgets" a pending memory read; and a small register that says which buffer to use is overwritten without waiting (Intel's own official compiler and old compiler both wait there).

Honest limit: whether a missing wait really shows a wrong picture depends on timing inside a real chip. I have no chip here. What is certain: compiler breaks its own rule, written in its own comment.

Fix idea for `if` and loops: never forget pending waits at a block border unless a jump instruction is really there.

## More small ones in new compiler

- 64-bit numbers: adding a constant with highest bit of lower half set (like `0x80000000`, classic rounding constant) goes wrong.
- Ballot of a condition that is same for everybody counts sleeping lanes.
- Ballot used as shift amount, or cut to 16 bits: debug build stops, release build reads a wrong register.
