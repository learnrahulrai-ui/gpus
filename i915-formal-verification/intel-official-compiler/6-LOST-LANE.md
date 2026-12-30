# Compiler forgets from which lane a value comes

State on 30 December 2026: not reported. Not run on a real chip. In all versions from 2.40.14 on which I have, and in Intel's newest source. 64-bit minus is also wrong with normal package of Ubuntu 24.04, on Ice Lake (2019) and newer.

## Words

- **Lane**: a GPU runs same program for 16 or 32 numbers side by side. Each of them is a lane.
- **Broadcast**: every lane takes value of 1 chosen lane. `sub_group_broadcast(x, 4)` = value of lane 4.
- **IGC**: Intel's compiler for its GPUs. Windows and Linux drivers use it.

## What goes wrong, with numbers

Lane 0 has 100, lane 4 has 700. Program: every lane shall take value of lane 4 and use 1 middle byte of it.
700 is bytes 188 and 2. 100 is bytes 100 and 0. Byte 1 of lane 4 is **2**. GPU returns byte 1 of lane 0: **0**. In every lane.

Same with minus, 64-bit numbers, Tiger Lake to Arrow Lake and Arc A-series: lane 3 has 900 and wants 900 - value of lane 0 = 900 - 100 = **800**. GPU computes 900 - 900 = **0**.

## What was in engineers' heads: 2 true beliefs which do not fit together

- **Who wrote byte unpack, byte pack and 64-bit minus:** "I ask for my input with `regioning = false`. So I get a plain value." They wrote this in their call.
- **Who wrote function that hands out inputs:** "A broadcast can always be replaced by its register plus a note *lane 4*. Everybody applies that note."

Function gives a note, although caller said it cannot use notes. Caller does not look at it. Lane 4 becomes lane 0.

Somebody noticed for 64-bit plus: there, note is applied. In minus, whose code looks like a copy of plus, it is not.

## Who is hit

**OpenVINO, Intel's own AI toolkit.** Its file `mmad.cl` multiplies 8-bit matrices: take value of lane 0, 1, 2 ... 15, use its 4 bytes. I compiled that file unchanged. With compiler 2.40.14 it is right. With 2.43.10, 2.43.11, 2.44.5 and today's source it is wrong: 240 byte reads, all from lane 0.

I did not run OpenVINO as a whole. It has other functions for same job, and I do not know how often this file is used.

## How it was found

Random tester had left a small wrong kernel. Its cause gave a prediction: every operation which ignores that note must be broken. A sweep over all common operations (`tools/intel-compiler-fuzzer/lane.py`, 5 seconds) confirmed it and showed which ones.

## Files

- `LOST-LANE-REPORT-FOR-INTEL.md`: text for Intel, with machine code and cause
- `check/lane-byte.cl`, `check/lane-dot.cl`, `check/lane-minus.cl`: small programs
- `raw-results-lane-2026-12-29.txt`: all tables
- Tools: `lane.py` (sweep), `bc.py`, `dotm.py`, `ovmmad.py` (OpenVINO's file) in `tools/intel-compiler-fuzzer/`
