# Hunt log: "partial unmap forgets that what stays mapped had been erased"

- 2026-12-23 ~13:00 UTC: PROVEN with driver's own code (User Mode Linux, fake Nova Lake P, real ioctls
  VM_BIND + MADVISE, real page fault queue and worker). Test: linux-prl branch xe-remap-test,
  drivers/gpu/drm/xe/tests/xe_remap_kunit.c (uncommitted), run with rm-run.sh, output rm-runs/third.txt
  - controls pass: nothing before cut; hint + GPU read + cut
  - fail: atomic hint / PAT hint / memory pressure (evict), then aligned cut (unmap or map over),
    2M pages and 64K pages. "driver says present=1 invalidated=0, page tables have 0 of 1536 pages",
    driver answers every fault with success, nothing appears.
- PREFERRED_LOC hint does NOT zap BO mappings (skip_invalidation = true) -> not a trigger.
- 2026-12-23 12:55 UTC: two MORE proven with driver's own code (same UML harness, now with a model of
  GPU's TLB: translations are remembered until driver asks for a flush covering them). Test file
  linux-prl drivers/gpu/drm/xe/tests/xe_hint_kunit.c (uncommitted), output rm-runs/hint1.txt
  - "hint on a part of a buffer": atomic / PAT hint on 64K of a 256K buffer: whole mapping is erased,
    only hinted part is flushed; afterwards memory pressure pushes buffer out with 0 flushes, GPU still
    reaches 48 of 64 old pages (8M buffer: 2032 of 2048; 32M buffer, 2M hint: 4608 of 8192).
    Controls pass: no hint; hint on whole buffer.
  - "hint in a VM which can't take page faults": atomic / PAT hint erases entries, next job's preparation
    does not put them back: 64 of 64 pages missing. Controls pass: no hint, preferred location, purgeable.
  - UML can now build userptr (Kconfig: DRM_GPUSVM without !UML).
- OPEN: hint on a part of ordinary memory (userptr): ioctl returned an error in the test, looking.
- 2026-12-23 13:15 UTC: whole story of "hint on a part of a buffer" runs end to end with the REAL shrinker
  function (xe_bo_shrink) in between; output rm-runs/hint2.txt:
  256K buffer, hint on 64K: GPU damaged 48 pages which already belonged to somebody else, 48 of 64 writes
  never reached the buffer. 8M: 1734 pages damaged, 2032 of 2048 writes lost. Kernel's own memory checker
  (KASAN) also reports use-after-free. Controls (no hint / hint on all): 0 damaged, 0 lost.
- CORRECTION: hint on a part of userptr always fails with "bad address" (split asks for address 0), so
  no corruption there. SVM ranges: split removes ranges which stick out, so not affected (by reading).
- Plan: 3 small patches: flush what was zapped / leftovers inherit the mark / rebind in VMs without faults.
- 2026-12-23 about 12:55 UTC: three fixes written (branch xe-pte-zapped in linux-zap, still "wip" commits) and
  tested with the same harness, before / after:
  1. flush what madvise has zapped: "hint on a part" 8 failing cases -> all pass (0 damaged, 0 lost)
  2. leftovers inherit the "erased" mark: 9 failing cases of partial unmap -> all 19 pass
  3. rebind after hint in VMs without page faults: 2 failing cases -> all 5 pass
  Older cache tests (xe_prl) still pass: 18 of 18.
