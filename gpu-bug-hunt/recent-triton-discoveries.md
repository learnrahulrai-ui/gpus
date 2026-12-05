# New Triton issue discoveries — 2026-12-05

These issues were found after the first GPU bug catalogue commit. All links point to primary upstream reports. They are not all runtime correctness bugs: compile failures, performance regressions, debug-info failures and source-level layout concerns are labelled separately.

- [#13059 — AMD gfx950 pipelined nested-loop GEMM returns wrong values](https://github.com/triton-lang/triton/issues/13059). Three nested runtime-bound loops; tl.dot in the innermost loop. num_stages=1 is correct; stages 2 and 3 produce large errors. AMD-only.
- [#13122 — 2-CTA compilation fails for dot → reshape → batched dot](https://github.com/triton-lang/triton/issues/13122). The two-dot shape works with num_ctas=1 but fails in TritonGPUReduceDataDuplication with num_ctas=2 on sm_90 and sm_100.
- [#13121 — loop-carried atomic result used as dot accumulator aborts layout conversion](https://github.com/triton-lang/triton/issues/13121). The interpreter accepts the kernel, but compile-only fails in RemoveLayoutConversions on sm_80 and sm_90.
- [#12926 — AMD coexec scheduler produces invalid LLVM machine code](https://github.com/triton-lang/triton/issues/12926). Split-K GEMM with dot and atomic_add causes SIGABRT; default scheduler and non-atomic store controls compile.
- [#12988 — async copy into padded shared memory aborts compiler](https://github.com/triton-lang/triton/issues/12988). The Gluon padded layout fails in LLVM conversion; swizzled layout passes. Upstream marked the issue wontfix.
- [#13120 — AMD TDM load appears to ignore shared layout](https://github.com/triton-lang/triton/issues/13120). Non-row-major shared layout compiles to the same code as row-major. The issue author has not run the wrong-data case on hardware, so this remains a codegen concern, not a confirmed runtime failure.
- [#12946 — AMD gfx1250 misses intra-wave atomic reduction](https://github.com/triton-lang/triton/issues/12946). A performance regression: contended atomic groups issue per-lane memory atomics. The existing optimization cannot be enabled without replacing unsupported DPP instructions and wave64 assumptions.
- [#12954 — CUDA-GDB sees an int32 local as bool](https://github.com/triton-lang/triton/issues/12954). Integer-overflow instrumentation duplicates source variable debug locations; CUDA-GDB reports the local unavailable and types it as bool. The proposed metadata fix leaves PTX unchanged.

Do not combine these eight reports into one root cause. They affect different compiler passes, GPU targets and failure classes.
