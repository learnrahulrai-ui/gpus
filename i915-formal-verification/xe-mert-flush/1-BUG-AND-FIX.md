# Bug 55: memory is taken from a virtual machine, but 1 address cache is not told

Found on 30 December 2026, 12:50 UTC. Intel driver xe. State: not mailed. In Linux 7.0 to 7.4 and in Intel's newest tree of that day (`drm-xe-next`).

## Words

- **Shared GPU:** 1 graphics chip serves many virtual machines. Each gets a part of GPU memory.
- **LMTT:** a table in GPU memory. It says where memory of a virtual machine really is.
- **Address cache (TLB):** a unit remembers entries of such a table, so that it need not read them each time. When a table changes, each such cache must be told.
- **MERT:** a unit of its own in Intel's newest data center chip (Crescent Island), with its own address cache. Driver support came in November 2025.

## 2 beliefs, each true alone

1. Whoever wrote `lmtt_drop_pages()`: *"I clear an entry, call `lmtt_invalidate_hw()`, then all caches have forgotten it. Now I may free its tables."* True until November 2025.
2. Whoever added MERT: *"Flush for MERT belongs into `xe_lmtt_invalidate_hw()`, this is where a flush is made."* True for adding memory. But taking memory away calls another function whose name differs by 3 letters.

| function | tells GTs | tells MERT | used when |
|---|---|---|---|
| `xe_lmtt_invalidate_hw()` | yes | yes | memory was added |
| `lmtt_invalidate_hw()` | yes | **no** | memory is taken away |

## What happens, step by step

Intel's own documentation allows to change memory of a virtual machine while it is enabled (`vram_quota`).

1. A virtual machine uses its memory. MERT remembers: "its memory is at place 1".
2. Administrator writes 0 into `vram_quota`.
3. Driver clears that entry and tells GTs. **MERT is not told.**
4. Driver frees tables and memory. Place 1 is free now.
5. Somebody else, for example another virtual machine, gets place 1.
6. An access of that virtual machine goes through MERT. MERT still says "place 1". It reads or writes memory of somebody else.

With 0 as new size, no later step tells MERT. With another size, MERT is told at end, but memory was free in between.

## Repair

1 word: `lmtt_drop_pages()` calls `xe_lmtt_invalidate_hw()`. Patch: `0001-drm-xe-pf-...patch`. `checkpatch.pl --strict` complains only about a missing signature, which a human has to add.

## Proof

Model `Mert.tla`, run with `./run.sh`:

| case | today | with repair |
|---|---|---|
| new size 0 | **reaches foreign memory, 6 steps** | never |
| other new size | **reaches foreign memory** | never |

## Is it known?

Titles of 8 months of Intel's list (until 30 December) with LMTT or MERT: 11. None is about this. An open series of December ("Add helper to rewrite VF LMTT page table tree") touches same file for another reason.

## Honest limits

- Not triggered and not run. Patch compiles, and in compiled code `xe_lmtt_drop_pages()` calls the full flush. This chip is not in normal shops.
- Which accesses go through MERT is not written in driver source. Its interrupt is called `SOC_H2DMEMINT` and its error message "VF LMTT fault", so accesses of virtual machines go through it. An engineer at Intel knows for sure.
- If a full flush by GuC also reached MERT, there would be no fault. But then its authors would not have needed an own flush.
- Found with help of an AI coding assistant.
