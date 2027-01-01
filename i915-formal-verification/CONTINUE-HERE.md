# Continue here

**Since 31 December finds are being sent. Order, links and commands: [ready-to-send/README.md](ready-to-send/README.md).** It replaces part 2 below.

For an agent or a human who starts without any memory. State: 30 December 2026. On that day all kernel patches applied to newest Intel tree (956b03b2ecdd), all compiler drafts to newest IGC source (17a09073), and nobody else had posted these finds.

**Say this to a new agent:** "Repo learnrahulrai-ui/gpus, branch `claude/awesome-hawking-mf13cx`. Read `i915-formal-verification/CONTINUE-HERE.md`, then do part 2."

Everything is on that branch (draft pull request 1). `main` does not have it. Do not delete branch before it is merged.

## 1. What is here

| Open this | For |
|---|---|
| `ALL-BUGS.md` | all 58 bugs, state of each, links to explanation, patch, steps |
| `xe-svm-stale-map/` | prefetch writes old pages into GPU page tables. Found with TLA+, but Intel posted own repair on 22 December, before us. Test report for them is ready |
| `HOW-TO-BE-AHEAD.md` | why Intel found that bug too, where they do not look, and what follows for next hunt |
| `xe-mert-flush/` | **newest (30 December, 12:50 UTC):** Intel driver, 1 GPU shared by virtual machines. Memory goes back while 1 address cache still knows it. Patch of 1 word |
| `vsock-virtual-machines/` | **30 December, 12:30 UTC:** 2 faults between a virtual machine and its host, shown on released kernels. A normal update 6.18.0 to 6.18.71 breaks programs |
| `intel-official-compiler/PACKED-PAIR-REPORT-FOR-INTEL.md` | **morning of 30 December:** 64-bit numbers are built from wrong registers since release 2.44.0, commit is known. Report ready |
| `intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md` | **widest (29 December):** compiler loses lane number, OpenVINO is hit. Report ready |
| `intel-official-compiler/ROTATE-REPORT-FOR-INTEL.md` | ready report: rotate drops a minus |
| `intel-official-compiler/CURRENT-MASTER-STATUS.md` | what today's Intel compiler gets wrong, on which chip. Raw numbers: `raw-results-2026-12-25.txt` |
| `NOT-JUST-A-SMALL-BUG.md` | answers with numbers when somebody says "this is just ...", and what is still weak |
| `WHERE-TO-HUNT-IN-LINUX.md` | Linux places which need no hardware, best for this human first |
| `KEEP-HUNTING.md` | open leads, places already searched, tools |
| `hunt-logs/` | diary with times |
| `network-hunt/NETWORK-HUNT.md` | instructions for a hunt in Linux networking code, with a packed tool kit |
| `tools/` | random testers, software model of an Intel GPU core, `get-downloads.sh` |

**Not here on purpose:** tests which trigger kernel bugs. Kernel rules (`Documentation/process/security-bugs.rst`) ask to keep them private. Human has all of them in `GPU-HANDOFF.zip` of 25 December, folder `private-do-not-publish/`.

## 2. Open jobs, best first

**Before each job: run `python3 tools/patch-mail/known.py 'words of that bug'` and `check-lists.py` in same folder.** They show whether Intel has it by now, and whether somebody answered.

