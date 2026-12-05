# GPU synchronization, lifetime and memory-safety cases

This file collects failures where the governing cause is ordering, lifetime, ownership or a memory boundary. It distinguishes a confirmed upstream reproducer from an open report and from a latent hazard.

## Triton / GPU kernel ordering

- [Triton #12740 — BF16 atomic CAS retries reuse stale data](https://github.com/triton-lang/triton/issues/12740). The CAS loop updates the expected 32-bit word after a failed compare-exchange, but the extracted BF16 old value used to compute the next sum is not reloaded. 128 concurrent increments can collapse to 1.0. Open.
- [Triton #11696 — AMD LDS wait missing before barrier](https://github.com/triton-lang/triton/issues/11696). A barrier can complete before outstanding shared-memory reads have completed. The next producer writes into the same buffer, so the consumer reads stale operands. Closed; 200/200 failure runs were reported with the path enabled.
- [Triton #11326 — function-call boundary hides first shared-memory access](https://github.com/triton-lang/triton/issues/11326). The caller's pending shared read is not compared with the callee's first shared write. The analysis only sees the callee's exit summary and emits no barrier. Closed.
- [Triton #12485 — asynchronous MMA reads a reused staging buffer](https://github.com/triton-lang/triton/issues/12485). The pipeliner delays the completion wait by one iteration, but the next iteration overwrites a single shared buffer. Open; maintainer diagnosis and a patch idea are recorded upstream.
- [Triton #12567 — warp specialization duplicates an atomic](https://github.com/triton-lang/triton/issues/12567). One logical side effect is copied into two partitions. The output matrix remains correct, but the counter doubles. Open; PR #12821 open.
- [Triton #12915 — cluster barrier missing after mbarrier prime](https://github.com/triton-lang/triton/issues/12915). One CTA pair can issue a multicast commit before another pair primes the target barrier. B200 reproduction shows failure with a delay and success after a cluster barrier. PR #12947 open.
- [Triton #13041 — mbarrier storage reused without invalidation](https://github.com/triton-lang/triton/issues/13041). A live barrier and an output store occupy overlapping shared-memory bytes. PTX lacks mbarrier.inval. Open.
- [Triton #12916 — arrive after mbarrier invalidation](https://github.com/triton-lang/triton/issues/12916). The second CTA may issue a cross-CTA arrive after the first invalidates the pair barrier. Undefined behavior is described, but the example did not fail. Watch item only.

## PyTorch CUDA stream and allocator failures

- [PyTorch #205697 — Inductor drops stream metadata on rebuilt slice-scatter nodes](https://github.com/pytorch/pytorch/issues/205697). A compiled function silently returns zero or stale values because a synthesized scatter runs on the default stream while the surrounding operation belongs to another stream. A contributor reproduced it on main and traced it to reinplace view-scatter rebuilding without preserving custom stream metadata. Issue closed in the inspected record.
- [PyTorch #205705 — static memory planner ignores concurrent stream lifetime](https://github.com/pytorch/pytorch/issues/205705). Buffer lifetimes are computed from host graph order, not actual cross-stream completion. A pool buffer can be reused on one stream before another stream's wait_event; eager and memory_planning=False are correct. Open.
- [PyTorch #207877 — CUDA sanitizer misses a missing record_stream use-after-free](https://github.com/pytorch/pytorch/issues/207877). A side stream reads a tensor after the caching allocator reuses its storage; TORCH_CUDA_SANITIZER=1 reports no error and corrupted output is returned. Open; author-provided AI-assisted reproducer needs independent confirmation.
- [PyTorch #207735 — generic Stream.wait_event ignores backend Event subclasses](https://github.com/pytorch/pytorch/issues/207735). torch.Stream.wait_event(torch.cuda.Event()) can be a no-op, so the consumer stream reads before the producer finishes. The report gives 10/10 failures. PR #207749 is open.
- [PyTorch #176294 — CUDA graph output fed back as next input](https://github.com/pytorch/pytorch/issues/176294). CUDA graph pool cleanup invalidates storage still referenced by the next call's input; the next run throws an overwritten-output error. Issue closed; a PR proposed an explicit error rather than silently cloning. This is a lifetime-contract issue, not silent corruption.

## Large-input and bounds failures

- [PyTorch #208126 / #196624 — CUB scan reads past the input](https://github.com/pytorch/pytorch/issues/208126). For scans above 2^30 elements, a later exclusive-scan chunk starts from input + i + 1 but is given the full chunk count. The read can pass the input end; the failure becomes visible when the next page is unmapped. #208126 was closed as a possible duplicate of #196624.
- [PyTorch #195547 — missing shape checks umbrella](https://github.com/pytorch/pytorch/issues/195547). This is a class tracker, not one defect. It records missing shape/size validation that can cause out-of-bounds reads/writes in CPU or CUDA operators. It asks for a holistic validation fix, not one check per kernel.
- [Triton #12365 — MX scale stores run past row boundaries](https://github.com/triton-lang/triton/issues/12365). The non-persistent SwiGLU path sizes the scale mask using N instead of N/2. With N=576, three spare bytes per row can be overwritten.
- [Triton #12957 — pipelined stage arithmetic causes speculative OOB read](https://github.com/triton-lang/triton/issues/12957). The loop has one legal iteration, but stage predicate multiplication overflows signed i32 in the prologue and issues an invalid load.
- [Triton #11519 — loop flattening executes a zero-trip body](https://github.com/triton-lang/triton/issues/11519). An invalid proof that the inner loop is non-empty causes both wrong values and out-of-contract stores.

## How to classify a race correctly

A race is not established merely because two operations access the same buffer. Record:
- the exact storage address or byte range;
- the producer operation and stream/CTA/warp;
- the consumer operation and stream/CTA/warp;
- the event/barrier/fence that should order them;
- whether the required ordering exists in the generated PTX or IR;
- the observed result or sanitizer diagnostic;
- the architecture and compiler version.

A user kernel that omits a required barrier is not automatically a compiler bug. This distinction matters for Triton #10924, where maintainers explicitly said to insert tl.debug_barrier.
