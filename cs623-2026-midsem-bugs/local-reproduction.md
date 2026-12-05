# Local reproduction plan and progress

Recorded laptop baseline:
- GPU: NVIDIA GeForce GTX 1650, TU117, compute capability sm_75, 4 GiB VRAM.
- Driver: 580.178.04.
- CUDA Toolkit: 12.4.
- CPU: AMD Ryzen 5 4600H.
- Operating system: Ubuntu 26.04.1 LTS.

These values are the recorded baseline, not a fresh hardware query during this commit.

## Compatibility by case

| Q | First local action | Laptop suitability | Main blocker |
|---|---|---|---|
| Q1 | Compare the published nested-divergence trigger with the exam's one-level branch chain | No useful reproduction with current code/toolkit | CUDA 12.4 predates the 12.8-introduced issue; exam code lacks nested levels |
| Q2 | Build a minimal copy of the OpenCV warp reduction and run Compute Sanitizer racecheck | Architecture matches sm_75 | Need to stage the standalone source and confirm behavior with CUDA 12.4 |
| Q3 | Build the affected GPGPU-Sim/Accel-Sim revision on CPU; configure dirty-line threshold and a set-local dirty pattern | CPU-only simulator; laptop suitable | Exact affected revision and original DeepBench workload not established |
| Q4 | Run the LLVM IR reproducer through llc and ptxas | sm_75 target matches | Report requires LLVM 23.1.1 and PTXAS 13.4; current CUDA 12.4 is not the reported toolchain |
| Q5 | Build GPGPU-Sim; use a DRAM atom size larger than a memory transfer; inspect bank counters | CPU-only simulator; laptop suitable | Need exact config and regression test |
| Q6 | Extract the reported block-reduction kernel and compare per-token output with a CPU reference | Standalone CUDA test may be possible | Reported validation uses A100 / RTX 5090; source extraction not staged |
| Q7 | Benchmark RMSNorm for widths 16, 32, 64, 128 and 1024 with fixed element count | GTX 1650 can run a smaller workload | PyTorch build/version and GPU bandwidth differ from A100/H100 report |

## First commands: record the actual local environment

Run these before any reproduction and save the output with the test:
- nvcc --version
- nvidia-smi
- compute-sanitizer --version
- clang --version
- llc --version
- ptxas --version

Do not infer the active compiler from the installed driver version.

## Required evidence for a completed reproduction

Record all of:
- exact repository commit or release;
- exact source file and line range;
- compiler, PTXAS, driver and OS versions;
- GPU name and compute capability;
- exact input and launch dimensions;
- expected result;
- actual result;
- sanitizer output or simulator log;
- repeated-run count;
- whether the failure occurs before and after the upstream fix.

## Pending

- Q1: no need to build the exact exam kernel as a reproduction of issue 6156910; first create a separate nested-divergence compiler test only if the relevant toolkit is available.
- Q2: stage a minimal reproducer from the pinned OpenCV source and run racecheck on sm_75.
- Q3: find the exact commit that implements the maintainer's per-set dirty-ratio fix; reconcile it with current dev source before running.
- Q4: obtain a compatible LLVM 23.1.1 / PTXAS 13.4 toolchain before attempting the reported command.
- Q5: construct a minimal simulator config and verify the counter for 8-byte and 16-byte transfer/atom combinations.
- Q6: stage the issue's exact n=12288 and n=8192 cases; preserve the distinction between reported A100/RTX5090 runs and local sm_75 results.
- Q7: benchmark a smaller fixed-size workload on GTX 1650; do not compare its result directly to the A100/H100 numbers without reporting hardware.

Completed in this commit: seven distinct cases mapped; seven case notes written; evidence limits recorded. Local reproductions completed: 0.
