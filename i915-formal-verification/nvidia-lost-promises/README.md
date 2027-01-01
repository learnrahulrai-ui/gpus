# Bug 60: containers which start together lose their promise of GPU memory, and a few do not start

State of 2 January 2027: **shown on a real chip with real containers, and reported to NVIDIA: [issue 2317](https://github.com/NVIDIA/nvidia-container-toolkit/issues/2317).** Found and written with AI assistants.

## Words

- **Container:** a closed group of programs. Kubernetes starts many of them on 1 computer.
- **Promise:** this much GPU memory always stays with a container. NVIDIA calls it soft limit or request, Linux calls it `dmem.min`.
- **Parent:** containers sit inside a bigger group. Its own promise must be the sum of all promises inside it.
- **NVML:** a library in NVIDIA's driver. `nvidia-smi` and container software use it.

## What goes wrong

8 containers get a promise of 64 MB each, at same time. Their parent should have 512 MB then. Often it has only 448 or 384. Each container still shows its 64 MB, and nobody sees an error. Sometimes NVIDIA's program fails instead, and then a container does not start.

## 2 views, each of them right

- NVML: "I read the parent's sum, add my part, and write it back. So its sum is right."
- Container software: "NVIDIA says that I should use NVML. So I call it each time a container starts."
- If 2 containers start together, each call reads the same old sum. Then 1 part gets lost.

[NVIDIA's page](https://docs.nvidia.com/deploy/mps/mpsv3-memory-partitioning.html) says that each parent "equals the sum of its subtree's leaf soft limits", and that one should "always set limits through `nvidia-smi` or NVML". It says nothing about calls at same time.

## Proof

Real containers, started with runc 1.5.3, 8 together, 300 times, on a Turing chip with driver 620.85.02 and Linux 7.4:

| NVIDIA's container program `nvidia-cdi-hook` 1.20.3 | containers which did not start | parent is wrong |
|---|---|---|
| as it is | **4 of 2400** | **83 of 300** |
| same source, same compiler, with [repair](repair.patch) | **0 of 2400** | **0 of 300** |

All 4 failed with `failed to set memory limits for gpu ...: Invalid Argument`. In at least 79 of these 83 wrong rounds all containers started, without an error.

Earlier tests without containers, same chip:

| test | parent is wrong |
|---|---|
| `nvidia-smi memory-limits` for 8 groups together | **9 of 15** |
| same, one after another | 0 of 15 |
| `nvidia-cdi-hook` 1.20.3, as NVIDIA ships it, 8 calls together | **4 of 20** |
| same, one after another | 0 of 20 |
| same program, built from source, 8 calls together | **21 of 60** |
| same source and same compiler, with repair | **0 of 60** |

[lost-promises.sh](lost-promises.sh) is the test with `nvidia-smi`, [start-together.sh](start-together.sh) calls NVIDIA's container program directly, [real-containers.sh](real-containers.sh) starts real containers with runc. Docker and Kubernetes use runc, too.

**What this does not show yet:** a test with Docker or Kubernetes, or a program which really lost memory. It shows a wrong number in the parent. Linux then shares this too small number among all children, so each of them is protected less than promised.

## What a wrong sum can do

NVIDIA's sharing service is called MPS. [NVIDIA's page](https://docs.nvidia.com/deploy/mps/latest/mpsv3-memory-partitioning.html) says: if GPU memory runs out, MPS may kill a program which is over its promise. NVIDIA's open driver asks Linux whether a program is over it. And Linux uses this parent sum for its answer:

| parent has | container `good` | answer |
|---|---|---|
| 1500 MB, right | promise 900 MB, uses 700 MB | inside |
| 600 MB, because its promise got lost | promise 900 MB, uses 700 MB | `SOFT_LIMIT_EXCEEDED` |

So a container can be reported as over its promise, although it is not. Checked with Linux 7.4 in a virtual computer, with a [small module](who-gets-marked/likenv.c) which asks Linux like NVIDIA's driver does ([steps](who-gets-marked/marked.sh), [result](who-gets-marked/result.txt)).

**Does MPS kill this innocent container? No.** Tested on a real Turing chip on 2 January, 12 rounds: GPU memory runs out, and MPS must kill somebody. In all 12 rounds, 6 of them with a wrong sum, it killed the right program, which used 2820 MB of its promised 100. So MPS is not fooled by a wrong sum, and harm of this bug stays as in issue 2317: wrong sums, and a few containers which do not start.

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
