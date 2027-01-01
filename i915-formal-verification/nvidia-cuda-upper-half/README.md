# Bug 58: NVIDIA's CUDA compiler mixes up 2 parts of a number

State of 1 January 2027: **reported to NVIDIA as bug 7372347** ([text](REPORT.md)). No earlier report found. Found with a random program tester, written with an AI assistant (Claude Code).

## Words

- **CUDA:** NVIDIA's way to write programs for its chips.
- **`ptxas`:** final part of NVIDIA's compiler. It makes machine code. All CUDA programs go through it.
- **Upper part:** a number in memory has 32 bits, a lower part and an upper part with 16 bits each. For number 5, lower part is 5 and upper part is 0.

## What goes wrong

A program reads a number which is stored with 8 or 16 bits, makes it 32 bits wide, and uses only its upper part. That must be 0. `ptxas` gives back its lower part, so 5 instead of 0. No warning.

[repro.cu](repro.cu) shows it: `nvcc repro.cu -o repro && ./repro`.

## 2 views, each of them right

- "Program needs only the upper part, so I load only these 16 bits." For a number stored with 32 bits this is right and fast.
- "This load has only 16 bits already, so there is nothing to make smaller." This is right too.
- Put together, nobody says any more that the upper part was wanted.

## Who is hit

| | |
|---|---|
| compiler versions | 12.9.86, 13.1.115 and 13.5.79 (newest) |
| chips, from machine code | sm_75, 80, 86, 89, 90, 100, 103, 120: from Turing to H100 and B300 |
| chip on which it ran | Turing (sm_75): 256 of 256 numbers wrong |
| settings | normal ones, `-O1` to `-O3`. `-O0` is right |
| code | clean C++: `bit_cast` or `memcpy` to `ushort2`, or a union. OpenCL: `as_ushort2((uint)x).s1` |

- **Right:** `v >> 16`.
- Searched: code for chips inside cuDF, cuML, XGBoost, CuPy and CTranslate2. None of them runs into it. PyTorch could not be checked this way.

## Files

- `run.py`: runs on a real chip with only NVIDIA's driver. [proof.cu](proof.cu), then 371 very small programs (`matrix.ptx`, made by `mkmatrix.py`). 58 of them give wrong numbers.
- `opencl-tester/`: a tester which makes random OpenCL programs, calculates right answers without a GPU, and compares. It found this bug and [bug 57 in LLVM](../llvm-omp-simd/README.md). `bash opencl-tester/start.sh`, 10 minutes.