- Old change which copied half of the state: 81d11b9d6625 ("drm/xe: Adjust tile_present mask when
  skipping rebinds"), says "to properly reflect the state of the vma" but forgets tile_invalidated.
- Next: random life of a VM (map / unmap / hint / memory pressure / GPU use), compared with a simple
  shadow map, to look for more.
- 2026-12-23 13:04 UTC: random life of a VM (map, unmap, arrays, prefetch, hints, memory pressure, GPU reads)
  runs on real driver code; with fixes 1-3 it still found two more causes:
  F. hint which covers a PART OF A SPARSE MAPPING splits this mapping; new pieces do not know that entries were
     written. After unmap the entries stay for ever. Buffer mapped there later is never seen by GPU: reads give
     zero, writes vanish, no fault, no error.
  C. (was only suspected) map + cut in same call: what stays mapped never gets entries, GPU job finds nothing.
     Only at very coarse cut addresses, so minor.
  With both patched: 8 seeds x 14 kinds of VM x 300 steps all pass.
- Next: shared program memory (SVM) in same kind of test.
- 2026-12-23 about 13:09 UTC: SVM code (shared program memory) now builds in my test kernel. By reading: "fine grained page
  fault locking" lets several fault workers run under a shared lock while cleaner (garbage collector) splits, merges
  and frees VMAs under the same shared lock. REAL, but already reported and patched by Intel (Arvind Yadav, Oct 26,
  2026, "Fixes: 941bcc1a4bbf"), so NOT new, dropped.
- 2026-12-23 13:13 UTC: random life of SHARED MEMORY (SVM) runs on real driver code in my test kernel:
  - it reproduces the known lifetime bug (Intel fix pending) within seconds;
  - NEW, G: VM with scratch pages + CPU address mirror (allowed on Lunar Lake, Battlemage, Panther Lake): bind of the
    mirror leaves filler entries in place, so GPU never faults, reads zeros, loses writes. No error anywhere.
    uAPI text says "A vm_bind would overwrite the scratch page mapping". Nobody mentions it in 2026 archives.
- 2026-12-23 13:17 UTC: G proven with driver's own code: GPU raised 0 faults, read zeros from 16 of 16 pages, 16 of 16
  writes lost. With prefetch it works, until program frees its memory and maps other memory there: again 16 of 16 lost.
  Original commit 5b658b7e89c3 ("Clear scratch page on vm_bind") counts a page table update for the mirror, but never
  does it. Intel compute runtime switches scratch pages off on Xe2 and later, so only direct users of driver meet it.
- Random tests now also have a "GPU which never stops" (fills its TLB again right after each flush): 8 seeds x 20
  kinds x 300 steps, all pass with fixes.
- Next: final patches, model, documents.
- 2026-12-23 13:33 UTC: final patches written (branch xe-pte-notes): flush everything erased / keep "erased" mark /
  rebind after hint / no cutting of sparse mappings / no mirror with filler pages / never-written leftovers.
  Full driver builds with W=1 and no warnings. Model PteNotes.tla: with all fixes nothing breaks; each fix taken
  away alone breaks its own promise. Testing each patch alone right now.
  What engineers wrote themselves: "use the maximum page size which will ensure ... not incorrectly skipped" (it only
  makes it rare); drafts said "non-GEM object VMA", merged text says "sparse VMA's"; "scratch page can mute
  recoverable page fault" (cleared for every map except shared program memory).
- 2026-12-23 13:43 UTC: each patch tested alone: repairs exactly its own group, nothing else. All together: every
  group passes except hints on a part of plain program memory (userptr), which return an error to the program;
  known, not part of series. Every commit builds alone with W=1, no warnings. Random life of an address space:
  8 new seeds x 300 steps x 20 setups clean. Shared memory in the mode Intel's compute runtime uses (forget hints on
  unmap), with Intel's own pending fix underneath: 4 seeds clean.
  Found and DROPPED: a failed hardware prefetch makes real accesses behind it fail too. True, but Matthew Auld (Intel)
  sent a fix for exactly this on Dec 21 ("invalidate local cache on failed prefetch faults").
  Who can hit my series today: Intel's compute runtime has an empty function where a buffer hint would be and uses no
  filler pages on these chips; Mesa gives only purgeable hints. So: programs which talk to driver directly.
