# TLA+ night hunt, 27 December 2026

Model and source only. Linux master a79543c10b20 (24 December 2026, includes drm-next for 7.5). Nothing ran on Intel hardware. Found and written with help of an AI coding assistant. Mailing lists could not be read, so "nobody posted it" is not checked.

Every find had a hostile second read against 6 items: exact code lines, TLA+ trace mapped to those lines, fix holds and each protection removed breaks, trigger from a real ioctl sequence, harm a user notices, and a search for anything that already prevents it. Each write-up ends with that review.

## solid/ (all 6 items met)
| file | driver | in short |
|---|---|---|
| 19-ufence-chain-order.md | xe | timeline chain meant to order user-fence writes still writes newer value first; WAIT_USER_FENCE for newer value hangs (OA config path) |
| 34-autoreset-merge.md | xe | compute-runtime's re-bind of a freed host buffer merges with mirror neighbours and drops MADVISE_AUTORESET for whole mirror; later madvise hints survive munmap and hit next buffer at same address (series with similar title seen on dri-devel, not readable here) |

## unproven/ (mechanism holds; trigger from real userspace or harm not shown)
| file | driver | in short | weak item |
|---|---|---|---|
| 01-oa-restore.md | xe | after OA no-preempt stream stops, queue gets engine-class timeslice, not its own | no userspace sets both |
| 02-group-infence.md | xe | in-fence wait only on mode switch; not-ready job keeps fault queues off hardware | lost GPU time only; queue suspend class not ruled on |
| 03-group-preempt-vm.md | xe | preempt-fence VM exec on dma-fence side, queues never on group list | few setups; throughput only |
| 06-atomic-hint.md | xe | atomic hint read from 2 different copies | userspace already works around it |
| 08-purgeable-reset.md | xe | shrinker purgeable copy reset on restore | no userspace uses purgeable; newest code |
| 09-virtual-no-preempt.md | i915 | virtual request never preempts busy sibling | delay at most 1 timer tick at defaults |
| 10-virtual-bump-lost.md | i915 | priority raise for parked virtual request dropped | needs 3 user priority levels |
| 12-userptr-retry-fence.md | i915 | userptr retry publishes empty request into out-syncobjs | userspace use unverified |
| 16-parallel-ufence.md | xe | width-2 queue writes user fence when fastest batch ends | no userspace uses ufence on width>1 |
| 20-oa-fence-context-zero.md | xe | OA out-fence uses fence context 0, 2nd dependency dropped | no userspace; profiler only |
| 21-i915-signal-entry-waits.md | i915 | signal-only timeline entry still waits | lost overlap only |
| 22-vm-access-tiled.md | i915 | debugger reads linear bytes of a tiled GTT map | debugger only; may count as offsets |

`00-RERUN-OF-BRANCH-MODELS.md`: rerun of every model on branch claude/awesome-hawking-mf13cx; all 72 setups match.
Dropped after review: madvise preferred-location fd test (no device has 2 regions behind 1 fd).
