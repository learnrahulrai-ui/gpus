# Puzzle progress ledger

All entries start as NOT RUN. A source file in GitHub is not a successful reproduction.

| ID | Build | Run | Hand calculation / trace | Evidence saved | Status |
|---|---|---|---|---|---|
| P01 reduction | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P02 pitched rows | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P03 vector tail | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P04 pinned buffer | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P05 stream ordering | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P06 allocation size | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P07 bank conflict | ☐ | ☐ | ☐ | ☐ | NOT RUN |
| P08 WinDbg triage | N/A on Ubuntu | ☐ on Windows | ☐ | ☐ | NOT RUN |

## Run record

Copy this block once per run:

```text
Puzzle ID:
Date and local time:
Git commit:
Machine:
OS and build:
GPU:
Compute capability:
NVIDIA driver:
CUDA Toolkit:
NVCC:
PTXAS:
Compute Sanitizer:
Build command:
Run command:
Input:
Expected result:
Actual result:
Repeat count:
Sanitizer / profiler output:
Control run:
Conclusion supported by this run:
Unresolved questions:
```

## Status rules

- NOT RUN: no local execution evidence.
- BUILT: compiler completed; no claim about runtime correctness.
- RUN: executable ran and output was saved.
- REPRODUCED: the exact failure condition and result were observed and recorded.
- NOT REPRODUCED: the tested environment did not show the failure; this does not prove the code is correct under all schedules or hardware.
- INCONCLUSIVE: required tool, hardware, symbols or trigger was unavailable.

Never mark P05 correct because a few runs returned 7. A run without a stale read does not establish a cross-stream ordering guarantee.
