# The stale mapping, by hand — real numbers, no hardware

This reconstructs what TLC finds, step by step, with concrete numbers you can check by counting. No GPU runs anywhere. A laptop running TLC produces every number below.

## Problem, stated fresh

Intel's xe driver lets a CPU and a GPU share memory addresses. Two paths race over one address range:

- **bind** (runs on a GPU page fault): reads which physical pages back that address right now, writes GPU page tables to point at them, marks the range usable.
- **notify** (runs on a CPU unmap or migrate): yanks those pages, puts different content at that address, and marks that it did so.

Question to settle: can a GPU mapping read "usable" while its page tables still point at pages a CPU has already taken back? If yes, a GPU reads wrong memory, quietly, with no crash to catch it.

## What decides "usable", defined from scratch

Three facts about a range, nothing hidden:

- **present** — range is bound into GPU page tables. yes or no.
- **invalidated** — a notifier has zapped this range since it was bound. yes or no.
- A mapping reads **usable** when present = yes AND invalidated = no.
- **seqno** — a plain counter a CPU bumps up by 1 on every notify. A bind writes down seqno value at a moment it reads pages, and is meant to compare that written-down value against current seqno before it commits.

**Truth demanded** (invariant checked at every state): a mapping that reads usable must point at live content. Written as a check: usable implies (what GPU page tables point at) equals (what a CPU holds at that address).

Two running numbers:

- **gpu-points-at** = content GPU page tables currently target.
- **cpu-has** = content a CPU currently holds at that address.

Start: cpu-has = 1, gpu-points-at = 0, present = no, invalidated = no, seqno = 0.

## Naive bind (clears invalidated, skips re-checking seqno): stale in 4 steps

**Step 1 — GPU faults, bind collects.** A bind reads cpu-has = 1 and seqno = 0, and writes down those 2 values (plans to write content 1, collected at seqno 0). Nothing else moves.
→ present = no, invalidated = no, gpu-points-at = 0, cpu-has = 1, seqno = 0.

**Step 2 — CPU unmaps and remaps.** cpu-has becomes 2. seqno becomes 1. Does invalidated turn on? It turns on only when present = yes. present = no here, so invalidated stays no.
→ present = no, invalidated = no, gpu-points-at = 0, cpu-has = 2, seqno = 1.

**Step 3 — bind commits, naive.** Writes page tables to its collected content 1, sets present = yes, clears invalidated = no. Skips comparing written-down seqno 0 against current seqno 1.
→ present = yes, invalidated = no, gpu-points-at = 1, cpu-has = 2, seqno = 1.

**Step 4 — run invariant.** Mapping reads usable (present = yes, invalidated = no). So invariant demands gpu-points-at = cpu-has, which reads 1 = 2. And 1 = 2 is false. Violated. GPU page tables point at content 1 while a CPU holds content 2. Stale, no crash.

## What a reviewer misses — crux

Watch invalidated across all 4 steps: no, no, no, no. It never turns on.

Why: notify landed at step 2, ahead of present at step 3, and notify turns invalidated on only when present already holds — nothing bound yet means nothing to zap. So invalidated catches a notify that arrives **after** a bind sets present, but is blind to a notify that arrives **before**, in a window between a bind's read (step 1) and a bind's write (step 3). That blind window is exactly this counterexample.

Only seqno sees it: 0 at collect, 1 at commit. So a bind's correctness in this window rests entirely on comparing 0 against 1 — not on invalidated at all. A reviewer who trusts invalidated to guard the range never looks at seqno, and ships the hole.

This also explains a line in real xe that reads wrong in isolation: its commit clears invalidated **unconditionally**. Safe only because a lock hold wraps both a seqno re-check and that clear, so a notify cannot slip between them. Pull them apart and step 1–4 above is what you get.

## Safe bind (real xe): same race, caught

Change step 3 to: compare written-down seqno 0 against current seqno 1. Equal? No. So a notifier fired; return retry, re-fault, commit nothing.
→ present stays no, gpu-points-at stays 0. Mapping never reads usable with stale content. Invariant holds.

TLC walked every ordering of collect, notify, commit under this discipline: 54 distinct states, search depth 8, no violation.

## Power of TLA+ with no hardware

This race needs a notify to land inside a narrow window between a bind's read and a bind's write, with present still off. A real GPU might hit that window rarely across countless faults, and you cannot force it on demand — so testing on silicon is a coin you cannot flip.

TLC runs no GPU. It enumerates every interleaving of collect, notify, commit by pure logic, and prints that exact 4-step path, on a laptop, in milliseconds. It also proves a safe version has no such path anywhere in its bounded space. Two commands, no silicon:

```
java -cp tla2tools.jar tlc2.TLC -config SvmBind_naive.cfg SvmBind.tla   # counterexample, 4 states
java -cp tla2tools.jar tlc2.TLC -config SvmBind_safe.cfg  SvmBind.tla   # no error, 54 states
```
