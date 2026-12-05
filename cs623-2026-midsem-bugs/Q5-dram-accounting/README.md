# Q5 — integer division before ceil corrupts DRAM traffic statistics

Exam anchor: PDF page 2, question 5. It compares 40 floating-point operations and 10 32-bit global-memory accesses per thread against 200 GFLOPS and 100 GB/s, with caches ignored.

Case: GPGPU-Sim issue 323, erroneous totalbankreads calculation.

Issue: https://github.com/gpgpu-sim/gpgpu-sim_distribution/issues/323
Source:
https://github.com/gpgpu-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/mem_latency_stat.cc#L289-L311

The source computes ceil(mf->get_data_size() / dram_atom_size). The issue report identifies both operands as unsigned values. Integer division happens before ceil receives the result.

Concrete arithmetic:
- Data size = 8 bytes.
- DRAM atom size = 16 bytes.
- Integer division: 8 / 16 = 0.
- ceil(0) = 0.
- Mathematical sector count: ceil(8 / 16) = ceil(0.5) = 1.

The source uses this calculation for per-controller traffic and bank read/write counters. The issue reporter observed zero bank accesses under configurations where accesses were present and found the integer-division-before-ceil cause.

Fit: MEMORY-TRAFFIC ACCOUNTING. This is a simulator statistics defect. It does not show that a real GPU misclassifies a kernel as memory-bound or compute-bound.

Status: issue open in the inspected GitHub record. The inspected dev source still contains the expression.

Local status: CPU simulator reproduction is possible in principle; no run was executed. A controlled test must vary dram_atom_size so a non-zero transfer is smaller than one atom, then compare the counter with the expected rounded-up sector count.
