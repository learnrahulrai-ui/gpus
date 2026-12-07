# GPU bug hunt — expanding upstream defect catalogue

Research started: 2026-12-05. This catalogue is separate from the seven CS623 exam mappings.

This is a source-led issue catalogue, not a claim that every issue is a confirmed compiler defect. Each record has an evidence class:

- **Reproducer:** issue author supplied a concrete test and observed output.
- **Independent:** another contributor or an upstream reproduction agent reported the same failure.
- **Fix merged:** a linked upstream PR is confirmed merged.
- **Fix proposed:** a PR or patch exists but is not merged.
- **Open report:** issue is open; root cause or independent confirmation may be incomplete.
- **Contract / robustness:** may be a missing diagnostic, explicit synchronization requirement, or invalid-IR handling issue rather than a wrong-code defect.

No new case in this catalogue is claimed to have run on Rahul's GTX 1650. The machine compatibility column is a reasoned first-pass only; it is not a reproduction result.

## Count and scope

The catalogue currently contains 104 additional upstream issue records (not 104 independent root causes) across Triton, PyTorch, JAX and gsplat. It includes silent wrong results, races, out-of-bounds accesses, invalid synchronization, compiler crashes, stale cache reuse and performance failures. The earlier [CS623 seven-case study](../cs623-2026-midsem-bugs/README.md) remains separate.

## Highest-value cases

| Project / issue | Failure | Evidence / status | Hardware fit |
|---|---|---|---|
| [Triton #12740](https://github.com/triton-lang/triton/issues/12740) | BF16 atomic-add loses concurrent updates; 128 adds of 1 can leave 1 instead of 128 | Open; PTX/LLVM AtomicExpand trace supplied | sm_80/sm_89 reported; not sm_75 |
| [Triton #12957](https://github.com/triton-lang/triton/issues/12957) | Software pipeliner overflows stage arithmetic and issues an out-of-bounds global read | Open; reproduces on RTX 3090 sm_86 and H100 sm_90 | Try compile-only for sm_75; runtime trigger unverified |
| [Triton #11519](https://github.com/triton-lang/triton/issues/11519) | Non-dominating llvm.assume makes a zero-trip inner loop execute; writes outside source program's bounds | Closed; exact wrong output and extra stores reported on L4 and Blackwell | Potentially architecture-independent |
| [Triton #12384](https://github.com/triton-lang/triton/issues/12384) | Unsigned range bounds lowered to signed loop compare; loop executes zero times across 2^31 | Open; GPU and interpreter outputs differ | Good candidate for local test |
| [Triton #12429](https://github.com/triton-lang/triton/issues/12429) | Disk cache key omits compile-time information; a different kernel can load the wrong binary | Open; multiple independent key-collision patterns supplied | Good CPU/cache test; GPU launch required for full repro |
| [Triton #12485](https://github.com/triton-lang/triton/issues/12485) | TMA pipeline overwrites a shared B tile before asynchronous MMA has finished reading it | Open; maintainer diagnosis and 52-case sweep described | sm_100a only in report |
| [Triton #12567](https://github.com/triton-lang/triton/issues/12567) | Warp specialization duplicates an unused-result atomic; count becomes 16 instead of 8 | Open; PTX/partition trace; fix PR #12821 open | Blackwell sm_100/sm_103 |
| [Triton #12915](https://github.com/triton-lang/triton/issues/12915) | Four-CTA attention can commit to an mbarrier before another CTA primes it; pending count underflows | Independently reproduced on B200; draft fix PR #12947 | Blackwell only in report |
| [Triton #13041](https://github.com/triton-lang/triton/issues/13041) | A live mbarrier's shared storage is reused for output without mbarrier.inval | Open; PTX overlap and deterministic output reported | Blackwell sm_100a |
| [PyTorch #205705](https://github.com/pytorch/pytorch/issues/205705) | Inductor memory planner reuses a buffer across CUDA streams before wait_event | Open; eager/control comparisons and stream trace supplied | Likely cross-architecture; needs modern PyTorch |
| [PyTorch #207735](https://github.com/pytorch/pytorch/issues/207735) | torch.Stream.wait_event silently ignores CUDA/XPU Event subclasses | Open; 10/10 CUDA failures reported; fix PR #207749 open | Good API-level test if build has this API |
| [PyTorch #207866](https://github.com/pytorch/pytorch/issues/207866) | Triton convolution drops store mask when output has exactly one element | Open; exact wrong values and code path identified | RTX 4090 reported; CUDA 12.6 |
| [PyTorch #207239](https://github.com/pytorch/pytorch/issues/207239) | cuDNN execution-plan cache key omits an input memory format; NCHW/NHWC collide | Open; disabling cache removes failure | Strong CUDA/cuDNN candidate |
| [JAX #42907](https://github.com/jax-ml/jax/issues/42907) | XLA removes FP8/FP4 quantization before an FP16 conversion | Open; CPU/eager/GPU comparisons supplied | sm_86 reported |
| [gsplat #1060](https://github.com/nerfstudio-project/gsplat/pull/1060) | CUDA fast-math pow(-1.0f, integer) returns NaN in relocation formula | Fix PR open; 50/51 bad outputs reported on RTX 5090 | sm_120 report |

## Indexes

- [Triton compiler and kernel defects](triton-issues.md)
- [Synchronization, memory lifetime and races](synchronization-and-memory.md)
- [PyTorch, JAX and GPU application defects](framework-issues.md)
- [Local reproduction priorities](local-priorities.md)
- [Live Linux GPU-kernel driver bugs and laptop reproduction candidates](live-linux-kernel-bugs.md)

## More GPU libraries



- [FlashAttention memory, gradient and SM100 synchronization defects](flash-attention.md)
- [CUTLASS / CuTe DSL ordering, memory and wrong-code defects](cutlass-and-cute.md)
- [vLLM, FlashInfer and xFormers serving-library defects](serving-and-attention-libraries.md)

## Research rules

1. A GitHub issue title is only a search lead. Read the reproducer, comments, linked PR and source.
2. Keep the issue state separate from the fix state. A closed issue does not prove a fix merged.
3. Keep author-reported output separate from independent reproduction.
4. Do not call a missing barrier a compiler bug when the kernel requires an explicit barrier.
5. Do not call invalid-IR crashes reachable from normal Python if the frontend rejects the input.
6. Do not claim local exposure from a different GPU architecture.
7. Do not mark a reproducer as run until its command and output are committed.
