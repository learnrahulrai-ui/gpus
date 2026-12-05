# Q3 — cache replacement eligibility can stop simulator progress

Exam anchor: PDF page 2, question 3. It specifies a 96 KiB, six-way, 128-byte-block L1 data cache, LRU replacement, and compares LRR, GTO and two-level LRR warp scheduling.

Case: Accel-Sim issue 139, gpgpu_l1_cache_write_ratio deadlocks.

Issue: https://github.com/accel-sim/accel-sim-framework/issues/139

Inspected source:
- https://github.com/accel-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/gpu-cache.cc#L288-L295
- https://github.com/accel-sim/gpgpu-sim_distribution/blob/dev/src/gpgpu-sim/gpu-cache.h#L993-L1014

The source keeps m_dirty in the tag_array object. During a probe for one set, it calculates a tag-array-wide dirty percentage using m_dirty / (m_nset * m_assoc). It then applies that percentage to each candidate in the selected set. The maintainer's issue comment says the count was tracked at bank level, while the victim decision is set-local.

Concrete model:
- 8 sets × 4 ways = 32 lines in one tag array.
- Set 0 has 4 dirty lines; the other 28 lines are clean.
- Tag-array dirty ratio = 4 / 32 × 100 = 12.5%.
- Write threshold = 25%.
- All four lines in set 0 are dirty.
- No candidate in set 0 passes the eligibility test while 12.5% is below 25%.
- The probe can return RESERVATION_FAIL even though the selected set has unreserved lines.

The issue reporter observed a simulator stall. The maintainer confirmed the tag-array-versus-set mismatch and said a per-set counter was the intended correction.

Important status conflict:
- The issue was closed on 15 October 2024. The maintainer said the fix would be included in V2.0.0 as part of CRISP integration.
- The inspected public dev source blob still contains the tag-array-wide expression.
- The exact public commit or release containing the per-set implementation was not established.
- Therefore the old issue's closed state is not proof that the current public dev branch is fixed.

Fit: CACHE-REPLACEMENT / SIMULATOR-PROGRESS FAILURE. It can invalidate cache-miss measurements, but it is not itself a defect in LRR or GTO.

The staged C++ model isolates the victim-eligibility condition. It is not a full GPGPU-Sim reproduction.

Local status: LOGIC MODEL STAGED; not compiled or run. Full simulator reproduction still needs an exact affected revision and configuration.
