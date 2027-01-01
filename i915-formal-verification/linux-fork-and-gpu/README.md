# Bug 62: a program makes a copy of itself, and its GPU changes memory of original and copy

State of 2 January 2027: **proven with Linux's real GPU memory code of 1 January 2027, on a fake device. Repair is ready and tested. Not sent yet.** Not run on a real Intel or AMD chip. Found by a random tester, written with AI assistants.

## Core

A program forks: Linux makes a copy of it. This copy must keep all data as they were at that moment. Then a GPU of its original writes. **This copy sees these new data, too.**

**Question: a program has 1024 pages and forks. Then its GPU writes new data into all of them. How many pages of its copy still hold old data?**
Answer: must be 1024. Is **0**. If a CPU writes: 1024.

## Why this is so annoying

1. **A copy is made to be safe.** Programs fork to save a clean state while they go on computing, or to let helpers read data. Python's `multiprocessing` did this by default on Linux up to version 3.13. R's `mclapply` does it.
2. **Your saved state is a mix** of old and new data. No error. You find out when you need it.
3. **It depends on time.** If a helper reads before this GPU writes, all is fine.

## From its start, in 4 steps

**Step 1. What does fork do?** Copying 8 GB takes long. So Linux copies nothing. Original and copy share all pages, and each loses its right to write.
Question: 2 programs, 1024 pages each. How many pages lie in memory right after a fork? Answer: 1024, not 2048.

**Step 2. Somebody writes.** He has no right to do so. Linux notices this, copies this page, and gives him his own.
Question: a CPU writes 10 pages for its original. How many pages are in memory now? Answer: 1034.

**Step 3. Now a GPU writes.** Its driver asks Linux's part HMM: "may I write this page?" Linux's manual promises: this answer has write access, or this call fails.
Question: how many answers are possible? Answer: 2, yes or an error.

**Step 4. There is a 3rd answer.** If a page lies in this GPU's own memory, HMM says "no error, here it is" and leaves out its flag for write access. Intel's driver sees no error, and writes.
Question: how many pages get copied? Answer: **0.** Original and copy still share all 1024, and a GPU writes into them.

Does it help if data lie in normal RAM? No. Intel's driver moves them into GPU memory before it writes, still shared.

## 2 beliefs, each of them right

| who | belief |
|---|---|
| HMM | "This page lies in your own memory. I need not do anything, I only tell you where it is." |
| driver | "I asked for write access and got no error. So I may write." |

Each is right for a program which never forks.

## Who is hit, from reading code of 1 January 2027

| driver | |
|---|---|
| Intel `xe`, and every driver which uses `drm_gpusvm` | **yes.** It never looks at this flag |
| AMD `amdkfd`, chips with own memory | **yes.** `svm_range_map_to_gpus()` looks only at rights of a whole area. Its authors thought about fork, but only about page faults of a copy |
| NVIDIA's open driver 620 | **no.** NVIDIA knows it. Its [code says](https://github.com/NVIDIA/open-gpu-kernel-modules/blob/620.85.02/kernel-open/nvidia-uvm/uvm_hmm.c): "HMM does not work well with CoW, disable migration if CoW is detected". I found no report to Linux |
| nouveau | other way round: it looks at this flag, and a GPU which wants to write after a fork gets no access |
| Linux's own test device | like nouveau. Linux prints a warning |

## Proof

Linux of 1 January 2027 in a virtual computer. "GPU": a fake device with 48 MB, which uses Linux's real `drm_gpusvm.c` and `drm_pagemap.c`, step by step as their manual shows, and as Intel's driver does.

| 1024 pages, program forks, then writes | pages where its copy sees new data | with repair |
|---|---|---|
| its CPU writes | 0 | 0 |
| its GPU writes, data in RAM | **1024** | 0 |
| its GPU writes, data in GPU memory | **1024** | 0 |

[A small model](model/ForkAndGpu.tla) in TLA+ has 1 page, 2 programs and a GPU. It finds this in 3 steps: fork, GPU gets this page, GPU writes. With repair, all 172 possible states are right.

My random tester did many thousand steps with CPU threads, a GPU, forks, swap, huge pages and more on shared memory. Each page must always hold its newest data. With this repair it found no more errors here.

## Repair

[Patch 1](0001-drm-gpusvm-Copy-device-pages-that-are-shared-after-a.patch), 34 lines in `drm_gpusvm.c`: look at this flag. If it is missing, ask HMM again, but as a stranger to this GPU memory. Then Linux moves these pages to RAM and copies them, as for a CPU. Intel's driver needs no change.

[Patch 2](0002-mm-hmm-document-that-device-private-pages-may-not-be.patch) corrects Linux's manual.

Why not repair HMM itself? I tried it, it works for Intel. But AMD's driver would hang: if Linux asks it to move a page at that moment, it does nothing and says "done", and Linux asks again, without end. So AMD needs an own repair, by people with such a chip.