- 2026-12-23 16:00 UTC: container was restarted between 13:43 and 15:14, nothing lost. Since then: looked into Intel's own
  test suite. Its test "single-op-map-mirror-over-bound" creates exactly the combination which my fifth patch refuses
  (shared memory + filler entries), but GPU never touches memory there. It will be skipped, not fail; patch text says so.
  Patches exported with a placeholder author, no sign-off (only a human may add it). Order: flush / rebind / keep mark /
  no cutting of sparse mappings / no mirror with filler / never-written leftovers.
  Mailing list checked 15:15 UTC: nobody else sent any of this. Now writing documents and instructions for laptop agent.
- 2026-12-23 16:14 UTC: read all mails of 2025 about hints ("madvise") to learn how each bug was born, in words of
  engineers themselves:
  * First version of hint code (March 2025) was written for shared memory, and only for address spaces with page faults.
  * Mark "erased" for buffers was missing; a reviewer asked for it (May 30, 2025) so that page faults work. Nobody noticed
    that eviction reads this mark as "GPU has already been told to forget". That is birth of patch 1.
  * Reviewer asked to allow address spaces without page faults too (May 14, 2025); nobody asked who writes entries again
    there. Birth of patch 2.
  * "you can call madvise on NULL mappings but it doesn't actually do anything" (July 29, 2025). It cuts them. Patch 4.
  Nobody on list ever spoke about flushed part versus erased part, or about who rewrites entries without page faults.
  Corrected a wrong sentence of mine in patch 2 (I had credited a commit with something it never did). Code is unchanged.
  Checked each of my line references by machine: all right. Model: 11 of 11 setups as expected.
  Intel's branch has not moved (98209c0af1b6), nobody else sent any of this until 16:12 UTC.
  Instructions for laptop agent written; rehearsal with a fake name running.
- 2026-12-23 16:30 UTC: six fixes are packed and delivered (chat: file cards). Rehearsed whole instruction file with a fake
  name on a fresh copy of Intel's code: unpack, apply, build with warnings as errors, private test (without fixes all
  groups fail; with fixes all pass except known userptr one), random sequences 20 of 20, style check, sign, mail as dry run
  (7 mails, right people). Nothing was sent. Found on the way: fetching old commits with depth 1 makes recipient lookup
  take minutes; changed to depth 2.
  Looked at buffers which Mesa marks "may be thrown away" (used by real desktop programs): is a running job hurt when such
  a buffer is thrown away? No: rebind waits for all running jobs (xe_vm_rebind(), WAIT_VM_BOOKKEEP). Dropped.
  Next: places which real programs use, where two parts of driver believe different things.

## 16:38 UTC (new hunt: who loses video memory first)
- Where: rules which protect video memory of important programs (cgroup files dmem.min / dmem.low) + TTM eviction. Released in 7.3 and 7.4; same code in every newest tree from today (Linus, drm-tip, drm-misc-next, drm-misc-fixes, cgroup for-next).
- Flaw A (read in code, proof run comes next): when asker and victim have no common group below root, protection is skipped completely. Reason: caller passes "nearest common ancestor", callee has an old shortcut which reads "root" as "nothing to protect".
- Flaw B (read in code, proof run comes next): "is asker protected?" is judged from root, "is victim protected?" is judged from nearest common ancestor. Unprotected programs inside a protected parent count as protected, so they push each other out in turns.
- Who uses it: dmemcg-booster (Valve engineer, CachyOS), gamescope, KDE foreground booster. Drivers: xe, amdgpu, nouveau.
- Nobody mentioned Flaw A in mails read so far (v1-v8 of series, December thread of Brian Witte). Still to read: all mails about patch 5.

