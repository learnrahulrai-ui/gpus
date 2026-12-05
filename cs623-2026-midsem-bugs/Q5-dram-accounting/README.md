# Q5 — DRAM traffic accounting can undercount or report zero

Exam anchor: PDF page 2, question 5. It compares 40 floating-point operations and 10 32-bit global-memory accesses per thread against 200 GFLOPS and 100 GB/s, with caches ignored.

Case: GPGPU-Sim issue 323.

Issue: https://github.com/gpgpu-sim/gpgpu-sim_distribution/issues/323
Inspected source:
- https://github.com/gpgpu-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/mem_latency_stat.cc#L289-L311
- https://github.com/gpgpu-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/mem_latency_stat.cc#L165-L205
- https://github.com/gpgpu-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/mem_latency_stat.cc#L440-L450

Defect A — integer division happens before ceil.

The source evaluates ceil(data_size / dram_atom_size). Both operands are unsigned integers. C++ performs integer division first.

Concrete arithmetic:
- Transfer size = 8 bytes.
- DRAM atom = 16 bytes.
- Integer division: 8 / 16 = 0.
- ceil(0) = 0.
- Correct mathematical sector count: ceil(8 / 16) = 1.

The issue reporter observed bank counters staying at zero for non-zero accesses when the DRAM atom size was increased. The source still contains the expression in the inspected public dev blob.

Defect B — totalbankaccesses has no increment in the indexed source.

The source allocates totalbankaccesses and later reads it for reporting. A full repository code search found references for its declaration, allocation and read, but no increment. The issue author separately reported that total DRAM accesses always printed as zero. This is a second accounting defect, distinct from the integer-division bug.

Fit: DIRECTLY RELEVANT TO MEMORY-TRAFFIC MEASUREMENT. These are simulator-statistics defects. They do not prove that a real GPU misclassifies a kernel as memory-bound or compute-bound.

The staged C++ program demonstrates the integer-division error. It does not replace a full GPGPU-Sim counter reproduction.

Status: issue 323 is open in the inspected record. The inspected source still contains defect A. The no-increment finding for defect B is based on the indexed source search.

Local status: arithmetic test staged; not compiled or run. Full simulator test remains pending.
