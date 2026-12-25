# Night hunt, started 2026-12-23 22:01 UTC

Rules: no offsets, lengths, return checks, error checks, reset, kill, suspend, teardown, security, porting. Looking for wrong beliefs in design: places where two parts of driver believe different things. Prefer things real programs hit.

## 22:02 UTC
- Start. Order of places: decompression at bind time, pipelined eviction fences in TTM, fair policy of job scheduler, shared memory between several cards (drm_pagemap), waiting rules between jobs and buffers (dma_resv usage), newest patches on list which are not merged yet.

## 22:06 UTC
- Decompression at bind time: waits for all earlier jobs of that buffer, skips buffers in RAM on purpose. Only oddity: request is silently ignored in address spaces with page faults + filler pages. Too small, dropped.
- TTM's memory of buffers still being copied out: slots, order, kernel buffers wait. Holds up.
- Fair policy of job scheduler: marked experimental, switched off by default, its author works on it. Dropped.
- Candidate (kept): shared memory between CPU and GPU refuses memory which program may only READ, even if GPU only reads it (constants, files mapped read-only). Job dies. AMD and nouveau handle it. Nobody spoke about it on list in 2025-2026. It is more a hole in design than a slip. Keep for later.
- Next: new two-pass locking before each job (all desktop programs use it).

## 22:10 UTC
- New two-pass locking before each job: read whole design, each case holds up. Dropped.
- New "sticky" placement (one week old): order of flags holds up. Dropped.
- Looked through 420 changes since September. Intel fixes many "private buffer / shared buffer" mix-ups at the moment.
- Checked: Intel's shared memory refuses read-only program memory, AMD and nouveau accept it. Not reported anywhere I could find. Stays candidate.
- Next: memory of several cards (drm_pagemap) and who counts as "own" memory.

## 22:11 UTC
- Memory of several cards (drm_pagemap): read migration path, nothing wrong in its logic so far, and it cannot run in my test kernel. Parked.
- Change of plan: kernel side of xe is being combed by Intel's own people every day. New target: Intel's shader compiler in Mesa ("brw"). Every game and every desktop on Intel GPUs runs its output. Plan: a small simulator of Intel's GPU cores in software, random programs, run each before and after each optimisation. If result differs, compiler broke program. No GPU needed.
- Same trick for "software scoreboard" (compiler must tell GPU which instruction waits for which): an independent checker.

## 22:19 UTC
- Intel has a NEW shader compiler in Mesa, called Jay. Since this year it is default on Lunar Lake, Battlemage, Panther Lake. Its own notes say: "Sometimes, a game will work on our old compiler (brw) but not Jay."
- It builds here and compiles shaders for Battlemage and Panther Lake without any GPU. First small shader compiled and printed.
- Now writing: model of GPU cores (executes final machine code), random shader generator, reference results, and a checker for missing waits between instructions.

## 22:29 UTC  *** FIRST REAL BUG IN INTEL'S NEW SHADER COMPILER (Jay) ***
- Test bench works: random shader -> Jay -> machine code -> my model of GPU cores -> compare with reference. On most programs both agree, so model is good.
- Seed 519 and others: a multiplication of two 32-bit numbers whose UPPER half is wanted, inside an "if". Machine code computes LOWER half instead. Program gets a wrong number. No warning, no crash.
- Looking for reason in source right now. Reducer (shrinks a failing program to a few lines) works too.

## 22:31 UTC  *** SECOND REAL BUG IN JAY ***
- Reason of first bug found: when an instruction gets a condition (predicate), compiler builds a NEW copy of it and throws old one away. Code then marks "I want upper half" on OLD copy, which nobody uses any more. File jay_simd_width.c. One line fix, tested: failing programs pass.
- Second bug: 64-bit constant whose value needs bit 31 (0x80000000 to 0xffffffff) is folded into a signed 64-bit operation. Hardware sign-extends it, so x + 0x80000000 becomes x - 0x80000000. Seed 4771. File jay_opt_propagate.c.
- State: 10000 random programs with if/else and loops: 9754 agree, 1 wrong, 24 make compiler give up (looking at those next), rest not comparable.