## 16:46 UTC (both flaws proven with real kernel code)
- How: real TTM + real dmem cgroup code in a test kernel, only the card is pretend (64 MiB). Files: S/dmem-run/, S/linux-dmem/drivers/gpu/drm/ttm/ttm_play.c (private).
- Flaw A: group with dmem.min = 48M, directly below root, loses 32M of 48M to a greedy neighbour. Same groups below a shared parent: loses nothing. A kernel worker as asker: loses 32M too.
- Flaw A in real life settings (dmemcg-booster + KDE foreground booster): system service asks for 40M, game in front drops from 48M to 8M. Without helper settings: game keeps 48M.
- Flaw B in same settings: browser and chat (both in background) throw each other out: 10 rounds of ordinary drawing = 400 buffers thrown out, 400 brought back. Without helper settings: 0. Same for xe-like and amdgpu-like placement lists.
- My earlier try without driver memory showed no fight: card must hold some pinned driver memory (every real card does).
- Next: fix for both, run again, then patches.

## 16:56 UTC (both fixes proven; two clean patches; formal model)
- Fix for flaw A (cgroup/dmem): take old shortcut out. Fix for flaw B (drm/ttm): judge asker and victim from same place, their nearest common group.
- 30 runs (unfixed / only fix A / both fixes, 10 setups each): both flaws gone with both fixes, intended function (child without own setting inherits from protected parent) still works.
- Where were they born? I took back only commit 3d33e9c726d6 (exact inverse, checked by machine): all flaws vanish. So that commit starts both. (My first try of this check was worthless: revert did not compile and script reused an old binary. Deleted and redone.)
- Extra: game with helper settings and a system service fight each other too (flaw A): 200 + 200 buffers thrown out in 10 rounds, 0 without helper settings, 0 with fixes.
- Extra: a hard protected group throws out its OWN buffers although an unprotected neighbour has plenty; gone with fix B. (Known on list since August, not claimed as mine.)
- TTM's own test suite: 116 of 116 ok on fixed kernel, also with cgroup support switched off. No new compiler warnings with W=1.
- Formal model Judges.tla (all trees with up to two inner groups, three programs): today's rule has an endless fight and breaks hard protection; with fixes neither exists. Each fix alone is not enough. Wider settings are running.
- Patches apply on newest drm-misc-next, drm-misc-fixes, drm-tip, Linus.
- Next: does parallel asking break a verdict (verdict is stored in a shared place)? Then documents.

## 17:08 UTC (third flaw proven: verdicts overwrite each other)
- Suspicion: verdict "how much of this group is protected" is stored inside group itself. Since flaw commit, each pair asker/victim is judged from a different place, so two programs which ask at same moment overwrite each other's verdict.
- Proof: test kernel with several processors. Group P has a hard promise (dmem.min) for ALL of video memory, so nobody outside may ever take anything from it. Its two programs take buffers from each other (allowed), a stranger asks too. With fixes A and B: stranger throws out 565 buffers of P in 3000 rounds. Alone, or with a single processor: 0.
- Fix C: calculate verdict on way from top to group, keep it private, store nothing. Same test: 0.
- Side effect: old code walked through ALL groups of system for each buffer it looked at; new code only looks at parents.
- My first two versions of this test showed nothing or too much: first, my own locks kept programs apart; second, promise was not big enough, so some of it was allowed. Both corrected.
- memcg people know that this shared store is imprecise (commit 51542d55bcd5, October 2026: "Readers already accept stale values"). For RAM it only shifts pressure, for video memory it is a yes/no verdict.
- Next: same kernel without lock debugging, kernel before flaw commit, cost with many groups.

## 17:19 UTC (third flaw: cause confirmed, fix corrected)
- Same parallel test without any lock debugging (fast kernel, 20000 rounds): without fix C hard protected group loses 10 to 39 buffers per run; kernel before flaw commit: 0 in 3 runs; with fix C: 0 in 6 runs.
- My first version of fix C still lost 1 buffer in 60000 rounds. Cause: usage was read again after calculation, a new buffer may have been charged in between. Corrected: each usage is read once, and handed out together with result.
- Cost, measured (60 buffers looked at per ask): old code 26 us, with 200 other groups in system 168 us. New code 30 us and 24 us. So it no longer depends on number of groups.
- Small model for this flaw: tla/Verdicts.tla (shared note breaks hard protection, private note holds).
- Series order now: (1) root special case, (2) private verdict, (3) judge asker and victim from same place.
- Next: whole test set with final series, documents.

