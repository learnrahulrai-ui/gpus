# CUTLASS and CuTe DSL defects — wrong results, races and progress failures

Inspection date: 2026-12-05. CUTLASS issues include runtime failures and PTX-verifier findings. The evidence type is stated for each case.

## Runtime wrong results and hangs

| Issue | Trigger and observed failure | Status / evidence |
|---|---|---|
| [#3971](https://github.com/NVIDIA/cutlass/issues/3971) | SM120 block-scaled GEMM examples return wrong C when another stream starts work at the same time. Operand stages are released after ldmatrix/scale reads without fence.proxy.async; adding the fence makes repeated runs match the reference. | Open. Actual concurrent-work wrong results reported on Blackwell. |
| [#3973](https://github.com/NVIDIA/cutlass/issues/3973) | SM120 blockwise-scaling mainloop reuses a shared-memory stage after ldmatrix reads without a cross-proxy fence. The same input occasionally changes one output tile, about 1 in 10,000 calls in the reported setup. | Open. Rare runtime wrong result reported. |
| [#3792](https://github.com/NVIDIA/cutlass/issues/3792) | SM100 TF32 dense GEMM with 2 CTAs and MN-major B silently returns wrong results for MMA tiler N=32, 96, 160 or 224. The selected shared-memory atom is not valid for 32-bit MN-major operands. | Open. B200 report; 98.8% of outputs mismatched. Other N values and 1-CTA controls pass. |
| [#3782](https://github.com/NVIDIA/cutlass/issues/3782) | SM100 mixed TMA/cp.async GEMM CLC pipeline omits the epilogue-load warp from its consumer arrival count. With beta=1, a scheduler stage can be released early and the example hangs. | Open. B300 report: 10/10 hangs. Proposed fix [PR #3781](https://github.com/NVIDIA/cutlass/pull/3781) is open. |
| [#3764](https://github.com/NVIDIA/cutlass/issues/3764) | Blackwell fused split-KV MLA reduction uses an equality wait on a counter. A fast CTA can increment past the exact value before a slower CTA polls, causing a permanent hang; an arrival can also be counted before all data is ready, causing wrong output. | Open. Proposed fix [PR #3763](https://github.com/NVIDIA/cutlass/pull/3763) is open. |
| [#3794](https://github.com/NVIDIA/cutlass/issues/3794) | CuTe DSL describes block_dim and grid_dim as [1,1024), excluding the legal value 1024. The compiler folds a runtime condition on block_dim==1024 as false. | Open. Minimal runtime test reports raw block_dim=1024 but comparison result 0. |
| [#3866](https://github.com/NVIDIA/cutlass/issues/3866) | CuTe DSL TMA descriptor accepts a global stride not aligned to 16 bytes. TMA rounds the stride down and reads the wrong rows rather than rejecting the descriptor. | Open. Hopper example with padded 68-element FP16 row pitch. |
| [#3936](https://github.com/NVIDIA/cutlass/issues/3936) | CuTe DSL CopyUniversalOp auto-vectorizes the first nested V sub-mode even when its leading stride is not 1. It emits misaligned 128-bit loads and skips the remaining rows. | Open. B200 report; vector verifier rejects the explicit 128-bit form, but the auto-vectorizer does not fall back to scalar copies. |

## Shared-memory and Tensor Memory ordering hazards

| Issue | Trigger and observed failure | Status / evidence |
|---|---|---|
| [#3983](https://github.com/NVIDIA/cutlass/issues/3983) | SM100 mixed-input mainloop releases a shared-memory stage after generic-proxy transform reads, then TMA refills it through the async proxy without fence.proxy.async. | Open. Source/PTX ordering claim; no hardware wrong result claimed. |
| [#3721](https://github.com/NVIDIA/cutlass/issues/3721) | SM90 cp.async writes operands through the generic proxy and wgmma.mma_async reads through the async proxy without an async proxy fence. | Open. PTX ISA hazard; issue author explicitly says hardware reproduction has not been done. |
| [#3948](https://github.com/NVIDIA/cutlass/issues/3948) | SM100 cp.async mainloop publishes a stage with an mbarrier then tcgen05.mma reads it without a cross-proxy fence. | Open. Symbolic PTX verifier finding; not a measured wrong result. PR #3799 is cited as a proposed fix. |
| [#3947](https://github.com/NVIDIA/cutlass/issues/3947) | SM100 block-scaled GEMM copies the next K tile's scale factors into the same TMEM cells before proving that the previous MMA has finished reading them. | Open. PTX-verifier race finding; hardware reordering has not been confirmed. |
| [#3935](https://github.com/NVIDIA/cutlass/issues/3935) | SM100 FMHA backward frees Tensor Memory after the compute warps finish, while MMA and reduce warps can still read it. | Open. A timing trace shows only a few microseconds between last load and free; delayed schedule can make the final dQ tile wrong. |
| [#3946](https://github.com/NVIDIA/cutlass/issues/3946) | SM90/SM100 TMA epilogue predicates on the whole storing warp, so every lane issues the same TMA store. | Open. PTX-verifier finding only; authors have not measured a hardware failure. |

## Interpretation

Do not count every missing fence as the same bug. Each issue names a different producer/consumer pair and a different memory proxy or storage lifetime:

- generic shared-memory read → async TMA write;
- generic cp.async write → async WGMMA read;
- generic cp.async write → async tcgen05 MMA read;
- asynchronous TMEM load → TMEM stage reuse;
- TMEM scale read → next K-tile scale overwrite.

The missing fence may be a real PTX ordering defect even when current hardware happens to preserve the desired order. Record whether the evidence is a runtime failure, a PTX ISA violation, or a static verifier result.
