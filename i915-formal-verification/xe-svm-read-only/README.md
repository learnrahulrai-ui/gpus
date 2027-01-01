# Bug 56: GPU may not read memory which is read-only

**In short:** A program lets an Intel GPU read a table of constants, or a file which it opened only for reading. Intel's driver refuses, and that GPU job dies. Drivers for AMD and NVIDIA (nouveau) allow it.

Newest code of 1 January 2027 (drm-xe-next `956b03b2ecdd`). It is so since shared memory came to xe in Linux 6.15. Not run on a real Intel GPU.

## 1. Words

| word | meaning |
|---|---|
| shared memory (SVM) | a GPU uses normal memory of a program directly, without copying. Newer Intel chips can do it: Lunar Lake, Battlemage, Crescent Island |
| read-only memory | memory which a program may read, but not write. Constants of a program are like that, and files which were opened only for reading |
| page fault | GPU touches memory which it does not know yet. Driver looks it up and tells GPU where it is |
| prefetch | a program tells driver in advance which memory GPU will need |

## 2. Why it happens: 2 views, each of them right

| who | view | where |
|---|---|---|
| Linux memory code | for reading, a right to read is enough | `hmm_range_fault()` |
| Intel's driver | shared memory is 1 big area of whole program, and a GPU may write there. So always ask for a right to write | `xe_svm.c`: `.read_only = xe_vma_read_only(vma)` |

That big area is never marked read-only. So driver asks for a right to write for **every** page fault, even if GPU only reads. For read-only memory answer is no: `drm_gpusvm_range_find_or_insert()` returns `-EPERM`. AMD's driver looks at rights of that memory instead (`kfd_svm.c`: `readonly = !(vma->vm_flags & VM_WRITE)`), nouveau looks at what GPU wants (`nouveau_svm.c`).

## 3. What was run

Intel's real code for page faults and prefetch, on a Linux which runs as an ordinary program (User Mode Linux). Only GPU itself is pretended.

| memory | today: GPU reads | with patches: GPU reads | with patches: GPU writes |
|---|---|---|---|
| file, reading and writing | right value | right value | works |
| file, reading only | **refused** | right value | refused, as it must be |
| empty memory, reading only | **refused** | right value | refused |
| same file, program allows writing later (`mprotect`) | right value | right value | works |
| same file, program forbids writing again | **refused** | right value | refused |
| prefetch of a file, reading only | **fails** | works | refused |

Hard test: a program changed rights 202679 times in 15 seconds while GPU was reading and writing. 0 wrong values, 0 endless faults.

Patches build without warnings (`W=1`) for x86 with and without shared memory, and for User Mode Linux. `checkpatch.pl --strict`: only signature is missing.

## 4. Who runs into it

- Programs which give a GPU a pointer to constants, or to a file which is mapped for reading, for example a big model file.
- It matters more now: for Crescent Island, Intel's compute software [switched shared memory on by default](https://phoronix.com/news/Intel-Compute-26.40.40196.8).
- I know of no report by a user.

## 5. Limits

- Not run on a real GPU.
- If a program makes only a part of a range read-only, whole range is mapped read-only. GPU writes to its other part are refused. Today each access to such a range is refused, so it is not worse, but a better way may be to split that range. So these patches are a proposal (RFC).
- Searched on 1 January 2027: list of intel-xe by web search, 3 times. No report and no patch for xe. An early version of this code (January 2024) did look at rights of memory.
- **Known on AMD's side:** Honglei Huang (AMD) uses same shared code for a new version of AMD's driver, met this fault in May 2026 and worked around it there: "the drm gpu svm framework denies no RO flag range insert for RO VMAs, so treat -EPERM as an indication of RO and retry" ([series](https://ratatoskr.run/dri-devel/2026/08/17362475/t), not merged yet). So patch 1 helps AMD's driver too.

## 6. Files

| file | what |
|---|---|
| `0001-…patch`, `0002-…patch` | repair: shared code, then xe. A human signs and sends them |
| `cover.txt` | letter in front of them |

Test program is private and can be had on request, as Linux rules ask for finds made with AI.
