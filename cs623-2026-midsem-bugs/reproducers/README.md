# CS623 bug reproducer pack

These programs reproduce the reported bug mechanisms or collect evidence. They do not answer the exam questions.

No command in this pack has been run on the user's laptop. Build output and run logs must be committed separately.

## Q1 — inspect the exam branch code

File: [branch_probe.cu](../Q1-branch-reconvergence/branch_probe.cu)

```sh
nvcc -O3 -arch=sm_75 -cubin ../Q1-branch-reconvergence/branch_probe.cu -o branch_probe.cubin
cuobjdump --dump-sass branch_probe.cubin
nvcc -O3 -arch=sm_75 -ptx ../Q1-branch-reconvergence/branch_probe.cu -o branch_probe.ptx
```

The recorded CUDA 12.4 toolkit predates the compiler defect. The source is for examining branch lowering. It is not a reproduction of NVIDIA's compiler bug.

## Q2 — OpenCV-style warp shared-memory race

File: [opencv_its_race.cu](../Q2-independent-thread-scheduling/opencv_its_race.cu)

```sh
nvcc -O2 -arch=sm_75 -lineinfo ../Q2-independent-thread-scheduling/opencv_its_race.cu -o opencv_its_race
compute-sanitizer --tool racecheck --racecheck-report hazard ./opencv_its_race
```

The initial __syncthreads() ensures all input values are written before the reduction begins. The reduction stages still have no warp barriers. Racecheck output is the main evidence; a wrong numerical result is not guaranteed on every run.

## Q3 — set-local victim eligibility model

File: [dirty_set_model.cpp](../Q3-cache-replacement/dirty_set_model.cpp)

```sh
g++ -std=c++17 -O2 -Wall -Wextra -Wconversion ../Q3-cache-replacement/dirty_set_model.cpp -o dirty_set_model
./dirty_set_model
```

This isolates the predicate described in Accel-Sim issue 139. It is not a full GPGPU-Sim reproduction.

## Q4 — NVPTX local atomic code generation

File: [cmpxchg_local.ll](../Q4-local-shared-storage/cmpxchg_local.ll)

```sh
llc -O2 -mcpu=sm_75 -mattr=+ptx78 ../Q4-local-shared-storage/cmpxchg_local.ll -o cmpxchg_local.ptx
ptxas -arch=sm_75 cmpxchg_local.ptx -o /dev/null
```

The upstream report used LLVM 23.1.1 and PTXAS 13.4. Older local toolchains may not emit the same PTX.

## Q5 — integer division before ceil

File: [ceil_integer_division.cpp](../Q5-dram-accounting/ceil_integer_division.cpp)

```sh
g++ -std=c++17 -O2 -Wall -Wextra -Wconversion ../Q5-dram-accounting/ceil_integer_division.cpp -o ceil_integer_division
./ceil_integer_division
```

This checks the C++ arithmetic expression. It does not run GPGPU-Sim or test the second totalbankaccesses defect.

## Q6 — TensorRT-LLM per-token global-scale issue

File: [test_fp4_scale.py](../Q6-reduction-barriers/test_fp4_scale.py)

```sh
python3 ../Q6-reduction-barriers/test_fp4_scale.py
```

Requires a TensorRT-LLM build that registers torch.ops.trtllm.calculate_nvfp4_global_scale and a supported CUDA GPU. The upstream test used A100; do not assume the GTX 1650 is supported.

## Q7 — narrow-row RMSNorm bandwidth

File: [bench_narrow_rows.py](../Q7-bandwidth-utilization/bench_narrow_rows.py)

```sh
python3 ../Q7-bandwidth-utilization/bench_narrow_rows.py
```

Requires CUDA-enabled PyTorch with torch.nn.functional.rms_norm. It allocates a fixed 126-million-element fp16 input by default. Reduce NUMEL in the file if VRAM is insufficient. The measured bandwidth assumes one input read and one output write.

## Run log format

Do not label a case reproduced without a log containing:
- date and machine;
- exact commands;
- tool versions;
- source commit;
- output and expected output;
- sanitizer report where relevant.
