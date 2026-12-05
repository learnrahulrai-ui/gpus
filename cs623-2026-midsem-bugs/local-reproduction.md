# Local reproduction plan and progress

Recorded laptop baseline (not freshly queried during this commit):
- GPU: NVIDIA GeForce GTX 1650, TU117, compute capability sm_75, 4 GiB VRAM.
- Driver: 580.178.04.
- CUDA Toolkit: 12.4.
- CPU: AMD Ryzen 5 4600H.
- OS: Ubuntu 26.04.1 LTS.

## Staged tests and compatibility

| Q | File | What it checks | Laptop status |
|---|---|---|---|
| Q1 | Q1-branch-reconvergence/branch_probe.cu | Compile the exact if/else-if branch structure and inspect generated code | CUDA 12.4 predates the compiler defect introduced in 12.8; no defect reproduction expected with the recorded toolkit |
| Q2 | Q2-independent-thread-scheduling/opencv_its_race.cu | OpenCV-style shared-memory warp reduction race | sm_75 is in the reported sm_70+ range; reported compiler was 12.8, laptop has 12.4 |
| Q3 | Q3-cache-replacement/dirty_set_model.cpp | Isolate tag-array ratio versus set-local victim selection | CPU-only logic model; full simulator source revision still unresolved |
| Q4 | Q4-local-shared-storage/cmpxchg_local.ll | NVPTX emits an atomic in local address space | Report uses LLVM 23.1.1 and PTXAS 13.4; recorded CUDA 12.4 does not match |
| Q5 | Q5-dram-accounting/ceil_integer_division.cpp | Show integer division occurs before ceil | CPU-only test; full simulator counter test still pending |
| Q6 | Q6-reduction-barriers/test_fp4_scale.py | Run TensorRT-LLM's per-token scale case against a float64 reference | Upstream used A100 / RTX 5090; local TensorRT-LLM and GPU support are not established |
| Q7 | Q7-bandwidth-utilization/bench_narrow_rows.py | Measure RMSNorm bandwidth for row widths 16, 32, 64, 128 and 1024 | GTX 1650 can run a smaller benchmark if the installed PyTorch build provides CUDA RMSNorm |

## Run commands

See [the reproducer pack](reproducers/README.md). First record the actual local versions:

```sh
nvcc --version
nvidia-smi
compute-sanitizer --version
clang --version
llc --version
ptxas --version
```

Do not infer the active compiler version from the NVIDIA driver version.

## Required run record

For every completed test, save:
- exact source commit and source file;
- compiler, PTXAS, driver and OS versions;
- GPU name and compute capability;
- launch dimensions and input;
- expected output;
- actual output;
- sanitizer or simulator output;
- number of repeated runs;
- whether the failure is present before and absent after the upstream fix.

## Current status

Reproducer source files are staged. No commands have been run on the user's laptop. No GPU test or full GPGPU-Sim run is marked complete.
