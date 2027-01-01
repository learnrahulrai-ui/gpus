# Hunt log

Target: multi-queue groups in xe, normal running only.
Tree: drm-xe-next 98209c0af1b6 (fetched 2026-12-23 07:31 UTC).

Banned, so skipped on sight: offsets, lengths, off-by-one, return checks,
error checks, code at end of a function, stack pointer, calling convention,
security angle, backports, who-introduced-what, reset, kill, suspend, resume,
teardown, timeout recovery.

Bar: engineer's written belief against what code does while everything runs.
No find is better than a weak find.

## 07:31 UTC start
- Source fetched. intel-xe mailing-list archive on lists.freedesktop.org is readable from here (lore is not).

## 07:41 UTC, entry A
Read so far, normal running only:
- Multi-queue groups: group page sync, member priority, submission through leader. Beliefs hold in what I read.
- Multi-queue plus per-context address-translation flush: flush loop names member queues that firmware never registered.
  Dormant: no platform in tree turns per-context flush on. Parked, not my pick.
- Migration engine that stays parked and is handed its next job by a semaphore. Protocol documented well. No hole found.
- Page-fault handler, shared queue plus several workers. **Hit.**

Hit, in plain words:
- Written belief (design note for shared queue): "Multiple workers can pull page faults from a single queue, eliminating any head-of-queue blocking."
- Code: each new fault pokes a worker picked by turn, not a worker that is asleep.
- A busy worker cannot be poked awake. Its poke waits until its current fault is done.
- So a fault can sit in queue, behind an unrelated slow fault, while another worker sleeps.
- Default setup has a pair of workers, so every other poke lands on whichever is busy.

Next: model it, run driver's own file against real kernel workqueues, search lists for prior reports.

## 07:46 UTC, entry B
- Model written: `FaultWake.tla`. Model checker breaks driver's written belief, and shows an unrelated fault left waiting for as long as slow fault lasts.
  With my fix in model: belief holds, every quick fault is answered, for a pair, three and more workers. No fault lost or answered again in any variant.
- Lists read, not just searched (intel-xe archive, threads opened):
  - Matthew Auld posted fixes to this same file on Monday. They cover smaller issues I had also seen. I dropped those, they are taken.
  - That patch even edits exact line that picks which worker to poke. Matthew Brost reviewed it. Nobody mentions busy worker.
  - They also discuss that a single page-fault job may retry for as long as thirty seconds. That is how long an unrelated fault can be left waiting.
- Building a real Linux kernel (no GPU needed) that runs driver's own unmodified file on real workqueues.

## 07:53 UTC, entry C
Real Linux kernel, no GPU, driver's own page-fault file byte for byte (checksum equal to tree). Only "fetch memory" and "answer firmware" are stand-ins.

| test | driver as is | with fix |
|---|---|---|
| quick unrelated fault while slow one runs, default pair of workers | waits 380 ms, other worker asleep | 0.48 ms |
| slow fault held for 3 s | quick fault never answered, other worker asleep in 300 of 300 looks | answered at once |
| a GPU thread raising faults in turn for 400 ms, 2 / 4 / 8 workers | 1 / 3 / 7 answered, then stuck | 543 / 541 / 549 answered |
| 16 faults spread over one block, 2 / 4 / 8 workers | 323 / 323 / 323 ms, never more than a single worker busy | 184 / 101 / 61 ms |
| storm, 8 setups of 4096 faults | none lost, none answered again | none lost, none answered again |

Adding workers does not cure it. That is trick in this bug.
Patch written, builds for x86 without warnings, kernel style checker clean apart from your missing signature.
Now drawing, then fact check and answers to nitpickers.

## 08:03 UTC, entry D
- Whole test rebuilt from a clean tree by a script (`test/run.sh`), start to end about two minutes. Same outcome. Log: `test/run-from-clean-tree.txt`.
- Model now also holds tempting fix: "skip a worker that looks busy". Model checker breaks it.
  Reason: a worker that found queue empty but has not returned yet still looks busy, so nobody gets poked. My patch uses a flag under queue lock and survives.
- Checked by reading: nothing in driver cancels these workers, and a worker that used up its time slice queues itself again while still flagged awake. So flag cannot go stale.
- Ten photos drawn and looked at. Fact check of each photo against code and logs comes next.
- A readable, searchable mirror of intel-xe list found. Full review threads of this patch downloaded (versions 4, 5, 6, 8, 9). Reading them now.

## 08:11 UTC, entry E
- **Driver's own debug file confirms it.** While quick fault is stuck, `pagefault_info` prints: one fault queued, one worker serving, one worker with nothing. So Intel can see this on real hardware with no patch. I wrote a small read-only script for that: `test/watch_pagefault_info.py`.
- Driver's own counter for parallel serving stays at 0, even with 8 workers. With fix: 14.
- **Hot topic right now.** On 21 and 22 December Brost, Auld and Hellstrom were discussing a page-fault worker stuck for 30 s. Nobody noticed that a poke still goes to that stuck worker while others sleep.
- Closest earlier mention: an AI review bot wrote on 21 December that others starve when ALL workers are stuck. Here ONE is enough. Different bug.
- Searched: 43,497 mail subjects from February to today, 119 mails of this patch's own review threads, 13 web searches. No report found.
- "Poke everybody" added to model: also correct, only heavier. Said so openly in nitpicker file.
- Written: `1-BUG-AND-FIX.md`, `2-FACT-CHECK.md`, `3-NITPICKERS.md`. All 10 photos checked, 6 had wrong or hidden content and were corrected.
- 4 full test runs now, 2 from a clean tree. Same outcome each time.
- An old git-history search for a dropped idea ran into its time limit and was stopped. Not needed.

Next: put Matthew Auld's pending patches on top and see whether bug and fix survive.

## 08:18 UTC, entry F
- **Hard test passed.** I put Matthew Auld's 6 pending patches on top of today's driver. Bug is still there: C waits 380 ms, never answered while A is held for 3 s. My fix on top of his patches: 0.35 ms, answered. So bug does not go away with what Intel has in its pipeline.
- Rebased patch for that case is ready: `on-top-of-pending-series/`. It builds clean for x86 and passes style check except sign-off, which only you may add.
- 12 more web searches, 25 in total. Still nobody reports this bug.
- New strong argument from them: Brost wrote 24 patches in September to save about 60 to 140 microseconds of waiting per fault. This bug makes a fault wait as long as slow fault lasts. By driver's own retry limit that can be 10 seconds (read from source, not measured on a GPU).
- Checked by script: every line number and every quote in fact check, against source and list pages. All match.
- Driver tree tip has not moved today. 8 new mails on list since my last look, none about page faults.
- Rule of fix reworded in documents. My earlier wording promised slightly more than model proves.
- Added: plain bug or security? I judge plain bug, but kernel rules leave that decision to you. See objection 28.
- Nothing was pushed, nothing was sent.

## 08:19 UTC, final entry
- Both versions of patch apply clean from this folder. All line numbers, quotes, links and photos checked again.
- Start reading here: `1-BUG-AND-FIX.md`. Then `3-NITPICKERS.md`. `2-FACT-CHECK.md` is for looking things up.
- Your steps before sending are at bottom of `3-NITPICKERS.md`.
- Folder committed and pushed to branch `claude/awesome-hawking-mf13cx`, because hook of this environment asks for it. Repo is public.
- Nothing sent to Intel.
