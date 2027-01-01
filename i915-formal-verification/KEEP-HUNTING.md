# KEEP HUNTING: open leads, searched places, tools

## 1. Method which worked

1. Take a rule which some part of the system promises ("workers never wait for each
   other", "marked as erased means the GPU has forgotten").
2. Find every other part which relies on that rule. Look for a place which keeps the
   letter of the rule, but not what others read into it.
3. Prove it without a GPU: a formal model, or the real code with a stand-in for the chip,
   or for compilers: random programs, own calculation of the right answer, compare.
4. Shrink it to the smallest case. Read code or machine code by eye. Find the line.
5. Try to destroy your own find: is it known (mailing list, issue lists, open merge
   requests)? Does natural code hit it? Which real program? What would an angry reviewer
   say?
6. Keep a log with real times (`date -u`). Only verified facts.

## 2. Open leads, best first

**Newest leads: part 2 of `CONTINUE-HERE.md`.** Best of them: 23 small kernels in `tools/intel-compiler-fuzzer/finds-2026-12-24/` which fail even with all draft fixes.

**Intel's official compiler (IGC)**
1. `tools/intel-compiler-fuzzer/failing-kernels-not-examined/`: 45 small kernels which gave a
   wrong answer in the last run (compiler 2.44.5, chips Battlemage and Panther Lake). Each
   `.txt` has the kernel. First sort out those which are fault A, B or C again.
   - Building a vector byte by byte inside `if` or `switch`, or shuffles like `.s1210`,
     `.s1023` (seeds 5012208, 6001010, 6001998, 6002251): probably same belief as byte swap.
   - `as_ulong(as_uint2(x).s10)` inside `if`: wrong only in 2.44.5. New function
     `EmitPackPair`, probably writes in place too.
   - `sub_group_clustered_reduce_*` inside `if` / `switch` (seeds 5002450, 5006359, 5007030,
     5012769): first read in the OpenCL text what must happen with sleeping lanes.
   - `sub_sat(0, long)` (seeds 5000281, 6003669).
2. Same tester for SYCL features, for 16-bit float, for images: never tried.
3. Is "read everything before writing" also wrong elsewhere? In `EmitVISAPass.cpp` look at
   every function which emits several moves from a source to a result, and ask if register
   sharing (`DeSSA.cpp`) knows about it.

**Mesa, old compiler (brw)**
4. `tools/shader-compiler-fuzzer/failing-programs-old-compiler/`: reduced programs. Four of 41
   still fail with the draft fixes: three are infinity / not-a-number, one is a wrong region for a
   16-bit constant.

**Linux driver xe**
5. **Done on 1 January 2027: bug 56, `xe-svm-read-only/`.** Shared memory between CPU and GPU refuses memory which the program may only read (for example
   constants or files mapped read-only), even if the GPU only reads it. The GPU job dies. AMD
   and nouveau accept it. Nobody spoke about it on the list in 2025 and 2026. More a gap in
   design than a slip.
6. A hint (`madvise`) on a part of ordinary program memory (userptr) always fails with "bad
   address", because the split asks for address zero. Seen on a test kernel. Not reported.
7. A test-only helper (built with the option which injects userptr invalidations) seems to leave a
   "flush pending" mark behind. Read in code only, debug builds only.

**Ideas never started**
9. Several cards sharing memory (`drm_pagemap`): read only, no test bench.
10. "Fine grained page fault locking" is merged (6 August 2026) and gave bug 49 (`xe-svm-stale-map/`).
    Its author repaired that bug at same time. Prefetch of userptr was checked and is fine (VM lock stays
    held for write). New two-pass bind: not searched.

## 3. Places which were searched and hold up (do not repeat)

- Decompression when a buffer is bound; TTM's memory of buffers which are being copied out;
  two-pass locking before each job; "sticky" placement flags; fair policy of the job scheduler
  (experimental); throwing away buffers which Mesa marked as "not needed" while a job runs;
  amdgpu's budget for moving buffers.
- IGC: 64-bit byte swap, PCG random generator, 16-lane broadcast, plain `+` with broadcast.
- Real programs without damage from byte swap: darktable, pyFAI, silx,
  pyopencl, ufo-filters. (hashcat IS hit, see `intel-official-compiler/4-HASHCAT.md`.)
- Details with times: `hunt-logs/`.

## 4. Tools and how to run them again

Everything was built on Ubuntu 24.04, 4 cores, 15 GB. No GPU needed.

**Everything big, fetched again in the same versions**: `tools/get-downloads.sh FOLDER PART...` gets Intel's kernel tree,
Mesa, five builds of Intel's compiler (with checksums), Intel's test suite, Rattle, TLC and the mailing list.

**Random tester for Intel's official compiler** (`tools/intel-compiler-fuzzer/`)
- `gen.py` makes kernels and right answers, `fuzz.py` compiles and compares, `shrink.py` makes a
  failing kernel small, `camp.py` runs for a long time, `zebin.py` reads Intel's binary format,
  `body.py` runs hand-written kernels, `lst.sh` prints machine code, `chkmodel.py` checks the
  laptop test program.
- Needs: Intel's offline compiler `ocloc` and library `libigc` (Ubuntu: `intel-ocloc`,
  `intel-opencl-icd`; newer: ppa:kobuk-team/intel-graphics; also conda-forge, Arch, Debian), and
  the model below. Paths at the top of `ocl.sh`, `fuzz.py`, `lst.sh` point to the closed machine:
  change them.

**Model of an Intel GPU core** (`tools/gpu-core-model/`)
- `eu.h` executes machine code, `clrun.cpp` runs OpenCL kernels, `fuzz.cpp` + `gen.h` test Mesa's
  compilers, `walk.cpp` and `haz.h` look for missing waits, `glsl.cpp` + `vk.c` take plain shaders.
- `build.sh` needs a Mesa source tree (commit f725b21c8d5c was used) and a build of it.

**Test kernels**
- Page-fault worker: `xe-multi-queue/test/run.sh KERNELTREE` (set `PATCH=` to test another
  version). Few minutes, no GPU, no root.
- Video memory, page tables, GPU cache: these tests trigger the bugs, so they are kept private. Raw output is
  in `raw-test-output.tar.gz` in the folder of each bug.

**Formal models**: every `.tla` file with its `.cfg` files, in the folder of each bug. Run:
`java -cp tla2tools.jar tlc2.TLC -config NAME.cfg MODEL.tla`
(https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar).

**Patch mail tools** (`tools/patch-mail/`): `check-lists.py` shows new mails about these patches on the public
lists, `job.tmpl` and `mkjob.py` make instruction files for a coding agent.
