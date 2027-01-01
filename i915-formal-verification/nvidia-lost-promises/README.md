# Bug 60: promises of GPU memory get lost when containers start together

State of 2 January 2027: **shown on a real chip with NVIDIA's own tool and with NVIDIA's own container program. Not reported yet.** Found and written with AI assistants.

## Words

- **Container:** a closed group of programs. Kubernetes starts many of them on 1 computer.
- **Promise:** this much GPU memory always stays with a container. NVIDIA calls it soft limit or request, Linux calls it `dmem.min`.
- **Parent:** containers sit inside a bigger group. Its own promise must be the sum of all promises inside it.
- **NVML:** a library in NVIDIA's driver. `nvidia-smi` and container software use it.

## What goes wrong

8 containers get a promise of 64 MB each, at same time. Their parent should have 512 MB then. Often it has only 448 or 384. Each container still shows its 64 MB, and nobody sees an error.

## 2 views, each of them right

- NVML: "I read the parent's sum, add my part, and write it back. So its sum is right."
- Container software: "NVIDIA says that I should use NVML. So I call it each time a container starts."
- If 2 containers start together, each call reads the same old sum. Then 1 part gets lost.

[NVIDIA's page](https://docs.nvidia.com/deploy/mps/mpsv3-memory-partitioning.html) says that each parent "equals the sum of its subtree's leaf soft limits", and that one should "always set limits through `nvidia-smi` or NVML". It says nothing about calls at same time.

## Proof

| test | parent is wrong |
|---|---|
| `nvidia-smi memory-limits` for 8 groups together, real Turing chip, driver 620.85.02, Linux 7.4 | **9 of 15** |
| same, one after another | 0 of 15 |
| NVIDIA's container program `nvidia-cdi-hook` 1.20.3, as NVIDIA ships it, 8 calls together, same chip | **4 of 20** |
| same, one after another | 0 of 20 |
| same program, built from source, 8 calls together | **21 of 60** |
| same source and same compiler, with [repair](repair.patch) | **0 of 60** |

Without repair, this program also failed in 2 of 480 calls: `failed to set memory limits for gpu ...: Invalid Argument`. With repair, 0 of 480. If it fails, a container does not start.

[lost-promises.sh](lost-promises.sh) is the test with `nvidia-smi`, [start-together.sh](start-together.sh) the one with NVIDIA's container program. [real-containers.sh](real-containers.sh) starts real containers with runc, as Docker and Kubernetes do. It ran only in a virtual computer until now.

**What this does not show yet:** a real container which did not start, a test with Docker or Kubernetes, or a program which really lost memory. It shows a wrong number in the parent. Linux then shares this too small number among all children, so each of them is protected less than promised.

## Who is hit, from reading code of 1 January 2027

| software | |
|---|---|
| [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-container-toolkit), since 1.20 | calls NVML at each container start, without a lock. A limit alone is enough: then the promise becomes as big as the limit |
| [KAI Scheduler](https://github.com/kai-scheduler/KAI-Scheduler) | sets a promise for each program |
| [HAMi](https://github.com/Project-HAMi/HAMi) | not hit, it sets each promise to 0 |

## Repair

- Best place is NVML itself, which is closed source.
- [repair.patch](repair.patch) for NVIDIA Container Toolkit 1.20.3, 33 lines: take a lock on `/sys/fs/cgroup` around this call, so containers do it one after another. It does not help `nvidia-smi` or other programs which use NVML.

Small find on the way: NVIDIA's page shows `nvidia-smi memory-limits --set`. The tool 620.85.02 refuses it: `Option "--set" is not recognized.` It works without that word.
