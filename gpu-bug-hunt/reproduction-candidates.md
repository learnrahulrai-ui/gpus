# Additional reproduction candidates

This list contains small tests that can be run without copying a full training workload. These are source references and commands, not run results.

## PyTorch #207866 — one-element convolution

Upstream issue: https://github.com/pytorch/pytorch/issues/207866
Proposed fix: https://github.com/pytorch/pytorch/pull/207876

```python
import torch
from torch import nn

torch.manual_seed(0)
x = torch.randn(1, 2, 3, 3, device="cuda")
for bias in (False, True):
    model = nn.Conv2d(2, 1, 3, bias=bias).cuda().eval()
    with torch.no_grad():
        expected = model(x)
        actual = torch.compile(
            model, mode="max-autotune-no-cudagraphs"
        )(x)
    print("bias", bias, "eager", expected.item(), "compiled", actual.item())
```

Expected: both values match. Reported failure: no bias gives 0.0; bias gives the bias value.

## PyTorch #207735 — generic stream wait with CUDA event

Upstream issue: https://github.com/pytorch/pytorch/issues/207735
Proposed fix: https://github.com/pytorch/pytorch/pull/207749

```python
import torch

producer = torch.Stream(device="cuda")
consumer = torch.Stream(device="cuda")
event = torch.cuda.Event()
buf = torch.zeros(1024, device="cuda")

with producer:
    buf.fill_(1.0)
    event.record(producer)

consumer.wait_event(event)
with consumer:
    result = buf.clone()

consumer.synchronize()
print("sum", result.sum().item(), "expected", 1024.0)
```

This is a compact ordering check. A single successful run is not enough; repeat it and compare with the direct backend-specific event.wait(consumer) control.

## PyTorch #207778 — constant pad on one element

Upstream issue: https://github.com/pytorch/pytorch/issues/207778

```python
import torch
import torch.nn.functional as F

x = torch.tensor([[[[-0.845]]]], device="cuda")
fn = lambda t: F.pad(t, [1, 0, 0, 0], mode="constant", value=1.0)

print("eager", fn(x).flatten().tolist())
for backend in ("aot_eager", "inductor"):
    torch._dynamo.reset()
    print(backend, torch.compile(fn, backend=backend, fullgraph=True)(x).flatten().tolist())
```

Expected: [1.0, -0.845]. Reported Inductor result: [-0.845, -0.845].

## PyTorch #208266 — addmm alpha/beta fused with ReLU

Upstream issue: https://github.com/pytorch/pytorch/issues/208266

The issue includes fixed 4x5, 5x3 and 4x3 tensors. Use the exact tensors in the issue body. Compare eager, compiled, and FP64 reference. This report is triage review and marked AI-assisted; do not treat it as independently confirmed until another run agrees.

## PyTorch #207239 — cuDNN transpose-convolution cache key

Upstream issue: https://github.com/pytorch/pytorch/issues/207239
Proposed fix: https://github.com/pytorch/pytorch/pull/207768

Run the issue's NCHW and channels-last calls in both orders. Then repeat with TORCH_CUDNN_V8_API_LRU_CACHE_LIMIT=-1. If the mismatch disappears only when the cache is disabled, the cache-key hypothesis gains support.

## PyTorch #183986 — expanded stride-zero indexing

Upstream issue: https://github.com/pytorch/pytorch/issues/183986

Use the issue's 4x8 expansion with indices [0, 1, 0] and three source rows of ones. Compare eager with torch.compile(backend="inductor") for index_add, index_copy, index_fill and index_put. H100 reproduction agent reported all five fail; local sm_75 behavior is unknown.

## Run record

For every test, capture the exact torch version, CUDA runtime, driver, GPU compute capability, command, expected value, actual value and repeat count. Keep any sanitizer output. Do not write "reproduced" in the catalogue until the output is saved.
