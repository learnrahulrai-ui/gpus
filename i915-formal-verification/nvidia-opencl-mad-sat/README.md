# Bug 59: NVIDIA's `mad_sat` does not stop at the biggest 64-bit number

State of 2 January 2027: ready, not sent. Found with a random program tester, written with AI assistants. No earlier report for NVIDIA found.

- **`mad_sat`** is a ready-made function in OpenCL. It calculates a × b + c. If a result is too big for its type, it must stop at the biggest number, and if it is too small, at the smallest.
- With 64-bit numbers (`long`), NVIDIA sometimes returns nonsense, often with a wrong sign. Example: -3 × 3978567776448916538 + 25 gives 6511040744362802027. Right is -9223372036854775808.
- Shown on a real Turing chip with drivers 580.196.11 and 620.85.02: 122 of 4096 random inputs are wrong, with and without optimization. `ulong`, `int`, `uint` and `short` are right.
- **Cause, very likely:** only the upper 64 bits of the result are checked. [model.py](model.py) follows this rule and also gets 122 of 4096.
- **How big is it?** Small. It needs numbers above 9 quintillion, and no program is known which uses `mad_sat` with `long`.

[REPORT.md](REPORT.md) is the text for NVIDIA, [repro.py](repro.py) shows it on a chip.