**Only human can do these** (in this order; human also has a file `SEND-GIFTS.md` with ready mail texts)
1. Userptr (bug 2): answer Matthew Brost's mail of 28 December, then send version 2: `xe-userptr-tlb/AGENT-INSTRUCTIONS-v2.txt`. New text of 30 December, it answers that mail.
2. Packed pair (bug 52): post `intel-official-compiler/PACKED-PAIR-REPORT-FOR-INTEL.md` as an issue. It is a fault of newest releases, so tell them early. Tests Q1 and Q2 of `INTEL-COMPILER-CHECK.md` show it on Lunar Lake, Battlemage, Panther Lake with IGC 2.44.
3. Virtual machines (bug 54): send `vsock-virtual-machines/SEQPACKET-REPORT.txt` as plain text mail. It needs no patch. Bug 53 has a tested patch: `vsock-virtual-machines/AGENT-INSTRUCTIONS.txt`. Bug 55 has a patch which compiles: `xe-mert-flush/`.
4. Lost lane (bugs 50, 51): post `intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md` as an issue. On a laptop with Intel graphics first run `intel-official-compiler/INTEL-COMPILER-CHECK.md` (tests L1, L2, L3).
5. Page-fault worker (bug 1): answer mail of 24 December, then send version 2: `xe-multi-queue/version-2/AGENT-INSTRUCTIONS.txt`.
6. Rotate (bug 15): post `intel-official-compiler/ROTATE-REPORT-FOR-INTEL.md` as an issue of its own.
7. Tell Intel that their prefetch repair passes our test: `xe-svm-stale-map/AGENT-INSTRUCTIONS.txt`. **Own prefetch patch is not sent.**
8. Page tables (bugs 9 to 14), 6 patches: `xe-pte-notes/AGENT-INSTRUCTIONS.txt`. An engineer at Intel (Baoli Zhang) repaired a neighbour of bug 11 on 23 December ([mail](https://lists.freedesktop.org/archives/intel-xe/2026-December/156551.html)). Not same bug, but they are close.
9. TLB timeout (bug 3) version 2, GPU cache (bug 5), reply credits again (bug 4), video memory (bugs 6 to 8): files in column "steps" of `ALL-BUGS.md`.
10. Other compiler bugs, 1 issue at a time. All reports are written since 30 December, folder `intel-official-compiler/`: `BYTE-SWAP`, `LOST-MINUS`, `CLUSTERED-REDUCTION`, `PIECES-IN-PLACE`, `BYTE-PRODUCT-SIGN`, `ADD-SAT`, `DOT-PRODUCT`, `BROADCAST`, each with `-REPORT-FOR-INTEL.md`. Bugs 19 and 20 have no report.

**Agent can do these**
- Shared GPU: other files of same area were not read yet, see `hunt-logs/storage-and-virtual-machines.md`
- vsock (bug 54): write a repair (end marks inside of shared memory) and test it as in `tools/ready-made-kernel/`. Repair of bug 53 is tested and ready
- Packed pair (bug 52): build `draft-fix/DRAFT-packed-pair.patch` and test it with `swz.py`, `imgsym.py`, `natz.py` and tests Q1, Q2. Human said: no builds unless they ask
0. Lost lane (bugs 50, 51): build proposed repair in `LOST-LANE-REPORT-FOR-INTEL.md` and test it with `tools/intel-compiler-fuzzer/lane.py`, `dotm.py`, `ovmmad.py`. Find cause of "also wrong" cases there (64-bit multiply). Human said: no builds unless they ask.
1. `tools/intel-compiler-fuzzer/finds-2026-12-24/`: 23 small kernels which still fail with all draft fixes. Widest first: `night1-11500549`, `e-5020990`, `mdg2-9513390`, `e-5022761`, `e-5017105`. Same wrong numbers with every compiler build, so check own model and own calculation before blaming Intel.
2. xe, next place to look: `HOW-TO-BE-AHEAD.md`, last part.
3. Intel's next version of their prefetch repair: test it as soon as it is posted (private test, `xe-svm-stale-map/AGENT-INSTRUCTIONS.txt`).
4. IGC: `canFoldIntAbsAsModifier()` thinks only about most negative number. Which other instruction has no place for an absolute value?
5. IGC: broadcast fault was never tested in today's source, because helper library was too old.

## 3. Set up a machine again

- Downloads in same versions: `tools/get-downloads.sh FOLDER PART...`
- TLA+: Java 11 or newer, `run.sh` in each folder, `TLA_JAR=` if `tla2tools.jar` is already there.
- Intel's compiler from source: `intel-official-compiler/5-BUILD-AND-TEST.md`. On Ubuntu 24.04 also apply `draft-fix/LOCAL-BUILD-ONLY-ubuntu-llvm17.diff`. Building again after a small change takes a few minutes, a full build much longer.
- Compiler tests: `tools/intel-compiler-fuzzer/`. In these scripts `S` is work folder and `$R` is folder of real programs: put own paths there. `chkmodel.py` runs check program (`CV=` builds, `CD=` chips, `NOT=` tests to skip), `rotate_forms.py`, `byte_orders.py`, `sort_finds.py` repeat tables of 25 December.
- xe on a test kernel: private patch, its text has the command. Several CPUs in User Mode Linux need `seccomp=on ncpus=4`.

## 4. Rules

- Kernel: an AI never adds Signed-off-by and never sends anything. Say that AI helped, say what was not tested, `Fixes:` line, `checkpatch.pl --strict`.
- Mesa: no AI changes in `src/intel/compiler/jay` and other closed folders, no AI merge requests or issues.
- GitHub: this repo is public. No names, mail addresses, passwords, private tests. Never force-push, never merge without being asked.
- Texts for human: short points, answer first, explain each word again, digits, no comparisons with everyday things, say what is proven and what is not.
- Wanted: logic faults where 2 beliefs of engineers are each true and do not fit together, on a healthy machine. Not wanted: security holes, reset and restart, switching off and on, start or end of memory, forgotten checks, off-by-one, porting, rare corner numbers.

## 5. Mistakes made here, so that nobody repeats them

- "Intel fixed it", concluded from 1 program that came out right in 1 build. Test other forms and look at the function itself.
- A TLA+ model with a lock variable which never changed. It proved nothing about that lock. Take each protection away and see that TLC complains.
- A line of source quoted without the `#if` above it. It was only for a debug build.
- "xe is correct here", without asking who else can run at same time. Prefetch was left out, and that was the bug.
- "All finds are cured", without running them again. 23 of 142 were not.
- A test case which "disproved" an older true line, but did not test what that line said.
- "Nobody has reported it", without reading list of last days. I believed that list archive is closed to programs and did not try again. Intel had posted a repair 3 days before. Run `known.py` before a find is called new.
