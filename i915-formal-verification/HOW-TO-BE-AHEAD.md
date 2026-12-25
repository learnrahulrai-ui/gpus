# How to be ahead of Intel's own engineers

State: 25 December 2026. Reason for this page: a bug found here with TLA+ (prefetch, bug 49) had been repaired by Intel's engineer Matthew Brost 3 days before.

## Why they found that bug too

Its code came from a change of August 2026. Its author still works on that code. Belief and code are in same head, so its author notices sooner or later. Same for page-fault worker (bug 1), also from August, same author: they answered that they had a similar idea.

## Where they look

Measured on Intel's public list for driver xe:

- **Each new patch is read by an AI reviewer.** 702 such reviews in December, usually about 20 minutes after a patch was posted. They find real logic faults, also silent ones.
- **What crashes or warns.** 176 different repairs were posted in November and December. By their titles nearly all are about switching off and on, unplugging, restart, error codes, warnings, leaks, timeouts. Exactly what is on our ban list. Only a few are about a healthy GPU which quietly uses wrong memory, and our userptr patch is among them.

## Where they do not look

A fault stays unseen when 3 things come together:

1. **Code is old.** No new patch, so no reviewer is called.
2. **Nothing crashes.** Result is only wrong, so no tool reports anything.
3. **It sits between 2 groups.** Each side is right about its own part, and nobody checks what they promise each other.

Finds which nobody at Intel has written about, by age of code they are in. Each has at least 2 of these 3:

| Find | Code from | Between |
|---|---|---|
| page tables, 6 bugs | December 2023 to August 2025 | shared helper `drm_gpuvm` and xe |
| reply credits | October 2025 | recovery and message channel |
| GPU cache, wrong pages | December 2025 | binding queue and cache list |
| video memory, 3 bugs | August 2026 | cgroup people and TTM people |
| rotate loses a minus | years old, in every version we have | people who write matching rules and people who describe instructions |

## What follows

1. **Leave code of newest months to its author.** Use `tools/patch-mail/known.py` before a find is called new, and on day of sending.
2. **Send what is ready.** A find is worth something until they reach it. An engineer at Intel repaired a neighbour of bug 11 on 23 December.
3. **Start in Intel's compiler.** A wrong number never crashes, code is old, and it sits between 2 groups. All 3 things together. 2 nights of random testing gave more there than anywhere else, and 23 finds are not even looked at: `tools/intel-compiler-fuzzer/finds-2026-12-24/`.
4. **Use TLA+ for a sentence which 2 groups share**, not for code of 1 author. Ask of each such sentence: who relies on it, who keeps it, who checks it? If nobody checks it, model it.
5. **If author was faster, test their repair.** A working test from somebody else is rare, and they need it. See `xe-svm-stale-map/4-TEST-OF-INTELS-REPAIR.md`.

## How it was measured

Archive files `2026-November.txt.gz` and `2026-December.txt.gz` of https://lists.freedesktop.org/archives/intel-xe/ (until 25 December). Repairs: patches with a `Fixes:` line which touch `drivers/gpu/drm/xe`, `drm_gpusvm`, `drm_pagemap`, `drm_gpuvm` or `ttm`, counted by title, without display. Sorted by reading titles, and text of doubtful ones. Reviews: mails of sashiko-bot, time compared with mail they answer (median 21 minutes, 90 % within 56). Age: commit in `Fixes:` line of our patches.
