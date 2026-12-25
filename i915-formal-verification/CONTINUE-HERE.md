# Continue here

For an agent or a human who starts without any memory. State: 25 December 2026.

**Say this to a new agent:** "Repo learnrahulrai-ui/gpus, branch `claude/awesome-hawking-mf13cx`. Read `i915-formal-verification/CONTINUE-HERE.md`, then do part 2."

Everything is on that branch (draft pull request 1). `main` does not have it. Do not delete branch before it is merged.

## 1. What is here

| Open this | For |
|---|---|
| `ALL-BUGS.md` | all 49 bugs, state of each, links to explanation, patch, steps |
| `xe-svm-stale-map/` | newest and best: prefetch writes old pages into GPU page tables, in released Linux 7.4. Found with TLA+ |
| `intel-official-compiler/ROTATE-REPORT-FOR-INTEL.md` | ready report: rotate drops a minus |
| `intel-official-compiler/CURRENT-MASTER-STATUS.md` | what today's Intel compiler gets wrong, on which chip. Raw numbers: `raw-results-2026-12-25.txt` |
| `KEEP-HUNTING.md` | open leads, places already searched, tools |
| `hunt-logs/` | diary with times |
| `network-hunt/NETWORK-HUNT.md` | instructions for a hunt in Linux networking code, with a packed tool kit |
| `tools/` | random testers, software model of an Intel GPU core, `get-downloads.sh` |

**Not here on purpose:** tests which trigger kernel bugs. Kernel rules (`Documentation/process/security-bugs.rst`) ask to keep them private. They were sent to human as files: `GPU-HANDOFF.zip` (24 December) and `PRIVATE-prefetch-test-only-if-maintainers-ask.patch` (25 December).

## 2. Open jobs, best first

**Only human can do these**
1. Send xe prefetch patch. Agent on laptop follows `xe-svm-stale-map/AGENT-INSTRUCTIONS.txt`, human signs and sends. Answers for reviewers: `xe-svm-stale-map/3-NITPICKERS.md`.
2. Post rotate report as an issue at intel/intel-graphics-compiler.
3. Other patches which wait: column "state" in `ALL-BUGS.md`.
4. Run `intel-official-compiler/INTEL-COMPILER-CHECK.md` on a machine with an Intel GPU. No find here was run on real hardware by us.

**Agent can do these**
1. `tools/intel-compiler-fuzzer/finds-2026-12-24/`: 23 small kernels which still fail with all draft fixes. Widest first: `night1-11500549`, `e-5020990`, `mdg2-9513390`, `e-5022761`, `e-5017105`. Same wrong numbers with every compiler build, so check own model and own calculation before blaming Intel.
2. xe, same question elsewhere. Commit 941bcc1a4bbf and its neighbours (6 August 2026) let many workers run side by side. Look for every place which asks "is it mapped / valid / present?" and really means "is it still what I looked at?". Not looked at yet: device memory, several tiles, `madvise` beside a prefetch, other drivers which use `drm_gpusvm_pages_valid()`.
3. xe prefetch patch: test with device memory, measure cost.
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
