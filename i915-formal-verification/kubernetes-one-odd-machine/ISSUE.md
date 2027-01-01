Title: DRA: one node where "all devices" can't be allocated blocks scheduling on all nodes

**What happened?**

A pod whose claim uses `allocationMode: All` stays pending although other nodes fit.

5 nodes have 4 GPUs each. On node-1, one GPU has a different `model` attribute. The claim asks for all GPUs with `matchAttribute: x.example.com/model`. Nodes 2 to 5 fit, but the pod is never scheduled:

```
running "DynamicResources" filter plugin: claim default/train, request gpus: cannot add device gpu.example.com/machine-1/gpu-3 because a claim constraint would not be satisfied
```

After `kubectl cordon machine-1` the pod gets scheduled immediately.

The allocator returns this as a fatal error (`must` in `allocateDevice`), not as `ErrFailedAllocationOnNode`. `dynamicresources.go` then assumes that the claim or class is broken and aborts the scheduling attempt.

The same error also prevents solutions on a single node:

- The claim has a request for one NIC, then a request for all GPUs, and a `matchAttribute` constraint for both. If the first NIC doesn't match the GPUs, the other NICs are not tried. With the two requests swapped it works.
- `firstAvailable` with "all GPUs" first and "1 GPU" second. If the constraint fails for all GPUs, the second subrequest is not tried.

"exceeds the claim limit of 32" has the same problem for `allocationMode: All`: one node with 40 matching devices blocks scheduling on nodes with 4 devices.

**What did you expect to happen?**

The pod gets scheduled on a node that fits, and the allocator tries the other devices and subrequests.

**How can we reproduce it?**

https://github.com/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx/i915-formal-verification/kubernetes-one-odd-machine has a script that runs the v1.38.0 API server and scheduler with Node and ResourceSlice objects only, and shows all four cases in a minute.

**Anything else we need to know?**

I have a fix with tests and can open a PR.

This issue was prepared with the assistance of generative AI.

**Kubernetes version**: v1.38.0. The code is the same since v1.31.0.

**Cloud provider**: none

/sig scheduling
/wg device-management
