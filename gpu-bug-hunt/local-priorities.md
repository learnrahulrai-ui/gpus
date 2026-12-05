# Local reproduction priorities — GTX 1650 sm_75

Recorded machine details from earlier work: GTX 1650 TU117, compute capability sm_75, 4 GiB VRAM, driver 580.178.04, CUDA Toolkit 12.4, Ubuntu 26.04.1. These values were not queried again during this research pass.

## Best first tests

| Priority | Case | Why it is useful | Main constraint |
|---|---|---|---|
| 1 | Triton #12384 unsigned range | Small deterministic loop-count test; interpreter is a reference | Need a Triton version containing the issue |
| 2 | Triton #12525 empty range unroll | Small loop with a precise expected value of zero | LLVM/MLIR dependency may already contain the fix; check bundled version |
| 3 | Triton #12429 cache-key collision | Does not need large GPU memory; can use a fresh TRITON_CACHE_DIR | Need a Triton build matching the affected revision |
| 4 | Triton #12927 NVVMReflect crash | Compile-only test; no large tensors | Reported targets begin at sm_80; sm_75 not established |
| 5 | PyTorch #207735 stream wait_event | Small two-stream ordering test | Requires a PyTorch build exposing generic torch.Stream and backend Event subclasses |
| 6 | PyTorch #207778 one-element constant pad | Tiny CUDA input; CUDA 12.4 was in the reported environment | Reported PyTorch 2.6.0+cu124 on RTX 4090; sm_75 still untested |
| 7 | PyTorch #208266 addmm + relu alpha/beta | Tiny fixed matrices; exact FP64 reference | Open, AI-assisted report; root cause unconfirmed |
| 8 | PyTorch #207239 cuDNN transpose-conv cache key | Tiny tensors; disabling cuDNN v8 cache is a control | Need cuDNN v8 build and affected cache path |
| 9 | PyTorch #205705 multi-stream memory planner | Small 64x64 matrices; eager and no-planner controls | Need current Inductor/compiled-stream support |
| 10 | PyTorch #183986 stride-zero expanded tensor indexing | Small 4x8 tensors; CPU/eager/Inductor comparisons | H100 reproduction exists; local sm_75 not tested |
| 11 | JAX #42907 FP8/FP4 cast chain | Tiny values expose lost quantization and overflow | Reported sm_86; verify support for the target GPU |
| 12 | Triton #11326 missing caller/callee shared barrier | Compiler/MLIR test may run without hardware if pass pipeline is available | Need exact Triton source revision and lit harness |

## Do not spend local time on these first

- #12995: the reported trigger is sm_80 plus bundled ptxas 12.9; your recorded GPU is sm_75 and toolkit 12.4.
- #12740: report is sm_80/sm_89.
- #12485, #12567, #12915, #12916, #12959, #13041: Blackwell/Hopper-specific instructions or CTA cluster behavior.
- #11696, #12038, #12616: AMD-only.
- #11366: Hopper sm_90.
- #208126: requires more than 2^30 elements and careful memory mapping; 4 GiB VRAM makes this a poor first test.
- gsplat #1040: large-scene MCMC workload and very large GPU memory.

## Reproduction record rule

For every local test, commit a run record with:
- exact source commit and file;
- exact compiler and runtime versions;
- GPU name and compute capability;
- command and input;
- expected output;
- actual output;
- sanitizer or core dump if relevant;
- repeat count;
- whether an upstream fix changes the result.

A source file or command is not evidence of a successful reproduction. Never label a case reproduced until the run log exists.
