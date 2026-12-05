# Serving and attention-library defects — vLLM, FlashInfer and xFormers

Inspection date: 2026-12-05. These cases cover memory bounds, pinned-memory lifetime, alignment, quantization and deterministic execution.

## FlashInfer

| Issue | Trigger and observed failure | Status / evidence |
|---|---|---|
| [#10419](https://github.com/flashinfer-ai/flashinfer/issues/10419) | XQA speculative-decode mask is read as one packed row per query token, but Python validates only that a mask exists. A shared or stride-zero mask can be shorter than batch × query length; kernel reads beyond the allocation and silently returns wrong results. | Open, needs triage. Compute Sanitizer OOB report described on RTX PRO 6000 Blackwell. |
| [#10356](https://github.com/flashinfer-ai/flashinfer/issues/10356) | Internal run_splitk_dense accepts a column-major A tensor but returns wrong results for M=3,7,17. 96 of 396 layout combinations fail on GB200/GB300. | Open, needs triage. The public mm_bf16 CuTe DSL API rejects non-row-major A, so scope is the lower-level kernel API. |
| [#10355](https://github.com/flashinfer-ai/flashinfer/issues/10355) | cuDNN mm_bf16 accepts non-contiguous output or strided bias and silently writes wrong values. 12,227/12,288 output values were wrong in one test; 11,692/12,288 bias results were wrong in another. | Open, needs triage. Also reports misaligned data pointers leading to CUDA errors. |
| [#10351](https://github.com/flashinfer-ai/flashinfer/issues/10351) | Decode, POD, block-sparse, BatchAttention and MLA planners reuse one pinned host staging buffer while its previous async H2D copy is still queued. The next plan() overwrites bytes that the GPU has not read yet. | Open. Follow-up to fixed issue #6533; batch prefill is fixed but other wrappers still use the unsafe pattern. |
| [#6533](https://github.com/flashinfer-ai/flashinfer/issues/6533) | Batch prefill plan() rewrites one pinned host buffer before the previous cudaMemcpyAsync has consumed it, corrupting GPU metadata. | Fixed by merged [PR #7157](https://github.com/flashinfer-ai/flashinfer/pull/7157), which double-buffers pinned memory and tracks each copy with a CUDA event. |
| [#10397](https://github.com/flashinfer-ai/flashinfer/issues/10397) | NVFP4 MoE hidden_size=128 is not a supported multiple of 256, but the kernel path can return wrong results without an error. CI reports the failure on GB200, B200 and GB300 configurations. | Open, needs triage. Treat the multiple-of-256 condition as a required contract until a validation fix is confirmed. |
| [#9905](https://github.com/flashinfer-ai/flashinfer/issues/9905) | KDA chunked prefill warp 12 waits only for the right half of state_as_input, then issues an MMA reading both halves. Under concurrent GPU work, the left half may not be ready and stale TMEM columns enter the output. | Closed. Source-traced missing wait; author describes a one-wait correction. No separate merged fix link verified here. |

## vLLM

| Issue | Trigger and observed failure | Status / evidence |
|---|---|---|
| [#70648](https://github.com/vllm-project/vllm/issues/70648) | NVFP4 MoE checkpoint contains input_global_scale=0 for some experts. The loader takes an unchecked reciprocal, producing infinity; a layer-wide max scale then becomes infinity and the activation scale becomes zero. Every token becomes NaN, even when it is not routed to the zero-scale expert. | Open. GB10 sm_121 report with source locations and an environment-specific model. |
| [#71952](https://github.com/vllm-project/vllm/issues/71952) | Qwen4 NVFP4 on Ampere sm_86: FP8 e4nv indexer path fails Triton compilation because that format is unsupported on the architecture. The same report also describes a deterministic accuracy regression when Mamba shared-prefix checkpointing or compilation mode 3 is enabled. | Open. RTX 3090 sm_86 report. Two symptoms; do not assume they share one root cause. |
| [#54521](https://github.com/vllm-project/vllm/issues/54521) | Qwen sparse-attention persistent_topk makes byte-identical greedy requests return different completions when prompt length crosses the indexer budget. | Open. GB10 sm_121 report. User-visible nondeterminism at temperature zero; root cause still under investigation. |

## xFormers

| Issue | Trigger and observed failure | Status / evidence |
|---|---|---|
| [#1427](https://github.com/facebookresearch/xformers/issues/1427) | memory_efficient_attention checks head stride but misses outer-dimension alignment. A transposed tensor sliced from a padded 68-element head row has a non-16-byte batch/head stride and causes CUDA misaligned-address faults in vectorized FMHA loads. | Open. Reproduced on the reported current main and xformers 0.0.32.post2. |
| [#1422](https://github.com/facebookresearch/xformers/issues/1422) | rope_padded calculates cache offsets in signed 32-bit arithmetic. At 2^31 elements the row offset wraps negative and key/value writes land before the cache allocation. | Open. Requires more than 20 GiB of guarded cache storage in the report; not suitable for a 4 GiB laptop. |

## Reuse and lifetime rule

A pinned host buffer used by cudaMemcpyAsync is still owned by the GPU until that copy completes. Returning from the host API does not release it. Reuse needs an event or a second buffer. FlashInfer #6533 is a confirmed fix pattern; #10351 says the same lifetime rule is still violated in other wrappers.
