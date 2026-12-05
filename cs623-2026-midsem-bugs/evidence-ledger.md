# Evidence ledger

Inspection date: 2026-12-05. Source links are pinned where a commit SHA was available.

| Q | Primary evidence inspected | What it establishes | What it does not establish |
|---|---|---|---|
| Q1 | NVIDIA CUDA 13.2 Update 2 release notes and CUDA Features Archive; exam PDF | Compiler reconvergence failure is documented; it needs nested divergence and elided convergence; exam else-if can form nested control flow | Does not prove the compiler emits the triggering pattern for the exam code |
| Q2 | NVIDIA CUDA Programming Guide; OpenCV issue 31260 and pinned reduction headers | Pre-Volta warp lockstep can block fine-grained waiting; Volta ITS changes per-thread progress; OpenCV has a reported missing-warp-sync race | Does not prove the exam's exact final k values or an identical race |
| Q3 | Accel-Sim issue 139, full comments, current gpu-cache.cc and gpu-cache.h | A tag-array-wide dirty ratio can reject every victim in one set; maintainer confirmed the mismatch | Exact public revision containing the stated V2.0.0 per-set fix remains unverified |
| Q4 | LLVM issue 232801 and original mailing-list report | NVPTX emits atom.local; PTXAS rejects it for sm_75 with reported LLVM/PTXAS versions | Does not alter the exam's storage-instance counts |
| Q5 | GPGPU-Sim issue 323, mem_latency_stat.cc and full repository search for totalbankaccesses | Integer division before ceil undercounts sectors; totalbankaccesses is allocated/read with no increment found | Does not prove real GPU hardware miscounts DRAM transactions |
| Q6 | TensorRT-LLM issue 19954, full comments, PR 20014 and changed source | Unequal loop trip counts can cause block collectives to be reached out of step; wrong scales were measured | Exam's stride loop has a uniform loop condition and a barrier outside the if |
| Q7 | PyTorch issue 202950, comments and PR 206620 | Narrow rows waste work and bandwidth; reported A100/H100 measurements and a row-packing PR exist | Not a wrong-result bug and not a GTX 1650 measurement |

## Important qualifications

1. Q1's else-if is a nested if in the outer else. The source can expose two divergence levels if a warp contains values from all three ranges. Compiler output must still be checked. CUDA 13.2 Update 2 says the compiler defect was present since CUDA 12.8 and fixed in that update. The current Features Archive uses a different tracking identifier for the same described failure mechanism; both references are retained.
2. Q2's exam code uses a shared counter with k++. The counter update is not atomic in the pasted C program. The OpenCV race is a separate shared-memory reduction case. Do not transfer its exact results to Q2.
3. Q3's issue is closed, but the maintainer's fix statement conflicts with the inspected public dev source. Do not mark the public source fixed without finding the per-set implementation.
4. Q5's two accounting defects are independent. Fixing the integer division would not by itself add an increment to totalbankaccesses.
5. Q6's exam barrier is reached by all threads at the start of each iteration. The TensorRT case has a block collective inside a per-thread loop with unequal trip counts.
6. Q7 is explicitly labelled an enhancement upstream. It is included as a performance case only.
7. No GPU reproducer or full simulator run has been executed on the user's laptop. Upstream measurements are not local results.

## Research boundaries

- Issue bodies, relevant comments, changed files and source code were inspected; titles were not treated as proof.
- Q3's exact per-set fix commit remains unresolved.
- No full history bisect was completed for all cases.
- The reproducer pack contains source and commands, not claimed run results.