## 22:36 UTC  *** THIRD REAL BUG IN JAY (reason found) ***
- "ballot": a program asks which lanes of its group are active and have a condition true. If that condition is same for all lanes (uniform), compiler writes condition into ALL lanes, sleeping ones included, and believes sleeping ones were cleared. So answer says "everybody is here". File jay_from_nir.c, function optimize_ballot, together with jay_lower_flags.c.
- Release build of compiler (no internal checks) checked too: wrong results and crashes happen there as well.
- Counts so far: 2 wrong-number bugs fixed locally, 1 wrong-ballot bug understood, several programs which make compiler stop with an internal error.
- Next: make test bench stricter (size of group equals number of active lanes), sort rest, then checker for missing waits between instructions.

## 22:40 UTC  *** MORE BUGS IN JAY, ALL ALSO IN RELEASE BUILDS ***
- Bug 4 (nice one): ballot inside an "if" or loop. Compiler merges a comparison into an earlier AND which sits BEFORE the "if", where more lanes are awake. But ballot still trusts "sleeping lanes were cleared at comparison". So lanes which are not inside "if" are counted. Seeds 4130, 4554. File jay_opt_propagate.c, function propagate_cmod. An engineer had restricted two similar merges to one block in April, this one was missed.
- Bug 5: program makes compiler itself crash (segfault, so game would die): upper half of "condition ? constant : constant". Seeds 1053, 4100.
- Bug 6: ballot result used as shift count or cut to 16 bits: machine code reads register r0 (thread header) instead of flag. Seeds 1126, 3586.
- Bug 7: NOT of a zero constant is lost (64-bit NOT of a bool). Seed 2625.
- Suspect 8: "x == x" for infinity becomes "x - x == 0", which is false. In common Mesa code, maybe accepted on purpose. To check.
- Mesa rules read (docs/submittingpatches.rst): AI help must be disclosed (Assisted-by: LLM or Generated-by: LLM), commit messages and comments must be written by human in own words, no autonomous tool may open issues or merge requests. So user must send and write text themselves.

## 22:48 UTC  *** HARDWARE RACE FOUND IN JAY'S WAITING LOGIC (needs best care) ***
- Background: loads and stores on Intel GPUs finish at unknown time. Compiler marks them with a token. Later code must wait for that token.
- Jay reuses a token for a new store and says: "reusing a token waits for its old owner, so no extra wait needed".
- But a store under a condition can be SKIPPED by hardware when no lane wants it ("shot down"). Then nobody waits. Later code, which also needs old data, has no wait of its own, because Jay believes it was done.
- Shown with a tiny program: x = load; old = load; if (c < old) store(x); out = x + old. Machine code: "add r12 r10 r11" without any wait for r10. (fuzz/t0.cpp)
- Evidence for hardware rule: Intel's own production tool (IGA, file SWSBSetter.cpp, public) adds an extra wait and says: "In case of shooting down of this instruction, we need to add sync to preserve the swsb id sync, so that it's safe to clear the dep". Engineer of Jay quoted exactly this text in April (commit e84cba531), fixed it for arithmetic, not for loads and stores.
- Not provable without a card. Says so in every document.
- Also fixed locally tonight: bugs 5, 6, 7 and two small ones (flag as input of three-input instructions is illegal; copy of a small value may overwrite its neighbour).
- Two test campaigns run in background with new seeds. Next: checker for all waits.