## 17:22 UTC (final series of three patches is ready and tested)
- 14 runs with final series: no fights, no broken promises, intended function intact. No warnings with lock checking on.
- TTM's own tests: 116 of 116. Old and new way to calculate protection compared on 4 million random trees (57 million comparisons): 0 differences, as long as nobody interferes.
- Style check clean apart from missing sign-off (only a human may add it). Applies on v7.3, Linus, drm-tip, drm-misc-next, drm-misc-fixes.
- Running: x86 build with warnings as errors. Then documents and instructions for laptop agent.

## 17:31 UTC (test package is clean, unfixed kernel shows every flaw)
- Pretend card and all scenarios are packed as one private patch (14 setups + parallel runs). On unfixed kernel: 9 setups broken, 3 parallel runs broken, all 5 controls ok.
- Formal models: 13 of 13 setups give expected answer (48 seconds). Added soft promise: today broken, with fixes it holds.
- Explanation (1-BUG-AND-FIX.md) is written, in dmem-protection/ (not on GitHub).
- Next: same package on fixed kernel, fact check, nitpickers, instructions for laptop agent, rehearsal.

## 17:37 UTC (test package on every step of series)
- All three patches: 14 of 14 setups ok, 3 parallel runs ok (lock checking on, several processors, 60000 requests per run).
- Fact check and objections with answers are written (dmem-protection folder).
- Checked in amdgpu: its budget for moving buffers does not stop endless fight, because both of its lists start with video memory.
- Checked in xe: new "sticky" flags are only for prefetch and shared buffers, they do not stop it.
- Next: numbers of single steps, message of patch 2, instructions for laptop agent, rehearsal.

## 17:46 UTC (instructions for laptop agent are rehearsed with fake identity)
- Steps 1 to 5, signing, style check, mail tool as dry run: all as written ("Would have sent 4 messages", 3 of 3 checks good). Nothing was sent.
- Same tests on kernel without that change of August: all 17 good. So all three flaws were born with it.
- After fix 1 alone: 4 setups + 3 parallel runs still broken (56, 50, 14 buffers lost). After fixes 1 and 2: 4 setups still broken. After all three: none.
- Speed, 60 protected buffers to look at, 200 other groups around: before 310 us, with fixes 84 us. Without other groups: 88 and 86.
- Mailing lists at 17:43 UTC: nobody else sent any of this.
- Running: same package once more with pretend card made closer to xe (asks only for buffers which were thrown out).

## 17:54 UTC (last test round nearly done)
- Pretend card is now closer to xe: it asks only for buffers which were thrown out. Results stay same (endless fight as is, none with fixes).
- All three patches: 17 of 17 good. After fixes 1 and 2: parallel runs good, 4 setups for flaw 3 still broken. After fix 1 alone: parallel runs lose buffers too.
- Left: last two kernels (as is, and without change of August), final documents, delivery.

## 18:02 UTC (package is complete, last rehearsal step is running)
- Folder dmem-protection/ has: three patches, cover letter, explanation, fact check, 32 objections with answers, models (13 of 13 as expected), instructions for laptop agent, private test patch. Not on GitHub.
- Table with all results is complete: as is / after each patch / before that change of August.
- Laptop instructions rehearsed twice from start with fake identity. Mail tool only as dry run.

## 18:05 UTC (Intel tested your page fault patch on real cards)
- Short run: passed on all 15 machines (mail 156665). Long run: one failing test (mail 156676).
- Same test also failed on same kernel, same day, for a patch about something else (mail 156605), and on 20 December (mail 156112). So most likely noise. Intel's log pages block programs, so reason of failure is not read.
- Reply is prepared: S/notes-out/REPLY-TO-CI-PAGEFAULT.txt
- New find is delivered as files. Not on GitHub.
