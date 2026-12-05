# IIT Kanpur CS623 — 19 September 2026 mid-semester: seven separate bug studies

Source exam: https://www.cse.iitk.ac.in/users/cs623/2026Autumn/midsem.pdf

These are public engineering bug and performance case studies mapped to the seven exam questions. They are not exam answers. A related defect is not automatically a reproducer for the exact exam code.

## Question map

| Question | Actual subject in the PDF | Case study | Match |
|---|---|---|---|
| Q1 | Branch divergence and predication | NVIDIA compiler reconvergence defect | Potential structural match; generated code must be inspected |
| Q2 | Shared flags, spin waiting and independent thread scheduling | OpenCV CUDA warp-reduction race | Same Volta-era warp-synchrony failure class; different kernel |
| Q3 | L1 misses under LRR, GTO and two-level LRR | Accel-Sim dirty-victim eligibility deadlock | Cache-model failure; not a scheduler comparison |
| Q4 | Local-variable and shared-variable storage instances | LLVM NVPTX invalid atom.local code generation | Local-address-space compiler defect; not a copy-count defect |
| Q5 | Compute-bound versus memory-bound | GPGPU-Sim DRAM accounting defects | Directly affects simulator traffic statistics |
| Q6 | Shared-memory reduction and warp divergence | TensorRT-LLM block-reduction barrier defect | Same collective/barrier failure class; exam loop is different |
| Q7 | Warps needed to hide memory latency and use bandwidth | PyTorch narrow-row RMSNorm under-utilization | Performance case, not a correctness bug |

## Corrections from the source re-check

- Q1 uses if / else-if / else. The second if is nested in the outer else. A warp with values in all three ranges can therefore encounter two levels of divergent control flow. The NVIDIA compiler defect is a potential match, not a proven trigger: its exact condition also depends on the generated reconvergence instructions.
- Q2 is a token-passing spin loop over x[i], with a shared k. NVIDIA documents why implicit warp lockstep can deadlock fine-grained waiting code on pre-Volta GPUs and why Volta's independent thread scheduling changes that behavior.
- Q3 is an L1 cache-miss and scheduler question. The Accel-Sim report is about cache victim eligibility. Its maintainer said a per-set fix was planned for V2.0.0, but the inspected public dev source still contains the tag-array-wide ratio. The public fix status is unresolved.
- Q4 asks for storage-instance counts. The LLVM case is about invalid atomic instruction selection for thread-local memory. It does not change the exam's storage-count rules.
- Q5 has two separately visible accounting defects: integer division before ceil, and totalbankaccesses being allocated/read without an increment found in the indexed source.
- Q6 places __syncthreads() at the start of each loop pass, outside the conditional update. The TensorRT-LLM defect instead calls a block collective inside a loop with unequal per-thread trip counts. Do not claim the exam kernel has that same defect.
- Q7 is a bandwidth-utilization calculation. PyTorch labels the narrow-row report as an enhancement, not a wrong-result bug.

## Case files

- [Q1 — branch reconvergence](Q1-branch-reconvergence/README.md)
- [Q2 — independent thread scheduling](Q2-independent-thread-scheduling/README.md)
- [Q3 — cache replacement and progress](Q3-cache-replacement/README.md)
- [Q4 — local versus shared storage](Q4-local-shared-storage/README.md)
- [Q5 — DRAM traffic accounting](Q5-dram-accounting/README.md)
- [Q6 — reduction and block barriers](Q6-reduction-barriers/README.md)
- [Q7 — memory latency and bandwidth](Q7-bandwidth-utilization/README.md)
- [Reproducer pack and exact commands](reproducers/README.md)
- [Evidence ledger](evidence-ledger.md)
- [Local reproduction plan](local-reproduction.md)

## Research status

Seven separate cases have source or issue evidence. Reproducer source files are staged. No GPU or full-simulator reproduction is claimed. See each case's compatibility limits and the run log requirement in the reproduction guide.