## 22:51 UTC  *** SECOND RACE IN JAY: value read before it is written, right after a loop or after "if" ***
- My checker watches each register access in executed machine code. On 2000 random programs it agrees with compiler except 18. Looked at them: real.
- Rule in compiler: calculations finish later; reader must wait. Exception, found by its engineer in May by experiments: "branches stall the pipelines so we don't need to do any dataflow analysis, but we do need to fall through for correctness" (commit a7b8395c1). So notes about unfinished calculations are thrown away wherever code is only reached by a jump.
- But a cleanup step before (jay_opt_predicate) deletes "else" and "break" instructions when they look useless. Then program walks straight on, no jump happens, pipelines are NOT empty, and notes are thrown away anyway.
- Result: value calculated at end of a loop (or in a uniform "if") and used right after it has no wait. On a card this gives stale values sometimes, depending on timing.
- Same kind of hole was fixed for another case in August (commit dcf70a0a2, "The hardware is not guaranteed to physically take a jump in this case").
- Next: fix, run checker again, check first race (skipped stores) with it too, then real shaders.

## 22:57 UTC
- List of all finds so far: S/mesa/BUGS.md (11 entries, two of them races).
- 300000 random programs done in background: 56 wrong results, 233 compiler crashes in internal checks. Sorted: more new kinds. Newest: a value sits in a fast temporary register, its upper half is wanted, compiler reads lower half. Came in with a change of 7 December.
- Real Vulkan driver of Intel is next to be built here, so that real shader source goes through whole path.

## 23:09 UTC
- Built Intel's real Vulkan driver from untouched Mesa, with a fake GPU under it. Fed plain GLSL shaders (S/mesa/sh/*.comp).
- Confirmed in machine code of real driver (Battlemage), no change of Mesa needed:
  1. div5.comp: "if (c) out = x / 10u;" -> garbage (machine code takes lower half of product where upper half is needed).
  2. ballot2.comp: ballot inside an if counts lanes which never went into it.
  3. loop3.comp: do-while loop, value is read right after loop without waiting; old compiler emits a wait there (F@1), new one none.
  4. fill.comp: "if (slot empty) store x; use x": if nobody stores, x is read before memory has answered; old compiler waits ($0.dst).
- Reference runs: old compiler on my GPU model and a CPU Vulkan driver (lavapipe) agree with each other.
- RULE FOUND in Mesa (AGENTS.md): AI agents must not change src/intel/compiler/jay, and must not open issues or merge requests. So: no fix patches from me for this folder; my earlier local trial fixes only served to prove causes and will not be delivered as patches. User reports bugs in own words. My test tool moved out of Mesa tree: S/mesa/jaytest.

