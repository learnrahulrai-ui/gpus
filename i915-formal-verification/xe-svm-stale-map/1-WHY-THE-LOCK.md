# Why xe's SVM bind holds one lock across check and clear — proved, with the counterexample

State on 24 December 2026. This is not a bug in current xe. It is a formal check that a tricky piece of current xe is correct, and a TLA+ counterexample showing what breaks if a tempting simplification is made. Found by reading drm-xe-next and checking a model with TLC.

## Words first

- **SVM** (shared virtual memory): CPU and GPU share one address space. A page can live in system memory or in GPU memory, and moves as each side faults on it.
- **Range**: a run of addresses SVM tracks together.
- **MMU notifier**: a callback Linux fires when a process unmaps or migrates a page. xe uses it to zap any GPU mapping of that page.
- Two bits per tile decide if a GPU mapping is good (`xe_vm_has_valid_gpu_mapping`):
  - `present`: range is bound into a tile's page tables.
  - `invalidated`: a notifier has zapped it since.
  - Good means `present AND NOT invalidated`.

## Two paths that race

- **Bind** (on a GPU fault, `xe_pt.c`): collect which CPU pages back the range right now, write page tables to them, set `present`, clear `invalidated` (`range_present_and_invalidated_tile`).
- **Notify** (on a CPU unmap or migrate, `xe_svm.c`): zap page tables, set `invalidated`, and move an mmu seqno on (`xe_svm_range_notifier_event_begin`).

Danger: a notifier fires after Bind read which pages back the range, but before Bind writes page tables. If Bind then clears `invalidated`, a mapping reads good while page tables point at pages the CPU has taken back. GPU reads wrong memory. No crash.

## What current xe does, and the subtle part

- `range_present_and_invalidated_tile` clears `invalidated` **unconditionally**. Read alone, that looks wrong — it throws away a notifier's mark.
- It is right because of **where** it sits. `xe_pt_svm_userptr_pre_commit` takes `gpusvm.notifier_lock` in write, re-checks `xe_svm_range_pages_valid` (did the seqno move since collect?), and if a notifier fired, returns `-EAGAIN` and the fault retries. If not, it keeps the lock held, through the page-table write, through the clear, and only drops it late in `xe_pt_update_ops_run`. Notify also needs that lock.
- So re-check and clear live inside one lock hold. No notifier can slip between them. Clearing unconditionally is then correct, because a notifier that fired was already caught by the re-check.

Note the sister path for ordinary userptr (`bind_op_commit`) solves the same danger a different way: an `invalidate_on_bind` flag that *keeps* `invalidated` set. Two mechanisms, one hazard.

## The proof

`SvmBind.tla` models both paths, the seqno, the lock, and this truth: `gpuData` = what page tables point at, `cpuData` = what the CPU has there now. Invariant:

    NoStaleMapping == (present /\ ~invalidated) => gpuData = cpuData

A flag `SafeDiscipline` picks the version:

- `TRUE` models current xe: re-check under the lock that also covers the clear.
- `FALSE` models the naive clear a reader might write: clear without that re-check.

TLC result (`run-safe.txt`, `run-naive.txt`):

- `SafeDiscipline = TRUE`: **no error**, whole bounded state graph searched. Current xe upholds the invariant.
- `SafeDiscipline = FALSE`: **invariant violated in 4 steps**:
  1. Bind collects pages (data 1) at seqno 0.
  2. Notify: CPU remaps, data is 2 now, seqno 1.
  3. Bind commits without re-checking: writes page tables to data 1, sets `present`, clears `invalidated`.
  4. Mapping reads good (`present`, not `invalidated`) but page tables point at data 1 while the CPU has data 2. Stale.

## Why this is worth keeping

- It is the engineers' reasoning made explicit: that lock is held across two steps that look separable, and the clear is unconditional, on purpose. A later patch that "tidies" either one silently corrupts GPU reads, with no crash to catch it.
- Run it:

      java -cp tla2tools.jar tlc2.TLC -config SvmBind_safe.cfg  SvmBind.tla   # no error
      java -cp tla2tools.jar tlc2.TLC -config SvmBind_naive.cfg SvmBind.tla   # counterexample

## Model faithful to source — checked line by line (24 December 2026)

Every behavior `SvmBind.tla` models was read from drm-xe-next, not assumed. Files under `drivers/gpu/drm/xe`:

- **Clear is unconditional.** `range_present_and_invalidated_tile` (`xe_pt.c:2658`) runs `WRITE_ONCE(range->tile_invalidated, range->tile_invalidated & ~tile_mask)` at `xe_pt.c:2667`, no guard ahead of it. Model: commit clears invalidated with no condition.
- **Notify marks invalidated only when already present.** `xe_svm_range_notifier_event_begin` (`xe_svm.c:163`) returns at `xe_svm.c:178` — `if (range->base.flags.unmapped || !range->tile_present) return 0;` — ahead of its `tile_invalidated |= BIT(id)` at `xe_svm.c:199`. So a notify that lands before a bind sets present writes no invalidated mark. Model matches: invalidated turns on only under present. This is what the 4-step counterexample rides on.
- **Seqno moves anyway.** That early return is xe's own callback; Linux's mmu-interval machinery moves its sequence around every unmap regardless, and a bind re-reads it through `mmu_interval_read_retry` (`xe_pt.c:1574`). So seqno sees a notify that invalidated-bit alone misses. Model matches: notify bumps seq every time, marks invalidated only under present.
- **Re-check sits under notifier_lock held write.** `down_write(&vm->svm.gpusvm.notifier_lock)` (`xe_pt.c:1514`), `xe_svm_range_pages_valid` re-check under it (`xe_pt.c:835`, `1619`, `1636`), lock documented as "full protection against page table changes" (`xe_pt.c:1097`). Model: commit runs only while lock = bind, re-check and clear in one hold.
- **Valid means present and not invalidated.** `(range->tile_present & ~range->tile_invalidated & tile_mask) == tile_mask` (`xe_svm.c:1074`). Model: `NoStaleMapping` antecedent is `present /\ ~invalidated`.

An Intel engineer opens each line and confirms model against source in minutes, no GPU.
