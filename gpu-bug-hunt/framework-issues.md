# PyTorch, JAX and GPU application defect catalogue

Inspection date: 2026-12-05. Every issue link is an upstream primary report. Issue status and proposed-fix status are kept separate.

## PyTorch — compiled-kernel correctness

| Issue | Trigger and observed failure | Status / fix evidence |
|---|---|---|
| [#207866](https://github.com/pytorch/pytorch/issues/207866) | Inductor max-autotune Triton Conv2d with exactly one output element emits an unmasked store. Padded lanes overwrite the only valid result: bias=False returns 0; bias=True returns bias. | Open. Root cause traced to constant-index early return dropping override_mask. Fix PR [#207876](https://github.com/pytorch/pytorch/pull/207876) is open. |
| [#207239](https://github.com/pytorch/pytorch/issues/207239) | cuDNN v8 CacheKeyWrapper uses memory format of x and w but ignores y for backward-data / conv_transpose2d. NCHW and NHWC plans collide and one layout's plan is used on the other buffer. | Open. Disabling the cuDNN v8 LRU cache removes the mismatch. Fix PR [#207768](https://github.com/pytorch/pytorch/pull/207768) is open. |
| [#208266](https://github.com/pytorch/pytorch/issues/208266) | torch.compile fuses relu(addmm(...)) and ignores non-default alpha/beta. With alpha=0.25, beta=0.5, the reported max error is 2.3725; eager matches FP64 within 2.61e-8. | Open, triage review. Report says PyTorch 2.6.0+cu124; author labels it AI-assisted and the responsible lowering is not known. Treat as a candidate until independently reproduced. |
| [#207778](https://github.com/pytorch/pytorch/issues/207778) | Inductor constant padding of a one-element CUDA tensor behaves like replicate padding. Eager and aot_eager return [1.0, -0.845]; Inductor returns [-0.845, -0.845]. | Open. Reported on PyTorch 2.6.0+cu124 and RTX 4090. Root cause not yet established. |
| [#183986](https://github.com/pytorch/pytorch/issues/183986) | Inductor index_add/index_copy/index_fill/index_put on an expanded stride-0 tensor writes through aliased storage. Eager row 0 is 2, compiled rows all become 3. | Issue closed. PT2 repro agent independently reproduced all five affected operations on H100 in 3/3 runs. Proposed PR [#184488](https://github.com/pytorch/pytorch/pull/184488) was closed unmerged; do not assume the fix landed. |
| [#205697](https://github.com/pytorch/pytorch/issues/205697) | A view mutation on a non-default CUDA stream is rebuilt as slice_scatter without preserving stream metadata. Compiled code runs part of the mutation on the default stream and returns zero or stale values. | Issue closed. Contributor reproduced and traced it to Inductor reinplace rebuilding. PR [#205925](https://github.com/pytorch/pytorch/pull/205925) was closed unmerged in the inspected record. |
| [#205705](https://github.com/pytorch/pytorch/issues/205705) | Inductor static memory planning computes lifetimes from host topological order and ignores CUDA stream concurrency. It reuses a pool buffer before another stream's wait_event, causing silent corruption. | Open. Eager and memory_planning=False are controls. Fix PR [#207061](https://github.com/pytorch/pytorch/pull/207061) is open. |

## PyTorch — stream, allocator and memory-safety defects

| Issue | Trigger and observed failure | Status / fix evidence |
|---|---|---|
| [#207735](https://github.com/pytorch/pytorch/issues/207735) | torch.Stream.wait_event reads the base Event field of a torch.cuda.Event / torch.xpu.Event subclass. The base event was never recorded, so the wait is silently a no-op. The same function also performs an unchecked reinterpret_cast for non-Event objects. | Open. Report gives 10/10 CUDA failures. Fix PR [#207749](https://github.com/pytorch/pytorch/pull/207749) is open. |
| [#207877](https://github.com/pytorch/pytorch/issues/207877) | Without tensor.record_stream(s1), stream s1 has a pending read while the caching allocator reuses the tensor's address on s0. TORCH_CUDA_SANITIZER=1 reportedly exits cleanly and misses the use-after-free; output is 103,809,024 instead of 1,048,576. | Open. Author-provided AI-assisted reproducer; independent confirmation is pending. |
| [#208126](https://github.com/pytorch/pytorch/issues/208126) / [#196624](https://github.com/pytorch/pytorch/issues/196624) | CUDA cumsum/cumprod above 2^30 elements can read one element past the input. The later exclusive-scan chunk begins at input+i+1 but is given the full chunk count. An unmapped next page exposes the invalid read. | #208126 closed as a possible duplicate of #196624. Reproduction needs very large allocations and carefully controlled mapping. |
| [#176294](https://github.com/pytorch/pytorch/issues/176294) | Feeding a CUDA graph output back as the next call's input causes graph-pool cleanup to invalidate storage still referenced by the new input. The next access raises an overwritten-output RuntimeError. | Issue closed. H100 repro agent confirmed 3/3 failures. PR [#176295](https://github.com/pytorch/pytorch/pull/176295) discussed an explicit error rather than silently cloning; it was closed unmerged. |

## JAX / XLA GPU

| Issue | Trigger and observed failure | Status / fix evidence |
|---|---|---|
| [JAX #39486](https://github.com/jax-ml/jax/issues/39486) | XLA routes a multi-output fusion to Triton on consumer Blackwell sm_120. Output is deterministic but differs from FP64 by relative error up to 2.8e6. | Closed as fixed. XLA commit [5d74754](https://github.com/openxla/xla/commit/5d74754e9e638f5fa2e5f67283cd5eb30f7b6d87) is linked in the issue. |
| [JAX #42907](https://github.com/jax-ml/jax/issues/42907) | XLA simplify-fp-conversions removes intermediate FP8/FP4 quantization when converting to FP16. Overflow, underflow and rounding semantics disappear; a pure FP8 dot can become asymmetric. | Open. Reported on JAX 0.12.1 and RTX A6000 sm_86. Disabling the pass restores expected behavior. |
| [JAX #41527](https://github.com/jax-ml/jax/issues/41527) | On Intel Arc A770 with the oneAPI plugin, jnp.sum(jnp.ones(32)) returns 16 instead of 32; larger reductions also undercount. | Open. Intel GPU-specific; arrays under 32 elements pass. |

## gsplat / CUDA application kernels

| Issue | Trigger and observed failure | Status / fix evidence |
|---|---|---|
| [gsplat #1040](https://github.com/nerfstudio-project/gsplat/issues/1040) | MCMC relocation at high Gaussian counts is followed by illegal memory access. Later tests reproduced the same deterministic relocation state on A100 sm_80 and Blackwell sm_120; sm_89 tests had not reached the same state. | Open. Root cause remains uncertain. A 64-bit intersection-offset change merged in [PR #1054](https://github.com/nerfstudio-project/gsplat/pull/1054) may address the large-count overflow, but the author could not rerun the original failing state. Do not label this root cause confirmed. |
| [gsplat PR #1060](https://github.com/nerfstudio-project/gsplat/pull/1060) | MCMC relocation computes an alternating sign using pow(-1.0f, k). Under CUDA fast math on RTX 5090, 50 of 51 tested integer exponents reportedly produce NaN; parity-based sign gives 0 invalid results. | Fix PR open. This is a separate correctness defect from the large-count illegal access in #1040. |

## Umbrella trackers — not individual bug counts

- [PyTorch #195547](https://github.com/pytorch/pytorch/issues/195547) tracks a class of missing shape checks that can cause out-of-bounds reads/writes. The issue asks for a holistic validation strategy; it is not one concrete GPU defect.
- [PyTorch #197554](https://github.com/pytorch/pytorch/issues/197554) tracks cases where torch.compile loses validation that eager execution performs. It includes several individual cases; do not count the umbrella and every member as independent root causes.

## Local priority notes

The smallest useful CUDA tests are #207735, #207778, #208266, #207866, and #207239. They use small tensors. They still need a matching PyTorch/CUDA build and a run on the local GPU.

#205705 and #205697 need stream-aware Inductor support. #183986 needs a Triton/Inductor build and should be tested with expanded stride-zero tensors. #208126 is a poor first test on a 4 GiB GPU because it needs more than 2^30 elements and careful mapping.

The JAX #42907 report targets sm_86, not sm_75. The gsplat cases need much larger models and GPU memory than the local machine has.
