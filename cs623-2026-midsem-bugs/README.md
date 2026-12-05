# IIT Kanpur CS623 — 19 September 2026 mid-semester: seven separate bug studies

Source exam: https://www.cse.iitk.ac.in/users/cs623/2026Autumn/midsem.pdf

This folder maps one distinct public engineering failure to each of the seven exam questions. These are bug case studies, not answers to the exam. A related bug is not automatically a reproducer for the exact exam code.

## Correct question map

| Exam question | Actual subject in the PDF | Separate case study | Fit |
|---|---|---|---|
| Q1 | One-level if / else-if / else branch divergence; predication | NVIDIA compiler reconvergence issue 6156910 | Related topic; exact exam code does not meet the reported nested-divergence trigger |
| Q2 | Shared state and independent thread scheduling | OpenCV CUDA warp-reduction shared-memory race, issue 31260 | Directly related to the warp-lockstep assumption; different kernel |
| Q3 | L1 cache misses under LRR, GTO and two-level LRR | Accel-Sim cache replacement deadlock, issue 139 | Cache replacement failure; not a GTO/LRR result |
| Q4 | Number of local-variable copies and shared-variable copies | LLVM NVPTX emits invalid atom.local, issue 232801 | Local-address-space compiler defect; not a copy-count defect |
| Q5 | Memory-bound versus compute-bound using FLOPs and bandwidth | GPGPU-Sim DRAM counter integer-division bug, issue 323 | Directly related to memory-traffic measurement; simulator statistics only |
| Q6 | Warp divergence in a shared-memory reduction | TensorRT-LLM block-reduction barrier bug, issue 19954 | Directly related to reduction/barrier correctness; exact exam loop is different |
| Q7 | Concurrent warps needed to cover memory latency and saturate bandwidth | PyTorch narrow-row RMSNorm bandwidth under-utilization, issue 202950 | Performance case, not a correctness bug; upstream labels it enhancement |

## Important corrections

- The PDF has three pages and seven questions. Page 0 identifies CS623, Semester 2026-27-I; the page 1 running header says Semester 2025-26-I. The header mismatch is recorded, not silently corrected.
- Q2 is the shared-variable loop using x[i], k++, and the next x element. It is not a warp-reduction question.
- Q3 is the cache-miss comparison between LRR, GTO and two-level LRR. The Accel-Sim issue below is a cache-victim eligibility deadlock, not a scheduler comparison.
- Q4 asks for storage-instance counts. The LLVM issue below concerns invalid code generation for an atomic operation on thread-local memory.
- Q6 places __syncthreads() before the conditional update. The TensorRT issue has a block collective inside a loop whose trip count differs between threads. Do not claim that the exam kernel has that same defect.
- Q7 is a bandwidth-utilization calculation. The PyTorch case is explicitly classified upstream as an enhancement, not a correctness bug.

## Case files

- [Q1 — branch reconvergence](Q1-branch-reconvergence/README.md)
- [Q2 — independent thread scheduling](Q2-independent-thread-scheduling/README.md)
- [Q3 — cache replacement and progress](Q3-cache-replacement/README.md)
- [Q4 — local versus shared storage](Q4-local-shared-storage/README.md)
- [Q5 — DRAM traffic accounting](Q5-dram-accounting/README.md)
- [Q6 — reduction and block barriers](Q6-reduction-barriers/README.md)
- [Q7 — memory latency and bandwidth](Q7-bandwidth-utilization/README.md)
- [Evidence ledger](evidence-ledger.md)
- [Local reproduction plan](local-reproduction.md)

## Status

Research status: seven distinct cases located; seven issue/source trails inspected to different depths; zero reproductions executed on the user's laptop. Each case states what is directly verified and what remains pending. Do not mark a case reproduced until a run log, exact tool versions, GPU model, input, expected output and actual output are committed.
