# Personal-laptop GPU bug puzzles

Eight original exercises for local debugging. These are teaching puzzles, not claims that the exact defects occurred in an upstream driver or compiler.

## Recorded machine target

The repository's previous machine notes record:
- NVIDIA GeForce GTX 1650, TU117, compute capability 7.5 (sm_75), 4 GiB VRAM
- NVIDIA driver 580.178.04
- CUDA Toolkit 12.4
- Ubuntu 26.04.1 LTS
- AMD Ryzen 5 4600H

These values were not queried during this commit. Run the preflight commands below and record the actual output before treating compatibility as verified.

## Preflight

```sh
nvidia-smi
nvcc --version
compute-sanitizer --version
g++ --version
```

## Build

From the repository root:

```sh
make -C laptop-puzzles -j2
```

Binaries are written to `laptop-puzzles/build/`. The default build targets sm_75. Override with `make -C laptop-puzzles ARCH=sm_75` if needed.

Do not run every puzzle as one batch. Build first, then run one exercise at a time. A non-zero exit from a mismatch puzzle is an expected finding, not a build failure.

## Puzzle index

| ID | Puzzle | Runs on recorded Ubuntu laptop | Main evidence |
|---|---|---|---|
| P01 | Non-power-of-two reduction | Yes, CUDA | Expected sum versus kernel result |
| P02 | Pitched 2D row addressing | Yes, CUDA | Row values and returned pitch |
| P03 | Vector tail over-read | Yes, CUDA | Compute Sanitizer memcheck |
| P04 | Pinned host-buffer lifetime | Yes, CUDA | Counts of original and overwritten values |
| P05 | Missing cross-stream dependency | Yes, CUDA | Repeated stale/fresh observations; ordering proof |
| P06 | 32-bit allocation-size wrap | Yes, CPU-only C++ | 32-bit versus 64-bit byte count |
| P07 | Shared-memory transpose bank conflict | Yes, CUDA | Correctness check and timing; optional Nsight Compute |
| P08 | WinDbg TDR dump triage | No, Windows-only | Synthetic dump fixture and debugger commands |

## Run commands

```sh
./laptop-puzzles/build/reduction_tail
./laptop-puzzles/build/pitched_rows
compute-sanitizer --tool memcheck ./laptop-puzzles/build/vector_tail
./laptop-puzzles/build/pinned_lifetime
./laptop-puzzles/build/cross_stream_order
./laptop-puzzles/build/allocation_size
./laptop-puzzles/build/transpose_bank_conflict
```

P05 is schedule-dependent. A run that prints only fresh values does not prove that the two streams have an ordering dependency.

P07 is a performance puzzle. Correct output does not mean the shared-memory access pattern is efficient. Timing is hardware- and clock-state-dependent; compare repeated runs and profiler counters, not one timing sample.

P08 requires Windows, WinDbg and a real dump for real diagnosis. Its included transcript is explicitly synthetic and must not be cited as a real crash.

## Rules for every run

Record the exact command, source commit, compiler, PTXAS, driver, GPU, launch dimensions, input, expected result, actual result, sanitizer output, repeat count and controls. Do not write "reproduced" for an upstream bug: these are original exercises. Record only what your local run proves.

No kernel module, firmware, BIOS, registry, driver, voltage, clock or power-limit changes are required. Do not run as root. Do not use a production GPU workload as a test target.

## Progress

Use the [progress ledger](PROGRESS.md) to record builds, runs, outputs and unresolved evidence.

## Exercise order

P01–P03 test indexing and reduction arithmetic. P04–P05 test asynchronous ownership and ordering. P06 tests allocation arithmetic without allocating the large buffer. P07 tests performance reasoning. P08 tests evidence discipline in WinDbg.

Each puzzle has a separate worksheet. No answer key or repair implementation is included.
