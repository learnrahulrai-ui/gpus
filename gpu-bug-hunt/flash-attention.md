# FlashAttention defects — CUDA memory safety, synchronization and gradients

Inspection date: 2026-12-05. The reports below are upstream issues. PTX/source hazards are not presented as runtime failures unless the reporter measured a failure.

## FA2 — bounds, alignment and integer width

| Issue | Trigger and observed failure | Status / qualification |
|---|---|---|
| [#3259](https://github.com/Dao-AILab/flash-attention/issues/3259) | Unpaged flash_attn_with_kvcache accepts cache_seqlens + seqlen_knew beyond the cache length. The kernel can overwrite the next batch's K/V slots, leak adjacent values into attention output or fault. | Open. Host check is present only for paged KV. RTX 5070 Ti report. |
| [#3273](https://github.com/Dao-AILab/flash-attention/issues/3273) and [#3275](https://github.com/Dao-AILab/flash-attention/issues/3275) | FA2 validates last-dimension contiguity and head_dim multiple of 8, but not 16-byte data-pointer and outer-stride alignment required by vectorized cp.async/uint4 accesses. A width-130 BF16 backing row sliced to 128 gives 260-byte head stride and misaligned head 1. | #3273 open; #3275 closed. Both describe the same underlying FA2 alignment hole. RTX 5070 Ti and L4 reports. |
| [#3279](https://github.com/Dao-AILab/flash-attention/issues/3279) | head_dim=0 passes the positive-size checks. Forward with explicit scale succeeds, then backward launches against an empty dQ buffer and raises illegal memory access. | Open. RTX 5070 Ti report. |
| [#3266](https://github.com/Dao-AILab/flash-attention/issues/3266) and [#3269](https://github.com/Dao-AILab/flash-attention/issues/3269) | FA2 and FA3 use signed 32-bit sequence lengths and ceil_div for paged KV. Near 2^31 tokens, block counts become negative; outputs can become zero or wrong, or host vector reserve fails. | Both open. Same integer-width defect family in FA2 and FA3. Requires multi-billion-token logical lengths and large metadata. |
| [#3257](https://github.com/Dao-AILab/flash-attention/issues/3257) | GQA decode overwrites seqlen_q with the number of query groups. The KV append check then compares this value to cache length instead of checking seqlen_knew. Valid one-token appends can be rejected; oversized appends can pass. | Open. RTX 5070 Ti report. |
| [#3267](https://github.com/Dao-AILab/flash-attention/issues/3267) | Forward entrypoints do not reject seqlen_q=0 before launch. The calculated grid has grid.x=0 and CUDA rejects the launch. | Closed. Empty-query edge case; no runtime kernel should launch. |
| [#3278](https://github.com/Dao-AILab/flash-attention/issues/3278) | Backward checks seqlen_q but not seqlen_k. With a non-empty query and empty key/value sequence, forward returns zeros but backward launches a zero-block grid and fails. | Closed. Empty-key backward edge case. |

## FA4 — gradient correctness and SM100 synchronization

| Issue | Trigger and observed failure | Status / qualification |
|---|---|---|
| [#3285](https://github.com/Dao-AILab/flash-attention/issues/3285) | Sparse MLA returns an LSE tensor requiring gradients, but backward drops the incoming LSE gradient. An LSE-only loss gives zero dQ; a combined loss omits the LSE contribution. | Open. GB200 / SM100 report with an FP32 reference. |
| [#3296](https://github.com/Dao-AILab/flash-attention/issues/3296) | Adding the same offset to every key should leave softmax and dQ unchanged. For a two-token BF16 case, the forward output is identical but dQ changes by a factor of 258. | Open. H200 report with exact BF16-representable values and analytic gradient. |
| [#3293](https://github.com/Dao-AILab/flash-attention/issues/3293) and [#3294](https://github.com/Dao-AILab/flash-attention/issues/3294) | SM100 backward waits for an MMA producer through an mbarrier and then reads the dQ accumulator with tcgen05.ld, without tcgen05.fence::after_thread_sync between the wait and load. | Open. PTX/source-order finding on B200; no wrong numerical result is claimed. The common fence question is tracked in [#3299](https://github.com/Dao-AILab/flash-attention/issues/3299). |
| [#3261](https://github.com/Dao-AILab/flash-attention/issues/3261) | SM100 forward epilogue reads O from TMEM using tcgen05.ld and releases the TMEM stage without tcgen05.wait::ld. The MMA warp may overwrite the same O stage while the asynchronous load is still in flight. | Open. PTX ordering hazard on B200. |
| [#3262](https://github.com/Dao-AILab/flash-attention/issues/3262) | SM100 MLA correction_rescale writes O back to TMEM with tcgen05.st and releases the pipeline without tcgen05.wait::st. The next MMA can observe the store out of order. | Open. PTX/source comparison shows the sibling 2-CTA path includes the missing fence. |
| [#3260](https://github.com/Dao-AILab/flash-attention/issues/3260) | SM100 backward uses cp.async through the generic proxy, then tcgen05.mma through the async proxy, without fence.proxy.async.shared::cta between them. The same pattern is reported in several FA4 kernels. | Open. PTX ordering defect; the issue cites the sibling kernel that already has the fence. |
| [#3264](https://github.com/Dao-AILab/flash-attention/issues/3264) | Two-CTA MLA kernels initialize a cluster barrier and then create a CLC pipeline that inserts its own cluster arrive/wait before the explicit init wait. Generated PTX has nested barrier.cluster arrive/wait operations. | Open. PTX ISA undefined-behavior concern; hardware failure not claimed. |

## What to test first

The most practical FA2 checks are #3257, #3259, #3273 and #3279. They use small allocations and ordinary CUDA launches, except the large logical-size overflow cases #3266/#3269.

The FA4 reports need Blackwell SM100 hardware and CuTeDSL. Your GTX 1650 is sm_75 and cannot execute tcgen05, TMEM or cluster-barrier kernels. Keep them as source/ISA study cases, not local runtime candidates.
