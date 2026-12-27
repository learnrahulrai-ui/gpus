# TLA+ night hunt, 27 December 2026: 9 write-ups

Model and source only. Linux master a79543c10b20 (24 December 2026, includes drm-next for 7.5). Nothing ran on Intel hardware. Found and written with help of an AI coding assistant.

Not fixed in that tree. Mailing lists and Intel's xe tree could not be read from here, so "nobody posted it" is not checked.

Each file: what author wanted to guarantee, problem statement from start of code path, worked example with real numbers, TLC results, fix idea. Models in `models/`, each with `run.sh` (Java 11+, tla2tools.jar v1.8.0).

| file | driver | in short |
|---|---|---|
| 01-oa-restore.md | xe | after OA no-preempt stream stops, queue gets engine-class timeslice, not its own |
| 02-group-infence.md | xe | in-fence wait runs only when engine group switches mode; job not yet ready keeps fault queues off hardware |
| 03-group-preempt-vm.md | xe | exec on preempt-fence VM is put on dma-fence side, but its queues are never on group list |
| 04-prefloc-fd.md | xe | madvise "preferred location unchanged" test compares fd number, not memory region |
| 06-atomic-hint.md | xe | atomic hint stored on mapping and on buffer; page tables and fault handler read different copies |
| 08-purgeable-reset.md | xe | shrinker's purgeable copy reset when pages come back (weak, newest code) |
| 09-virtual-no-preempt.md | i915 | higher-priority request on virtual engine never preempts a busy sibling |
| 10-virtual-bump-lost.md | i915 | priority raise for request parked on virtual engine is dropped |
| 12-userptr-retry-fence.md | i915 | userptr retry still publishes empty request into out-syncobjs |

`00-RERUN-OF-BRANCH-MODELS.md`: rerun of every model on branch claude/awesome-hawking-mf13cx; all 72 setups match.
