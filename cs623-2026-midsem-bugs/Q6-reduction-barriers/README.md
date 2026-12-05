# Q6 — a block reduction inside a non-uniform loop can mismatch barriers

Exam anchor: PDF page 3, question 6. The kernel copies one input per thread into shared memory, then loops over stride = 1, 2, 4, ... . __syncthreads() is before the if condition; the if only guards the addition.

Case: TensorRT-LLM issue 19954.

Issue: https://github.com/NVIDIA/TensorRT-LLM/issues/19954
Fix proposal / regression tests: https://github.com/NVIDIA/TensorRT-LLM/pull/20014

The reported kernel calls blockReduceMaxV2(), which contains __syncthreads(), from inside a per-thread vector loop. The loop trip count differs between threads for certain hidden sizes. Some threads enter the block collective more times than others. The barrier generations then no longer represent the same reduction, and values from different tokens can mix.

Concrete reported case:
- Input shape: 512 × 12288, bfloat16.
- Vector width: 8 values.
- Vector count per token: 12288 / 8 = 1536.
- Block size: 1024 threads.
- 1536 = 1024 + 512.
- 512 threads execute 2 loop iterations.
- 512 threads execute 1 loop iteration.
- The block reduction inside the loop is therefore reached a different number of times by different threads.
- The issue report measured 301–318 incorrect tokens out of 512 on an A100.
- An independent reproducer reported 295–323 incorrect tokens out of 512 on an RTX 5090.

The issue is open. PR 20014 is also open in the inspected GitHub record; do not describe it as merged.

Fit: REDUCTION / BLOCK-BARRIER CORRECTNESS. The exam's own kernel has a different structure: all threads execute the same stride loop, and the barrier is before the conditional update. This TensorRT case is not evidence that the exam kernel has the same barrier defect.

Local status: NOT REPRODUCED. The reported runs use A100 and RTX 5090. A source-extracted minimal reproducer has not been staged or run on the user's GTX 1650.
