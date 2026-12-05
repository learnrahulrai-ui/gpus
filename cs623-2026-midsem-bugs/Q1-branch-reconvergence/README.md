# Q1 — branch divergence and compiler reconvergence

Exam anchor: PDF page 1, question 1. Each of the 32 threads processes one integer:

```cpp
if (x[i] < 0)       ++x[i];
else if (x[i] < 10) x[i] += 10;
else                --x[i];
```

The else-if contains a second if inside the first else. If a warp contains negative values, values from 0 through 9, and values of 10 or more, the outer test partitions the warp and the second test partitions the threads in the outer else. The source therefore has a possible two-level divergence structure. It is not safe to label this as only one level.

Case: NVIDIA compiler reconvergence defect.

Primary sources:
- CUDA 13.2 Update 2 release notes: https://docs.nvidia.com/cuda/archive/13.2.2/cuda-toolkit-release-notes/index.html#resolved-issues
- CUDA Features Archive: https://docs.nvidia.com/cuda/cuda-features-archive/
- Exam PDF: https://www.cse.iitk.ac.in/users/cs623/2026Autumn/midsem.pdf

NVIDIA says a compiler issue present since CUDA 12.8 could fail to reconverge threads and leave stale or corrupted register values. The stated condition is at least two nested levels of divergence and compiler-elided convergence instructions. NVIDIA says kernels with only one divergence level are unaffected. CUDA 13.2 Update 2 lists the fix. The 13.2 Update 2 release notes identify this compiler defect as [6111901]. The current Features Archive uses [6156910] for a matching description. The documentation does not explain the identifier difference, so both are recorded rather than assumed to be identical.

Fit: POTENTIAL STRUCTURAL MATCH. The exam's else-if chain can create nested divergence, but source syntax alone does not prove that the compiler emits the affected reconvergence pattern. The supplied probe lets the compiler output be inspected. It does not claim that the exam code reproduces the compiler defect.

Recorded laptop toolkit: CUDA 12.4. The defect is documented as introduced in CUDA 12.8, so the recorded toolkit predates the affected range. The GTX 1650 architecture does not by itself establish exposure.

Local status: NOT REPRODUCED. No compiler output or SASS from the user's laptop has been collected.