## 23:23 UTC
- Released Mesa 26.3.3 (built the way distributions ship it) has all of these faults too.
- New tool S/mesa/jaytest/walk.cpp: reads machine code printed by real driver, walks through on random paths, reports reads and writes without a wait. Rules taken from old compiler and Intel's IGC.
- Public shaders of real programs (Mesa's own shader-db fossils): 623 compute shaders which come out as machine code.
  Old compiler: 3 reports (all three: old compiler counts 10 back for divide/log unit, IGC counts 18; not our topic).
  New compiler: 251 shaders with at least one missing wait:
     parallel-RDP (Nintendo 64 emulator) 129 of 279 and 95 of 197 (two subgroup settings), its big shaders 7 of 13 and 6 of 8,
     Quake II RTX 11 of 35, Google Meet relight 2 of 81, Vulkan example "computeheadless" (Fibonacci) 1 of 1.
- Nearly all have one cause: a value is computed at end of an if-body, read right after endif, and nobody waits. Reason in source: pass jay_opt_predicate removes ELSE and folds break+while, flow graph keeps old edges on purpose; scoreboard pass later trusts that graph ("taking a branch stalls all ALU pipelines", so it forgets everything when it believes a jump must have happened). There is no jump any more.
- Nobody fixes any of our finds: checked newest main and 1424 open merge requests by git.

## 23:39 UTC  *** OLD COMPILER TOO ***
- Taught my GPU model a few things (extra bits of accumulator, lane registers), now random tests also run with OLD compiler (brw), which serves every Intel GPU since Skylake (2015).
- FOUND: brw_lower_sub_sat() (src/intel/compiler/brw/brw_lower.cpp). "a >= b ? a - b : 0" becomes one instruction (usub_sat). Very late that instruction is replaced by compare + subtract + select, and compare writes flag f0.0. Nobody declared that; earlier passes already decided that f0.0 still holds another condition and removed its second calculation. So a later "cond ? .. : .." picks by wrong question.
  Shader: S/mesa/sh/subsat4.comp. Wrong with real driver of released Mesa 26.3.3 on SKL, ICL, TGL, ADL, RPL, DG2, MTL, ARL (and BMG with old compiler): machine code read, one by one. CPU driver (lavapipe) and new compiler both give right result.
- Engineers knew this kind of trap: brw_flags_written() lists BALLOT and VOTE_* as secret flag writers. USUB_SAT is missing in list; CSEL fallback (brw_lower_csel) and 64-bit min/max scans use same trick, to be checked.
- brw folder is NOT among folders where Mesa forbids AI changes; label "Assisted-by: LLM"/"Generated-by: LLM" needed, text by user.
- Open merge requests: none about it.

## 23:43 UTC
- Old compiler, more certain finds, all shown with plain shader source and machine code of released driver:
  * inot2.comp: "m = k ^ v; if (c) v = 24; ... ~m": brw_from_nir.cpp, case nir_op_inot, looks through to sources of the xor/and/or and reads them again at a later place; if a source is a variable which changed meanwhile (NIR register), result is wrong. SKL, TGL, DG2, ... all.
  * shuf2.comp: "if (x) v = subgroupShuffle(v, i)": register coalescing puts result on top of source, shuffle is emitted in halves, second half reads overwritten data. Register allocator has a list of such instructions, coalescing does not look at it.
  * 64-bit min/max scan steals flag f0.0 same way as usub_sat (redb/-a-g-f-52.txt): a store runs although condition is false.
  * usub_sat (first find) also sends "if (cond)" wrong, not only select: redb/-1165.txt stores where it must not.

## 23:55 UTC
- Old compiler, more finds (all shown with plain shader source, checked in machine code of released Mesa on many chips):
  * bcb0.comp: "bool his = subgroupBroadcast(mine, 0u); if (his)": cmod propagation drops the "take lane 0" step, every lane follows its own answer. brw_opt_cmod_propagation.cpp.
  * "if (!x)", "discard if x", "a & ~b", "~(a ^ b)", float-of-byte: all re-read sources of an earlier instruction at a later place (brw_from_nir.cpp); loops with break / continue go wrong by that.
  * float value parked in accumulator is destroyed by saturated subtraction in SIMD32 (brw_opt_mac.cpp).
- Private copy with fixes: S/mesa/src-brw (all.diff in S/mesa/brw-fixes-all.diff). 41 failing programs known; with fixes 37 pass, remaining 4: three are infinity/NaN corner (x - x), one is a wrong region for 16-bit constant.
- Long run of UNFIXED old compiler: ok 29452, wrong 33 (saturated subtraction and shuffle excluded).

## 04:02 UTC  (container slept from about 23:55 to 03:46)
- Package ready: shader-compiler (excluded from git, nothing pushed).
- gpu-check.html: shows faults A and B in any browser. Verified that Chrome + Mesa on fake Tiger Lake and Skylake makes wrong machine code for both; software graphics is all green.
- Ubuntu 24.04 driver package has A and B as well.
- Final random run with private fixes: ok 14775, wrong 1 (float last digit), 2 stops that unfixed compiler has too.
- Games, Battlemage: new compiler 681 of 9930 listings with missing waits, old 8 of 10354.
- Old compiler faults A-E: no hit in public shaders (Tiger Lake, 623 + 7236 listings).
