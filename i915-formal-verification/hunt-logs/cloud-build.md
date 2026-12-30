# Log: building Intel's compiler in the cloud, and what turned up meanwhile (24 December 2026)

Machine: 4 cores, 15 GB memory, no Intel GPU.

## 09:16 UTC start
- Goal: build Intel's official compiler (IGC) from today's source with LLVM 17, which Intel calls its production version. First
  untouched, then with draft repairs. Then run same tests on both.
- Meanwhile: look at 45 failing random kernels which nobody has examined.

## 09:20 UTC
- Source: master f690610e1848 (24 December, 01:53). LLVM 17.0.6, LLD, Clang, OpenCL-Clang and SPIR-V translator from Ubuntu 24.04. Configured
  at first attempt. Vector compiler (a separate part) is left out.
- One line of source is skipped in local build: `setErrorHandlingKind` (Ubuntu's SPIR-V translator is older). It is about error messages.

## 09:25 UTC two new strong faults
- 12 of 45 failing kernels have same cause: clustered reduction inside an "if" writes its result into sleeping lanes too.
  Cause: last instruction has "no mask". (Bug 44)
- Minus sign gets lost: `v = -q; s = 1 - q;` with 16-bit numbers inside an "if". Cause: `propagateType()` in last compiler stage rebuilds
  inputs and forgets their sign. (Bug 43)
- Both: every chip from Skylake to Panther Lake, every version from 2.5.6 to today's source, also Ubuntu 24.04's normal package.
- Nobody has reported them at Intel (issue list searched).
- Dropped: `(a - 24) + 1` merged with a wrong "never overflows" promise. Real in builds with LLVM 22, but already repaired in today's source.
- Rest of 45: 17 are byte or half swaps in place (bug 16, some with 64-bit halves), 5 are multiply-high of 16-bit numbers (already repaired), 1 is
  bug 17, 3 are `sub_sat(0, smallest number)`, 1 is `rhadd` of biggest number, 4 are a weakness of my model (-(-32768)), rest above.

## 09:29 UTC
- Build runs: about half of steps done. Repairs for both new faults are written, not compiled yet.
- Check program for a real chip has new tests M1, M2, C1. Verified: wrong with four builds on two chips in my model, controls right.

## 09:37 UTC
- Two more faults of same family found, "result is written piece by piece into its own input":
  - red and blue of a pixel swapped inside an "if": red is lost (Bug 45). Function `EmitRepack4i8`, also `EmitPack4i8`.
  - halves of a 64-bit number: `x = swapped halves of x, xor key` inside an "if", and in newest version `x = (x << 32) | next` in a loop (Bug 46).
- Draft repair for both written (not compiled yet), new tests P1, H1, H2 in check program. In my model: wrong with several builds, controls right.
- Build: two small things had to be changed in local copy because Ubuntu's LLVM 17 and SPIR-V translator differ from Intel's: one option about
  error messages left out, one missing header line added. About two thirds of steps are done.

## 09:49 UTC
- My chip model now also runs machine code for Arc A-series (32-byte registers, no 64-bit arithmetic). First 12 basic operations agree on all lane counts.
- Bugs 16, 43 and 45 confirmed there too with three builds. Bug 46 does not exist there (that code is only for chips with 64-byte registers).
- Random kernels on Arc A-series, first 2600: known faults again, and two things which Intel has already repaired in newest source, so they are not counted:
  - `mul_hi(a, (ulong)n)` with 32-bit `n` crashes compilers built with LLVM 22 (2.43.10, 2.44.5) on every chip.
  - `a * b + (ushort)(-y)`: cut to 16 bits is forgotten (2.40.14 to 2.44.5).
- Read and dropped: "same value" step (LVN) may put a minus on a constant used by a logic operation, where minus means "flip bits". I found no program
  which gets there, because constants of logic operations are never kept in registers.
- Build: about 1330 of 1558 steps.

## 10:13 UTC compiler is built, repairs are tested
- 09:53: Intel's compiler from today's source is built (866 MB library), untouched. It makes code for Arc A-series, Battlemage, Panther Lake.
  Its front part (OpenCL C to SPIR-V) comes from an older ready-made package.
- Untouched, today's source: rotate, byte swap, lost minus, clustered reduction, `x = (x << 32) | next` are wrong. Red and blue is right in this build: with LLVM 17
  that function is not reached for simple cases, code itself is unchanged.
- 09:56: same with my repairs: whole check list right, on Arc A-series, Battlemage, Panther Lake. Controls right.
- Random programs on repaired compiler found a mistake in my own repair (safety copy took a quarter of a register for shuffled bytes). Corrected, tested.
- Random programs also found two more old faults, now with repair: sign of a byte product (Bug 47), dot product with 16-bit input (Bug 48).
- One suspicion dropped: "subtract with limit" was a mistake of my chip model (minus of smallest 16-bit number). Model corrected.
- Broadcast tests do not run in this build: Ubuntu's SPIR-V translator writes names of that function in an older way.
- Real programs with "this case happened" messages in repaired compiler: darktable (37 files), GEGL (46), part of OpenCV (39), ArrayFire (8), pocl's tests: none hit so far.

## 10:25 UTC a real program is hit
- hashcat (password recovery, Ubuntu's own 6.2.6): its unchanged MD5 program, rule "backwards". I gave it 32 passwords, each already in its word list, and asked for each
  after a checksum of its reversed form.
- Every version on Arc A-series, and my build of today's source untouched: 17 of 32 found, every reversed password longer than 16 letters missed. With repairs: 32 of 32.
- Same four destroyed instructions in machine code on Tiger Lake, Alder Lake, Battlemage, also Ubuntu 24.04's stock package. This is bug 16 (byte swap inside a branch).
- Write-up intel-official-compiler/4-HASHCAT.md, with a line anyone can run on a real Intel chip to see "Exhausted" instead of "Cracked".
- Web search: several people report hashcat missing passwords on Intel chips; nobody names this cause. Harness runner tools/intel-compiler-fuzzer/real/hcrun.py.

## 10:29 UTC hashcat: wider than MD5
- Rule "backwards" uses shared code (reverse_block), so every "optimized" hash program with rules goes through it. Sweep of 60+ such programs: byte-swap shape in each.
- Confirmed same destroyed block in machine code for NTLM (m01000, most-used real mode) on Arc A-series, Alder Lake, Battlemage, and raw SHA1 (m00100) on Arc A-series.
- Proven end to end (program misses password): MD5. Others have same machine code; per-mode run left to do.

## 10:32 UTC triage of candidates from repaired compiler
- Random programs on repaired compiler, around 1000: after repairs, survivors fall to a handful.
- Of those, dp4a with a 16-bit immediate was a gap in my model (hardware expands such an immediate its own way; Intel's HWConformity makes it on purpose). Model now marks it uncertain, not wrong. Model carried to tools/gpu-core-model.
- Rest are 1 to 3 lanes different, all at value -128 (most negative 8-bit number) after a negate, min, max or add-with-limit. These are corner cases; set aside per scope (not off-by-one / edge hunting).
- Broad faults after repairs: none found.

## 10:36 UTC repaired compiler: broad check
- Random programs on repaired compiler, Battlemage, Panther Lake, Arc A-series, over 5000 more: zero broad wrong answers. Only a few lanes differ at value -128 (corner), and
  dp4a with a nonzero 16-bit immediate, which is a limit of my model, not a fault.
- So after repairs, large random testing finds no broad fault. Model carried to tools/gpu-core-model.

## 10:40 UTC NTLM proven end to end
- Wrote a small MD4 (tools/intel-compiler-fuzzer/real/md4.py) so hashcat's NTLM program can be run in my model.
- hashcat's unchanged NTLM program (m01000_s04), Arc A-series, 2.43.10 and 2.44.5: no rule finds all 32; rule "backwards" finds 21 of 32, misses every reversed password of 17 letters
  or more. With repairs: 32 of 32. NTLM is what most real password work uses.

## 10:42 UTC Mesa re-check
- Mesa main is at f725b21 (23 Dec). All draft fixes still apply to it: 6 of 6 brw fixes in sequence, 16 of 16 jay trial repairs in sequence. Nothing bit-rotted.
- Mesa rules forbid me submitting there; these stay study-only, you report in your own words.

## 10:42 UTC cloud task list: done
- Built Intel's compiler with repairs and tested: done (8 new bugs 43..48, each repair compiled and tested against today's master).
- Every other technical thing in cloud: chip model grown to Arc A-series; hashcat proven hit on MD5 and NTLM end to end; large random testing on repaired build finds no broad fault; Mesa fixes re-checked.
- Pushed to GitHub many times through the window. Nothing to send out; you raise and sign later.

## 17:01 UTC completeness
- Wrote intel-official-compiler/5-BUILD-AND-TEST.md: full recipe to build IGC from today's source, untouched and repaired, and run checks. Was only in shell history before.
- Checked: model in tools/gpu-core-model is my latest (Arc A-series + dp4a limit); real-program harness (hcrun, rule, md4, run, hc, inpl) is in tools/intel-compiler-fuzzer/real.
- Not put in repo on purpose: triaged corner-case kernels (noise, not findings), private kernel tests, mail drafts, personal data.

## 17:36 UTC TLA+: xe SVM bind, verified safe + why
- Hunted a steady-state collision in xe SVM (no reset/teardown): bind sets present+clears invalidated; MMU notifier sets invalidated; validity = present AND NOT invalidated.
- Found the subtle part: range_present_and_invalidated_tile clears invalidated unconditionally, which looks wrong, but is right because notifier_lock is held across the pages_valid re-check (xe_pt_svm_userptr_pre_commit) through the clear, released late in xe_pt_update_ops_run.
- Modeled it in TLA+ (xe-svm-stale-map/SvmBind.tla). TLC: current discipline upholds NoStaleMapping (no error); naive clear without the lock-span gives a 4-step counterexample (GPU reads stale data while mapping reads valid).
- Honest outcome: current xe is correct here. Value is the formal proof of why the lock discipline is load-bearing, and the counterexample a "tidy-up" patch would hit.

## 17:57 UTC deep check of the rotate bug against primary sources
- Applied a deep-research pass to bug A (rotate). Primary evidence, not snippets:
  - TornadoVM #1339 (UHD 770, IGC 1.0.16510): rotate of a negated value gives rotate of +x. Exactly bug A, on real silicon, found by fuzzing. Open, not reported to Intel.
  - TornadoVM #1338: rotate by abs(a) lowered as rotate by a, same chip. Their fix spells abs as max(x,-x).
  - Intel git (deepened clone): commit dcb92cc "Limit usage of abs srcMod" (Elvin Wang, 25 Nov) fixes the abs-in-ALU sibling but does NOT touch the rotate matcher. Rotate matcher still GetSource(true); never changed in 401 commits.
  - Built from current master: rotate still drops the negation. Bug A is live and unreported to Intel.
- Non-finding ruled out honestly: max(abs(x),2) "crash" was an ill-typed max(uint,int) in my test kernel, not a compiler bug.
- Net: bug A is the most submission-ready find — live in today's source, confirmed on hardware by a third party, root cause + fix in hand, novel to Intel.

## 25 December 2026: corrections, and a new bug
- Entry "17:36 UTC TLA+: xe SVM bind, verified safe + why" above is wrong. Its model did not model any lock, it named a wrong lock mode and a wrong check, and it left out prefetch. Replaced.
- While repairing it: new model with page fault worker and prefetch as separate actors. TLC: each alone holds, together broken. A prefetch drops range->lock after it has mapped pages, prepares and writes entries without it, and runs beside page faults since commit 53e76bde11df (6 August 2026).
- Confirmed with xe's own code on User Mode Linux: with a hook 16 of 16 entries lead to old pages; without any waiting hook wrong entries within seconds on 4 CPUs. First tries without hook found nothing (1 CPU; then a GPU model whose threads were all stuck behind that same prefetch).
- Repair (prefetch keeps range->lock until entries are written): all pass, lock checker quiet. See `xe-svm-stale-map/`.
- Compiler pages: several "corrections" of 24 December were wrong (red/blue "fixed in master", rotate of abs "fixed", dot product "not on Battlemage", 8-bit product "not current"). Re-tested on Battlemage, Panther Lake, Arc A-series and repaired.
- Rotate repair was built alone for the first time: all rotate forms right, nothing else changes.
- Night finds sorted again (`sort_finds.py`): all drafts cure 119 of 142 wrong-answer finds, 23 still fail. Entries of 24 December which say that no broad fault is left are wrong. The 23 kernels are in `tools/intel-compiler-fuzzer/finds-2026-12-24/`, not examined.
- Looked at and fine: popcount, count of leading zeros, bit reverse, shifts, high half of a product, rounded average, 3-input add and select keep a minus on their input. Only rotate loses it.
- Checked where new xe bug is: Linux 7.4 (20 December), Linus' tree, drm-tip and drm-xe-next (24 December). Series which opened it: 941bcc1a4bbf, 53e76bde11df, 65d3bfa42c14 (6 August 2026). Intel's compiler: rotate code unchanged in master dc90fed (24 December).
- **Bug 49 is not new.** Matthew Brost at Intel posted a repair on 22 December (intel-xe mail 156309). Found by reading list titles, which I had wrongly believed to be closed to programs. Own patch is not sent.
- Their repair tested with own test, changed so that it also looks at entries written by a prefetch worker: 5 of 5 cases ok, same range several times ok, 0 of 24560 ranges wrong in 90 s on 4 CPUs. Control without their `range->lock`: cases 4 and 5 fail. Today's driver with changed test: cases 4 and 5 fail. Also with `kunit.py` on a clean tree.
- Prediction "same gap for userptr": wrong. xe keeps VM lock for write when a userptr is prefetched. 4 of 4 cases ok, free run ok.
- All other kernel finds checked against titles of November and December on intel-xe and dri-devel: nobody posted them. Nearest: "Leave a remap remnant without pages invalidated" (23 December), a neighbour of bug 11. Our 6 page table patches apply on top of it.
- Read: "Flush L2 asynchronously in xe_bo_trigger_rebind()", version 4, not merged. AI review on list has already found that fences of several tiles overwrite each other. Not pursued.

## 29 December: open random finds examined, bugs 50 and 51
- 23 open finds sorted: 8 need extreme numbers (dropped), 5 are clustered reductions of 64-bit numbers inside `if` (bug 44 again, draft does not cover 64 bit), 1 is bug 17. `e-5016801` and `night1-11500549` led to a new class: lane number of a broadcast is lost.
- Cause: `GetRegionModifier()` folds a constant-lane broadcast even with `regioning = false`; `EmitUnpack4i8`, `EmitPack4i8`, `EmitSubPair` never apply region and offset. Same in master e64993d of 29 December.
- Sweep over about 1000 operation/input pairs per setup (`lane.py`): floats, 8 bit and 16 bit fine; wrong: byte extraction, byte packing, 64-bit minus, and (cause open) 64-bit multiply.
- OpenVINO `mmad.cl`, unchanged: right with 2.40.14, wrong with 2.43.10, 2.43.11, 2.44.5, f690610. Control with unknown lane number right in all 32 runs. Machine code: 240 scalar byte reads, all from lane 0.
- Mistakes on the way: a broadcast inside `?:` is not allowed code (test corrected); a first control was folded away by the compiler (replaced).
- Reply of 28 December to the userptr patch answered with the model: see `xe-userptr-tlb/README.md`.

## 30 December: everything checked again before sending
- Mailing lists: no new mail about our patches since 28 December, nobody else posted these finds. GitHub pull request: no comments.
- Intel's kernel tree 956b03b2ecdd: all patches apply, alone and together, and every "is it still there" check in job files gives expected output.
- IGC 17a09073: `PatternMatchPass.cpp` same as on 29 December, functions behind bugs 50 and 51 unchanged, all 8 drafts apply. Commit 70989973 of 29 December ("Fix int64 sub-group reductions on partial int64 platforms") is about another fault: result 0 on every lane.
- Userptr version 2 rewritten: same code, comment and commit message now say why the call in the second branch stays. Job file, notes and model in it are new, unpacked and tested.
- Laptop check program has tests L1, L2, L3, L-control. Right on an ordinary processor; in the model L1 and L3 wrong everywhere from 2.40.14 on, L2 wrong on Arc A-series. With normal package of Ubuntu 24.04 (1.0.15468): 64-bit minus wrong on Ice Lake and newer, byte cases right.

## 30 December, later: bug 52
- New random tester `memz.py`: 64 bytes of memory per lane, written and read in every size and at every place, plus a second kernel in the same file. 9000 kernels on Battlemage with 2.44.5: 28 bad ones, most of them right when compiled alone. With a private array instead of global memory far more: 1 of 60.
- Shrunk kernel 100605: a store went to a garbage address. Listing before register allocation showed writes outside of a variable. Rule "every access ends inside its own variable" became `oob.py`; it needs no expected answer.
- Same kernels are right with 2.43.10, 2.43.11 and 2.40.14. Master f690610 still wrong for some.
- Suspects that were not it: DeSSA, variable reuse (their switches do nothing in a release build, so that first test was worthless), VectorAlias, private memory transpose.
- Cause: `MatchPackPair` / `EmitPackPair`, commit 3ffd3ee2 of 29 October. Result variable has room only for used elements, shortcut writes all. Prediction "same for its input, so pictures are hit" was right: 7 of 16 pairs.
- First test with sampler and with read-and-write images: right, because there the vector goes through a conversion which the shortcut refuses.
- Not affected although written by hand too: `BitcastSearch()` (its vector is read by a bitcast, so nothing is left out).
- Issue list of IGC read on 30 December: nobody reported it. Newest issue: 526.

## 30 December, evening: reports for all other compiler bugs
- 8 reports written. Every quoted line of machine code was compared with fresh dumps (32 of 32 found). Every example number comes from running compiled programs in the model.
- Corrected on the way: `add_sat(x, x)` is wrong for every x except 0, not only for negative ones; cause shown in dumps (guard `x > 0` is gone after optimization). Clustered reduction: 32-bit `mul` is right, 64-bit `add` is right on Battlemage. Mixed bytes of 2 numbers: 107 of 300 random choices wrong with 2.40.14, 2.43.10, 2.44.5; 39 of 300 with 2.43.11 and master.
- All 9 drafts apply to IGC 17a09073.
- Table of all check tests, 5 versions, 3 chips, 16 and 32 lanes: every control test right everywhere.
