# Q7 — narrow rows can waste bandwidth despite large total data

Exam anchor: PDF page 3, question 7. It gives 1640 MHz, 328 GB/s and 800-cycle memory latency, then asks for concurrent warps needed to use the bandwidth.

Case: PyTorch issue 202950, narrow-row RMSNorm under-utilizes memory bandwidth.

Issue: https://github.com/pytorch/pytorch/issues/202950
Related open row-packing PR: https://github.com/pytorch/pytorch/pull/206620

The issue reports that the CUDA vectorized layer/RMS normalization kernel launches one block per row. For a row width of 16, most threads in a block are idle and the GPU must schedule millions of tiny blocks.

Reported workload:
- Rows = 7,872,000.
- Values per row = 16.
- Total values = 7,872,000 × 16 = 125,952,000.
- fp16 input size = 125,952,000 × 2 = 251,904,000 bytes.
- One read plus one write = 503,808,000 bytes.
- A100 time at width 16 = 7.45 ms.
- Measured traffic rate = 503,808,000 / 0.00745 = approximately 67.6 GB/s.
- A100 peak listed in the issue = 1.94 TB/s = 1940 GB/s.
- Fraction of peak = 67.6 / 1940 × 100 = approximately 3.5%.

Classification correction: the issue carries PyTorch's enhancement label, whose description says it is technically not a bug. This is a real performance-underutilization report, not a wrong-result bug. It is retained because Q7 asks about bandwidth utilization and concurrent work.

The issue reports A100 and H100 measurements. The open PR 206620 proposes packing narrow rows and reports results on H100, A100 and RTX 50-series cards. These are not measurements on the user's GTX 1650.

Fit: MEMORY-BANDWIDTH UTILIZATION. It does not directly measure the exact 800-cycle latency model in Q7 and must not be used as a substitute for that calculation.

Local status: NOT REPRODUCED. A GTX 1650 benchmark may be possible, but its bandwidth and timing must be measured independently. Do not copy the A100/H100 values into a laptop result.
