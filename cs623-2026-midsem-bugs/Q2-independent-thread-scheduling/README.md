# Q2 — independent thread scheduling and shared-state progress

Exam anchor: PDF page 1, question 2. Each lane waits while x[i] == 1, increments shared k, sets its own flag, and clears the next lane's flag. The initial array contains at least one zero and at least one one.

Official architecture sources:
- CUDA 13.4 Programming Guide, Independent Thread Scheduling: https://docs.nvidia.com/cuda/archive/13.4.2/cuda-programming-guide/03-advanced/advanced-kernel-programming.html
- CUDA 12.6 Programming Guide, Independent Thread Scheduling: https://docs.nvidia.com/cuda/archive/12.6.1/cuda-c-programming-guide/index.html
- Volta tuning guide: https://docs.nvidia.com/cuda/archive/13.4.2/volta-tuning-guide/index.html

NVIDIA documents that pre-Volta warps share a program counter. Threads in different divergent states cannot signal each other, so fine-grained waiting or lock-based algorithms can deadlock. Volta and newer GPUs maintain per-thread execution state and can schedule a thread at sub-warp granularity. This is the architecture change the exam asks about.

Concrete codebase case: OpenCV CUDA issue 31260.

Issue: https://github.com/opencv/opencv/issues/31260

Pinned source:
- https://github.com/opencv/opencv/blob/627ac362387ffdc8cbfd1a6815c755d90da46aa3/modules/core/include/opencv2/core/cuda/warp.hpp#L106-L123
- https://github.com/opencv/opencv/blob/627ac362387ffdc8cbfd1a6815c755d90da46aa3/modules/core/include/opencv2/core/cuda/warp_reduce.hpp#L55-L71

The reported reduction exchanges values through volatile shared memory without warp synchronization between stages. The issue includes a standalone CUDA reproducer and Compute Sanitizer output reporting 1,584 warnings, including 100 displayed hazards, on an L40 (sm_89) with NVCC 12.8. The report is still open in the inspected record; the result has not been independently reproduced here.

Laptop relation:
- GTX 1650 compute capability: sm_75.
- The issue's stated affected range: sm_70 and newer.
- Reported compiler: CUDA 12.8.
- Recorded laptop compiler: CUDA 12.4.

Fit: SAME UNDERLYING WARP-SYNCHRONY FAILURE CLASS, DIFFERENT KERNEL. The OpenCV issue proves that old assumptions about implicit lane ordering can create real shared-memory hazards on Volta+. It does not establish the exact possible values of the exam's k, nor does it prove that the exam code has the same race. The exam's shared k++ also needs separate analysis because it is a non-atomic shared update.

The staged reproducer includes an initial block barrier so that the race check focuses on the missing ordering between reduction stages. It is not the exam program.

Local status: NOT RUN. The architecture matches; the issue's reported CUDA 12.8 environment differs from the recorded CUDA 12.4 toolkit.
