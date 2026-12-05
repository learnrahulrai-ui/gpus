# Q3 — cache replacement eligibility can stop simulator progress

Exam anchor: PDF page 2, question 3. It specifies a 96 KiB, six-way, 128-byte-block L1 data cache, LRU replacement, and compares LRR, GTO and two-level LRR warp scheduling.

Case: Accel-Sim issue 139, gpgpu_l1_cache_write_ratio deadlocks.

Issue: https://github.com/accel-sim/accel-sim-framework/issues/139

Source cited by the report:
https://github.com/accel-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/gpu-cache.cc#L288-L295

The report and maintainer discussion identify a mismatch between the dirty-line ratio tracked for a cache bank/tag array and the replacement decision made within one set. A set can be entirely dirty while the whole cache's dirty-line percentage remains below the configured threshold. Every dirty line in that set is then rejected as a victim. The cache probe returns RESERVATION_FAIL repeatedly, so the simulated core does not advance.

Concrete arithmetic:
- 8 sets × 4 ways = 32 cache lines.
- Set 0 contains 4 dirty lines.
- Other 28 lines are clean.
- Whole-cache dirty ratio = 4 / 32 × 100 = 12.5%.
- Configured threshold = 25%.
- The four dirty candidates in set 0 are all below the global threshold test.
- If set 0 has no clean or invalid candidate, the miss cannot obtain a victim.

Important source conflict:
- In the issue comments, the maintainer says the problem was fixed for V2.0.0 as part of CRISP integration and describes tracking the dirty ratio per set.
- The inspected public dev source still computes dirty_line_percentage as m_dirty / (m_nset * m_assoc) and applies that value during candidate selection.
- These statements do not line up. The exact fixed revision and the source branch containing the per-set correction were not established in this pass.

Fit: CACHE REPLACEMENT / PROGRESS FAILURE. It is not proof of an error in LRU ordering or in GTO/LRR scheduling. It is a separate cache-model failure that can invalidate simulator results if the affected configuration is used.

Status: issue closed; maintainer stated fixed in V2.0.0. Current-source discrepancy remains OPEN for verification.

Local status: CPU simulator case; no GPU is needed to run the simulator. Exact affected revision, config and DeepBench workload were not reproduced. The reporter said the workload could not be shared.
