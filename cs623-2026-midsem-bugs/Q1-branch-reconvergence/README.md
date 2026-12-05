# Q1 — branch divergence and compiler reconvergence

Exam anchor: PDF page 1, question 1. The exam code is one if / else-if / else selection chain over 32 elements.

Case: NVIDIA CUDA compiler issue 6156910.

Primary source: https://docs.nvidia.com/cuda/cuda-features-archive/

NVIDIA states that the defect was present since CUDA 12.8. Compiler-inserted thread reconvergence could fail and leave stale or corrupted register values. The documented trigger requires two or more nested levels of thread divergence and elided convergence instructions. NVIDIA lists the issue under CUDA 13.3 resolved issues.

Numerical constraints from the source:
- Nested divergence levels required: at least 2.
- Exam Q1 branch structure: one if / else-if / else chain; no nested if inside the branch body.
- User's recorded toolkit: CUDA 12.4.
- CUDA 12.4 predates the documented introduction in 12.8.

Fit: RELATED TOPIC, NOT AN EXACT TRIGGER. This compiler defect is a real branch/reconvergence bug, but it does not establish that the exam's exact kernel triggers it. The user's recorded CUDA 12.4 toolchain is also outside the reported affected range.

Do not claim local exposure. Do not use this as evidence that predication is incorrect. The case demonstrates that a compiler's reconvergence handling can fail under a narrower nested-control-flow condition.

Evidence:
- NVIDIA CUDA Features Archive, CUDA 13.3 resolved issues, issue 6156910: https://docs.nvidia.com/cuda/cuda-features-archive/
- Exam PDF: https://www.cse.iitk.ac.in/users/cs623/2026Autumn/midsem.pdf

Status: NVIDIA-documented and resolved in the CUDA 13.3 release section.
Local status: NOT REPRODUCED. The exact exam program does not meet the published trigger, and CUDA 12.4 predates the reported defect.
