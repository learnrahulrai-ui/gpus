# 1 odd machine keeps a GPU pod waiting in a whole Kubernetes cluster

Bug 63. Shown on official Kubernetes v1.38.0. Same code since v1.31 (August 2024) and in today's newest version. It hits GPUs of AMD, Intel and NVIDIA alike, because all 3 hand out GPUs through this part of Kubernetes.

## Why this annoys

You have 5 machines with 4 GPUs each. Somebody swaps 1 GPU in machine-1. From now on your training job does not start anywhere. Machines 2 to 5 are free and fit. Kubernetes says:

```
running "DynamicResources" filter plugin: claim default/train, request gpus: cannot add device
gpu.example.com/machine-1/gpu-3 because a claim constraint would not be satisfied
```

You close machine-1 (`kubectl cordon machine-1`). Your job starts immediately, on machine-2.

**Question: how many machines could run this job before you closed machine-1?** Answer: 4. How many did Kubernetes use? 0.

## Needed words

- **Pod**: a program in containers. **Scheduler**: part of Kubernetes which picks a machine for a pod.
- **DRA** (Dynamic Resource Allocation): a driver on each machine publishes a list of its GPUs with properties (model, memory, PCIe root). A pod brings a **claim**, a written wish: "all GPUs of a machine, all of same model".
- **Allocator**: code inside scheduler which compares a claim with GPUs of 1 machine and answers yes or no.

## 4 stories, run on real Kubernetes v1.38.0

| story | claim | fits on | v1.38.0 | with repair |
|---|---|---|---|---|
| 1. machine-1 has 1 GPU of another model | all GPUs of a machine, all of same model | machines 2 to 5 | **waits forever** | runs on machine-2 |
| 2. card-0 sits on a wrong PCIe root, card-1 on a right root | 1 network card and all GPUs, all on same root | card-1 and gpu-0 | **waits forever** | runs |
| 3. GPUs sit on 2 roots | best: all GPUs on same root. If not possible: 1 GPU | 1 GPU | **waits forever** | runs with 1 GPU |
| 4. 1 machine is cut into 40 GPU slices | all GPUs of a machine | 3 machines with 4 GPUs | **waits forever** | runs |

**Question for story 2: you move your GPU line above your card line. Same wish, other order. What happens?** Answer: it runs. Order of lines in a file decides if your pod starts.

**Question for story 3: what does Kubernetes promise for "best, else plan B"?** Its API text says: "the scheduler will only check the second one if it determines that the first one can not be used." Here plan A can not be used, and plan B is never checked.

Full output: [official.txt](official.txt), [repaired.txt](repaired.txt).

## Where its design went wrong

2 parts, 2 authors, 2 opinions about what an error means.

1. **Allocator** searches through combinations. For a wish "all GPUs" it stops everything when a GPU breaks a rule: "It does not make sense to declare a claim where a constraint prevents getting all devices. Treat this as an error."
2. **Scheduler** receives this error and thinks: "This should only fail if there is something wrong with the claim or class. Return an error to abort scheduling of it." It drops all other machines, too.

Author 1 thought about 1 machine and 1 wish. But if a rule holds depends on GPUs of *this* machine, and on a network card that was picked a moment before. Another machine, another card or plan B can be fine.

Kubernetes already has a softer answer for this, `ErrFailedAllocationOnNode` ("no here, go on"). It is used for broken GPU lists. These 2 places forgot it.

**Question: how often does a machine have more than 32 GPU devices?** A server with 8 NVIDIA GPUs, each cut into 7 slices, has 56.

## Repair

[repair.patch](repair.patch) changes 3 allocators (stable, incubating, experimental) and their shared tests:

- A broken rule no longer stops a search. Allocator remembers its reason and goes on with a next card, a plan B or a next machine. Only if nothing fits, you see this reason.
- "More than 32 devices" becomes "no here, go on" when a claim asks for all devices, because how many that are depends on a machine.
- 3 new tests and 2 corrected tests. All fail on old code and pass on new code.

## Proof with random questions

[random-tester/main.go](random-tester/main.go) makes random machines, GPUs, cards, rules, shared GPUs, GPU slices, sick GPUs and claims. My own judge knows only Kubernetes' public API text. It tries all combinations by brute force and compares.

| | random questions | allocator and judge disagree |
|---|---|---|
| v1.38.0 | 24 624 | **3105** (2957 fatal errors where "no" is right, 148 fatal errors where "yes" is right) |
| with repair | 128 896 | **0** |

**Question: what does 0 tell you about all other rules (shared GPUs, slices, counters, sick GPUs)?** Answer: no other disagreement in 128 896 questions. My tester sees no other flaw.

## Try it yourself

No root, no Docker, no GPU. Needs 240 MB and about 1 minute. Machines and GPUs are entries in Kubernetes' database; its scheduler does not see a difference.

```
./get-programs.sh
./cluster.sh ./programs ./show.py
```

Random tester: put `random-tester/main.go` into a folder of [kubernetes/dynamic-resource-allocation](https://github.com/kubernetes/dynamic-resource-allocation), then `go run ./that-folder -secs 20`.

## Not tested

No real GPUs and no real machines took part. Nobody has reviewed this repair yet.

Found with help of an AI assistant (Claude Code).
