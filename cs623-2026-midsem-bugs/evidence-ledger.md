# Evidence ledger

Date of inspection: 2026-12-05.

| Q | Primary evidence inspected | What it proves | What it does not prove | Confidence |
|---|---|---|---|---|
| Q1 | NVIDIA CUDA Features Archive, CUDA 13.3 resolved issues, 6156910 | Compiler reconvergence failure is documented; nested divergence condition; issue listed as resolved | Does not prove the exam's single branch chain triggers it | DIRECT |
| Q2 | OpenCV issue 31260; pinned warp.hpp and warp_reduce.hpp source | Shared-memory warp reduction lacks stage synchronization in the inspected code; issue describes sm_70+ race | Does not prove Q2's x/k program has identical outcomes | SUPPORTED |
| Q3 | Accel-Sim issue 139 and maintainer comments; current gpu-cache.cc lines 288–295 | Dirty-line victim eligibility can fail to find a victim; maintainer describes a per-set fix | The claimed V2.0.0 fix does not match the inspected current source expression | DISPUTED |
| Q4 | LLVM issue 232801 and llvm-bugs mailing-list copy | NVPTX emits atom.local; PTXAS rejects it for sm_75 with reported toolchain | Does not alter the exam's local/shared storage instance count | DIRECT |
| Q5 | GPGPU-Sim issue 323 and mem_latency_stat.cc lines 289–311 | ceil is applied after unsigned integer division in the inspected source | Does not prove a real GPU miscounts DRAM transactions | DIRECT |
| Q6 | TensorRT-LLM issue 19954, comments and PR 20014 | Non-uniform loop trip counts reach a block collective a different number of times; wrong output measured | Does not show the exam's uniform stride loop has that defect | SUPPORTED |
| Q7 | PyTorch issue 202950 and PR 206620 | Narrow-row kernel wastes work and reports low bandwidth; concrete A100/H100 measurements | Not a correctness defect; not a GTX 1650 measurement | DIRECT for reported performance; not a bug |

## Contradictions and limits

1. Q1: the NVIDIA compiler issue requires at least two nested divergence levels. The exam's if / else-if / else chain is not nested. The user's recorded CUDA 12.4 predates the documented issue introduction in 12.8.
2. Q3: the maintainer says the dirty-ratio issue was fixed for V2.0.0 by tracking the ratio per set. The inspected public dev source still divides m_dirty by m_nset × m_assoc. The exact source revision containing the fix has not been found.
3. Q6: the exam's __syncthreads() is outside the if branch and is reached by all threads in each loop pass. TensorRT's failure has a collective inside a loop with unequal per-thread trip counts.
4. Q7: PyTorch labels the issue enhancement / technically not a bug. It is included as a performance case only.
5. None of these records is a reproduction on the user's laptop. An upstream issue's reported measurements are not local test results.

## Research boundaries

- Blogs and influencer posts were not used as primary evidence.
- Issue titles were treated as discovery leads; issue bodies, relevant comments and source files were inspected.
- No mailing-list chain beyond the LLVM original message was needed for the selected LLVM claim; further replies remain pending.
- No full source-history bisect was performed for all seven cases.
- No GPU tests or simulator runs were executed for this commit.
