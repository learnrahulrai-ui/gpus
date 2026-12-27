# 08 xe shrinker's purgeable copy reset to "no" on page restore; DONTNEED buffer goes to swap and back

Source: Linux master a79543c10b20 (paths under drivers/gpu/drm/xe/). Model and source only, not run on hardware. Status: KEPT, weak (cost only, no wrong data; false comments are from newest-2-months code a476811deb, 2026-11-02).

## Answer
- Purgeable decision lives twice: `bo->purgeable.state` (madvise) and `xe_tt->purgeable` (shrinker's copy). Copy is written only while pages are present (xe_bo.c:980-981) and forced to false on every page populate (xe_bo.c:686). A BO advised DONTNEED while swapped out, then repopulated by exec, is restored from swap, kept as "not purgeable", and written to swap again by next shrink, round after round, instead of being dropped.
- Proven by source reading plus TLC: `B_Bug_doc` breaks DocDontneedNotBackedUp in 5 states; populate setting copy from state holds.

## What author wanted to guarantee
Terms: populate = give a BO's ttm_tt its system pages (fresh or restored from backup); backup = shrinker copies pages to shmem/swap and frees them; purge = shrinker frees pages, content lost, state becomes PURGED.
- uAPI (include/uapi/drm/xe_drm.h:2338-2358): DONTNEED "Kernel may purge it under memory pressure to reclaim memory"; mmap, VM_BIND, export, CPU fault, GPU fault are blocked "to prevent the BO from being re-mapped after madvise". Exec revalidation is not on that list.
- 536a2ead3a8 (2026-03-26) added helpers "to prevent desynchronization between the TTM tt->purgeable flag and the shrinker's page bucket counters". Helper returns early when tt is not populated (xe_bo.c:980-981).
- Line 686 is older than 2025-05-28 (9d5558649f6). In that code nothing ever set copy to true; "freshly populated = keep" was correct then.
- a476811deb (2026-11-02) age gate, written because a backed-up BO "is faulted straight back in on the next exec"; it rests on "Purgeable BOs and those advised DONTNEED ... are dropped rather than backed up", stated at xe_shrinker.c:291-293 and xe_bo.c:1394-1397, and coded as `priority <= XE_BO_PRIORITY_LOW` => never young (xe_bo.c:1410, 1438-1440).
- Each design correct alone. Together: DONTNEED BOs whose copy was reset are backed up, with age gate disabled for them, which is exact ping-pong a476811deb set out to stop.

## Problem statement
1. Shrinker backup pass (`xe_bo_shrink`, xe_bo.c:1530-1575) on idle WILLNEED BO: copy false -> `ttm_bo_shrink` moves TT -> SYSTEM (`xe_bo_move_notify` puts BO on VM evict list) and backs pages up. tt now unpopulated.
2. `DRM_IOCTL_XE_MADVISE` type `DRM_XE_VMA_ATTR_PURGEABLE_STATE` (2229) value 1: last WILLNEED holder gone -> `xe_bo_set_purgeable_state` (xe_bo.c:1044-1069): priority -> `XE_BO_PRIORITY_LOW` (0), state DONTNEED, `xe_bo_set_purgeable_shrinker` returns (tt not populated). Copy stays false.
3. Any exec on that VM, even one not using this BO: `xe_gpuvm_validate` revalidates every evicted, non-PURGED BO (xe_vm.c:357-383) -> populate: `backed_up && !copy` -> `ttm_tt_restore` (xe_bo.c:677-678); then copy = false (:686); pages counted shrinkable (:461-464).
4. Purge pass: `flags.purge && !xe_tt->purgeable` -> `-EBUSY` (xe_bo.c:1540-1542). Purge count `purgeable_pages` excludes it.
5. Backup pass: walk does not skip LOW band (xe_shrinker.c:140 only for purge); `xe_bo_shrink_too_young` says "not young" (xe_bo.c:1438-1440); copy false -> backup again. Back to step 3.
GPU fault path does skip DONTNEED (xe_pagefault.c:137-141, "repopulating their pages would prevent the shrinker from reclaiming them"); exec path does not. Fast path and slow path disagree.

## Worked example
Setup: integrated xe (Lunar Lake), default dma-fence VM. BO X = 2 MiB = 2097152 bytes = 2097152 / 4096 = 512 pages, bound at 0x1000000. BO Y used by every job. Page counters: `shrinkable_pages`, `purgeable_pages` (xe_shrinker.c:48-49).

| Step | Actor | Action | X state / priority | X pages | copy | shrinkable / purgeable for X |
|---|---|---|---|---|---|---|
| 1 | app | exec job 41 uses X | WILLNEED / 1 | 512 present | false | 512 / 0 |
| 2 | backup shrinker | X idle; back up | WILLNEED / 1 | 0 present, 512 in backup | false | 512 - 512 = 0 / 0 |
| 3 | app | MADVISE X DONTNEED (val 1), retained = 1 | DONTNEED / 0 | 0 present | false (helper returned early) | 0 / 0 |
| 4 | app | exec job 42 uses only Y; X revalidated | DONTNEED / 0 | restore: 2097152 bytes read back | false (:686) | 0 + 512 = 512 / 0 |
| 5 | purge shrinker | X skipped (`-EBUSY`) | DONTNEED / 0 | 512 present | false | 512 / 0 |
| 6 | backup shrinker | X "never young"; back up again | DONTNEED / 0 | 2097152 bytes written out | false | 0 / 0 |
| 7 | app | exec job 43 | as step 4 | 2097152 bytes read | false | 512 / 0 |

Each round (steps 4 to 6): 2097152 + 2097152 = 4194304 bytes of backup I/O for a BO app said it does not need. Designed path (copy follows state): step 4 allocates fresh pages (0 bytes read), copy true, counts 0 / 512; step 5 drops 512 pages, state PURGED; later execs skip X (xe_vm.c:369-373); 0 bytes I/O. With no swap device, backed-up pages stay in shmem, so those 512 pages are not reclaimed at all (not modelled).

## What TLC says
Model `models/08-purgeable-reset/XePurgeMirror.tla`, `sh run.sh`. Actors: MadvDont/MadvWill (madvise), Exec (revalidate + populate), ShrinkPurge, ShrinkBackup, Evict (TTM eviction purges DONTNEED by state, xe_bo.c:1141). Invariants: DocDontneedNotBackedUp (xe_shrinker.c:291-293, xe_bo.c:1394-1397), CopyAgrees (populated => copy = state is DONTNEED), NoWillneedLoss. Re-run 2026-12-27:

| Config | Meaning | Result | States gen/distinct |
|---|---|---|---|
| B_Bug_doc | source behaviour | DocDontneedNotBackedUp broken (trace: ShrinkBackup -> MadvDont -> Exec -> ShrinkBackup) | 21/9 |
| B_Bug_copy | source | CopyAgrees broken | 19/8 |
| B_Bug_safety | source | NoWillneedLoss holds (no data lost) | 43/18 |
| B_FixSkipDont_* | exec skips DONTNEED like fault path: madvise + shrinker alone | hold | 17/7 |
| B_FixPopulate_* | populate sets copy from state | hold | 19/7 |

Ablation:

| Changed | Config | Result |
|---|---|---|
| copy updated even when unpopulated | B_AblMirrorAlways_doc | still broken (21/9): root is :686, not helper's early return |
| same, safety | B_AblMirrorAlways_safety, _AlwaysPop_safety | hold (45/19, 19/7) |
| copy-driven purge removed | B_AblNoPurgeCopy_doc | broken (16/7): purge path is what keeps sentence true |

## Already fixed or reported?
- Master a79543c10b20: xe_bo.c:686 unchanged since history start; `git log -S'xe_bo_set_purgeable_shrinker'` shows only 536a2ead3a8; `-S'Nothing in the DONTNEED band'` only a476811deb. No later change to populate or exec skip.
- WebSearch titles: only 2024-2025 shrinker postings; nothing on this.
- Not checked (blocked): intel-xe, patchwork, gitlab issues. Code is under active work; author of a476811deb may already have it.

## Fix idea and not proven
- Fix: at xe_bo.c:686 set copy from `xe_bo_madv_is_dontneed(bo)` (and choose fresh pages, not restore, for DONTNEED at :677), or make `xe_gpuvm_validate` skip DONTNEED BOs as fault path does.
- Not proven: how often userspace marks a swapped-out BO DONTNEED and keeps submitting on same VM (Mesa BO cache plausible; not checked). Cost only: no wrong data, no crash. Not run on hardware.
