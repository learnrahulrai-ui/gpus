# Q2 — independent thread scheduling and shared-memory ordering

Exam anchor: PDF page 1, question 2. The code spins on x[i], increments shared k, writes x[i] = 1, then clears x[(i + 1) % 32]. The question compares possible final k values with and without independent thread scheduling.

Case: OpenCV CUDA issue 31260.

Issue: https://github.com/opencv/opencv/issues/31260

Pinned source files:
- https://github.com/opencv/opencv/blob/627ac362387ffdc8cbfd1a6815c755d90da46aa3/modules/core/include/opencv2/core/cuda/warp.hpp#L106-L123
- https://github.com/opencv/opencv/blob/627ac362387ffdc8cbfd1a6815c755d90da46aa3/modules/core/include/opencv2/core/cuda/warp_reduce.hpp#L55-L71

The reported warp reduction uses volatile shared-memory pointers and cross-lane read/modify/write stages. The source has no __syncwarp() between those stages. The report identifies RAW/WAR hazards on Volta and newer GPUs with independent thread scheduling. Lanes can observe a shared-memory stage before the producing lane has completed its write.

Hardware relation:
- Reported architecture condition: sm_70 and newer.
- User's GPU: GTX 1650, sm_75.
- Reported issue environment: NVCC 12.8, sm_89, NVIDIA L40.
- User's recorded toolkit: CUDA 12.4.

Fit: DIRECTLY RELATED TO THE ASSUMPTION TESTED BY Q2, but it is a different kernel. Q2's shared x and k state is not OpenCV's reduction buffer. Do not transfer OpenCV's exact output or race count to Q2.

Status: issue open in the inspected GitHub record. The issue body contains source locations and a CUDA reproducer; no independent run was performed for this repository entry.

Local status: ARCHITECTURE MATCHES (sm_75); exact toolchain and reproducer still need validation. Compute Sanitizer racecheck is the relevant first check once a standalone reproducer is staged.
