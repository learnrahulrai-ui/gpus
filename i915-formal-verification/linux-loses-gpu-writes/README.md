# Bug 61: Linux throws away what a GPU wrote

State of 2 January 2027: **proven on released Linux 7.4 with Linux's own test device. Repair is ready and tested. Not sent yet.** Not run on a real GPU yet. Found and written with AI assistants.

## Core

A GPU writes its results into normal RAM. Later RAM gets tight. Linux drops these pages without saving them. No error, no message.

**Question: a GPU writes 8192 pages of shared memory, then its program uses 56 MB for something else. Limit: 64 MB of RAM, rest goes to swap. How many pages still have their results?**
Answer: **1709.** All others are zeros. If a CPU writes these pages: 8192.

## Why this is so annoying

1. **Your program is right, your GPU is right, and your result is wrong.** Nobody reports an error. With Microsoft's hypervisor it is not a GPU which writes, but a whole virtual machine: pieces of its RAM change back.
2. **It happens only when RAM is tight.** Try again, and all is fine. It looks like broken hardware.
3. **Sometimes old results come back** instead of zeros. They look real. You can only see it if you know what should be there.

## From its start, in 5 steps

**Step 1. What is a page?** Linux handles RAM in pieces of 4096 bytes. Each piece is a page.
Question: how many pages are 32 MB? Answer: 32 × 1024 × 1024 / 4096 = 8192.

**Step 2. What does Linux do when RAM is tight?** It takes pages away from programs. If a page holds something new, Linux saves it on disk before (swap). If not, it simply drops it: zeros can be made again, and old data are still in swap.
Question: 8192 pages, 1709 hold something new. How many does Linux save? Answer: 1709. It drops 6483.

**Step 3. How does Linux know that a page holds something new?** Each page has a mark, called dirty bit. When a CPU writes to a page, its hardware sets this mark by itself.
Question: a CPU writes 100 pages. How many marks are set? Answer: 100.

**Step 4. What does a GPU do?** It has its own list of pages. Linux's part HMM (Heterogeneous Memory Management) tells a driver which pages its GPU may write. HMM asks: "may a CPU write this page?" If yes, a GPU may write, too.
Question: a GPU writes 100 such pages. How many marks are set? Answer: **0.** A GPU does not set marks of a CPU. Nobody else does it.

**Step 5. RAM gets tight.** Linux sees 100 pages without a mark.
Question: how many does it save? Answer: 0. All 100 results are gone.

## 2 beliefs, each of them right

| who | belief | when is it wrong? |
|---|---|---|
| Linux's memory code | "A page without a mark holds nothing new, so I can drop it." | only a CPU sets marks |
| HMM | "If a CPU may write this page, a GPU may write it, too. Nobody needs to know." | Linux must know that it was written |

No tool which checks code can see this: each part does what its author wanted.

## When is a page writable, but without a mark?

Often. Number = pages lost out of 1024, when Linux takes them:

| situation | lost | what comes back |
|---|---|---|
| shared memory (`/dev/shm`, memfd) which a CPU has only read until now | 1024 | zeros |
| normal memory which was in swap and was read again | 1024 | **old data** |
| normal memory after `MADV_FREE`, which some `free()` functions use | 1024 | zeros |
| fresh memory, written before anybody read it | 0 | all is fine |

## How could this happen? 3 dates

- **8 September 2017.** HMM is born, written at Red Hat with engineers from NVIDIA. Its manual speaks about reading and writing, never about this mark.
- **24 May 2019.** AMD's driver did set this mark. AMD moves to HMM and [removes it](https://git.kernel.org/torvalds/c/899fbde14646), with this reason: "HMM does not pin the page …, so remove related operations like release_pages(), put_page(), mark_page_dirty()". Sounds right, but a mark has nothing to do with pinning. Intel's and nouveau's drivers were written like that, too.
- **4 December 2026.** Linux's memory experts [repair this](https://git.kernel.org/torvalds/c/eab5586b105f) for pages which were in a GPU's own memory, and call it low urgency, because it needs `MADV_FREE`. Normal RAM has this problem, too, and there it needs no `MADV_FREE`. That part stayed open.

## Who is hit, from reading code of 1 January 2027

| driver | uses HMM for | sets this mark? |
|---|---|---|
| AMD `amdgpu`, `amdkfd` | normal memory for OpenCL, HIP, Vulkan (userptr), and shared virtual memory | no |
| Intel `xe` | normal memory for SYCL and Level Zero (SVM, userptr) | no |
| nouveau | SVM | no |
| NVIDIA's open driver 620 | CUDA on normal memory (`malloc`) | no |
| **Microsoft's hypervisor** (`mshv`) | **whole RAM of a virtual machine** | no |
| RDMA network cards | memory on demand | **yes**, `set_page_dirty()` |

## Proof

Released Linux 7.4.0 in a virtual computer. Device: `test_hmm`, which Linux's developers use to test HMM.

| test | without repair | with repair |
|---|---|---|
| 1024 pages, Linux is asked to take them (`MADV_PAGEOUT`), 3 situations above | 0, 0 and 0 survive | 1024, 1024 and 1024 |
| 8192 pages of shared memory, 64 MB limit, no special command | 1709 to 1712 survive, 4 of 4 runs | 8192 |
| 8192 pages of normal memory, same limit | 8180 to 8192 survive | 8192 |
| 2 new tests for Linux's own test suite | 2 fail | 2 pass |
| all 78 old tests of this suite | 38 pass, 40 are skipped | same |

[A small model](model/WhoSaysWritten.tla) in TLA+ has 1 page, a CPU, a device, and a Linux which may take this page at any moment. Without repair it finds a loss in 4 steps: CPU reads, device gets this page, device writes, Linux takes it. With repair it checks all 35 possible states: nothing gets lost.

## Repair

[Patch 1](0001-mm-hmm-don-t-report-clean-pages-as-writable.patch) changes HMM and its manual, so all drivers are safe with 1 change: HMM says "a GPU may write" only if this mark is set already. If it is not, HMM does what Linux does for a CPU: it makes a write fault, and that sets this mark. Linux never removes it without telling drivers before. I checked each place which removes it.

[Patch 2](0002-selftests-mm-test-that-reclaim-keeps-what-a-device-w.patch) adds 2 tests to Linux's test suite.

**Not tested:** a real GPU, and a whole kernel built with this patch. My patched copy of `mm/hmm.c` ran inside a module.

## Its twin: shared buffers (udmabuf). Visible without any GPU

`udmabuf` turns shared memory of a program into a buffer for GPUs and displays. Virtual machines use it for graphics: a GPU writes into RAM of a guest. This driver, too, never says that somebody wrote.

**Question: a program writes 1024 pages through such a buffer and closes it. RAM gets tight. How many pages are left?** Answer: **0**, all zeros. Written into the same memory directly: 1024. Shown on Linux of 1 January 2027, with a normal program. With [this patch](udmabuf/0001-udmabuf-Mark-the-folios-dirty-before-unpinning-them.patch): 1024.

## Was it known?

Nobody has reported it for Linux, as far as I can find (Linux's memory and graphics mailing lists, 1 January 2027). On 23 December, a review bot wrote a similar remark about 1 hobby rewrite of NVIDIA's driver: "Permission to write is not dirty-page accounting."
