# Compiler mixes up places when 2 numbers of 32 bits become 1 number of 64 bits

State on 30 December 2026: not reported. Not run on a real chip. In releases 2.44.0 to 2.44.6 and in Intel's newest source. Release 2.43.11 and older are right. Hit: Battlemage and Panther Lake (tested), and other chips with 64-byte registers.

## Words

- **IGC**: Intel's compiler for its GPUs. Windows and Linux drivers use it.
- **Register**: small storage inside a GPU. All calculations happen there.
- **Picture element**: 4 numbers of 32 bits, called x, y, z, w.

## What goes wrong, with numbers

A program keeps a 64-bit number in a picture: upper part in z, lower part in w. This is common, because pictures have no 64-bit format.

    uint4 p = read_imageui(im, pos);
    ulong v = ((ulong)p.z << 32) | p.w;
    r[i] = v + a[i];

Say z = 1 and w = 5. Right answer for v is 4294967301. GPU takes 2 registers which nobody ever filled. So v is whatever was left there, and **picture has no influence on result**.

Same fault with a vector: `as_ulong2(v.xzyw).s1 + 1` shall use part 1. GPU uses part 0. No crash, no warning.

And in a 64-byte block which is used as 32-bit words and as 64-bit words, fault destroys an address. GPU then writes to a random place in memory.

## What was in engineers' heads: 2 true beliefs which do not fit together

- **Who manages storage:** "Only z and w of this picture element are used. So I ask hardware for these 2 only, and put them in place 0 and place 1. Saves time and registers." True. A note is kept about it.
- **Who wrote a new shortcut in October:** "z is part 2, w is part 3. So I read place 2 and place 3, directly, without a copy." True, as long as nobody packs parts together.

Older code for same job looks at that note. New shortcut does not. Commit `3ffd3ee2`, 29 October 2026.

## How it was found

A random tester which writes and reads memory in different sizes gave garbage addresses. In compiler's own listing, a value was written outside of its storage. This gave a rule which must always hold: *every access ends inside its own variable*. A small checker for this rule (`oob.py`) needs no chip, no expected answer and no random luck. It then gave a prediction for pictures, and prediction was right.

## Files

- `PACKED-PAIR-REPORT-FOR-INTEL.md`: text for Intel, with machine code and cause
- `check/pair-picture.cl`, `check/pair-vector.cl`, `check/pair-block.cl`: small programs
- `check/igc-check.c`: tests Q1 (vector), Q2 (picture), Q-control
- `raw-results-pair-2026-12-30.txt`: all tables
- `draft-fix/DRAFT-packed-pair.patch`: proposal, not built
- Tools in `tools/intel-compiler-fuzzer/`: `oob.py` (rule above), `swz.py` (all orders of 4 parts), `imgsym.py` (follows each byte of a picture element), `imguse.py`, `imgnat.py`, `natz.py`, `memz.py` (random memory tester), `memz_shrink.py` (makes a failing program small)
