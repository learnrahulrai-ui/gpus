# Formal verification of the i915 display power-well protocol (TLA+)

Starting point: a proposal to verify parts of the Linux `i915` driver, beginning with
display power wells. The proposal contained a TLA+ module, `PowerWell`, that had not
been run through a model checker. This directory runs it, and adds a second model.

Run everything: `./run.sh` (Java 11+; downloads `tla2tools.jar` v1.8.0 on first run).

**[ALL-BUGS.md](ALL-BUGS.md) lists all 48 bugs with their state. [KEEP-HUNTING.md](KEEP-HUNTING.md) has open leads.**

## Start here — two findings you can reproduce yourself in minutes

If you read nothing else, these two are the most independently checkable:

1. **Intel's own compiler (IGC) miscompiles a rotate of a negated value.** `intel-official-compiler/`. Build IGC untouched from current master and a two-line-patched build (`5-BUILD-AND-TEST.md`). The untouched build gives wrong answers for `rotate(-x, k)` (32 and 64 bit), `rotate(x, 32 - y)`, and `rotate(x, -y)` on Battlemage and Panther Lake; the patched build is correct; the plain-rotate control stays correct. Root cause: `MatchFunnelShiftRotate()` hands a source modifier to `rol`/`ror`, which ignore it (`PatternMatchPass.cpp:5373`–`5374`); the fix flips `true`→`false`, the same choice `MatchDp4a` already makes in that file. Independently seen on real UHD 770 silicon by the TornadoVM team (issue #1339). Intel's own commit `dcb92cc` (25 Nov) fixed the sibling `abs` form but not this one. Paste-ready issue report: `ROTATE-REPORT-FOR-INTEL.md`; full trail: `2-FACT-CHECK.md`. What still reproduces on today's source vs fixed-since: `CURRENT-MASTER-STATUS.md`.

2. **A formal check that xe's SVM bind cannot leave a stale GPU mapping — plus the exact 4-step race a tempting simplification would add.** `xe-svm-stale-map/`. Two commands, no GPU: the current discipline → no error across the whole bounded state space; a naive clear without the lock-spanned re-check → a concrete counterexample in 4 states. Every modeled behavior is pinned to a `drivers/gpu/drm/xe` line in `1-WHY-THE-LOCK.md`; the by-hand numbers are in `2-CONCRETE-RACE.md`.

Evidence levels across this repo: machine-code dumps, a software model of an Intel GPU core, and TLA+/TLC proofs, cross-checked against primary Intel source; the rotate miscompile also has third-party real-hardware corroboration. Most kernel-driver items are model-and-source findings not run on Intel silicon — each such directory says so.

Other directories, on Intel's kernel driver xe and on Intel's compilers:

| Directory | Content |
| --- | --- |
| `xe-g2h-credits/` | New bug: G2H credits leak across VF post-migration recovery until a sender spins forever holding `ct->lock`. TLA+ model, fix and kernel patch. |
| `antt-xe-proof/` | Same credit rule proved for every buffer size with the AnTT proof assistant; xe's stop path is rejected by the checker. |
| `rattle-credits/` | Same rule as a Rattle program with a ghost invariant (not yet compiled). |
| `xe-multi-queue/` | New bug: a GPU page fault waits behind an unrelated slow one while a page-fault worker is asleep, because xe wakes its workers by turn. TLA+ model, test of the driver's own file on a User Mode Linux kernel, kernel patch, fact check, photos. Not run on Intel hardware. Start with `1-BUG-AND-FIX.md`. |
| `xe-page-reclaim/` | New bug: on Nova Lake P, xe tells the GPU cache to flush the wrong pages when an address is unmapped while an earlier map of it is still queued, so dirty data stays behind for memory which was already given back. TLA+ model, kernel patch, fact check, answers to likely objections. The driver's own bind code was run on a User Mode Linux kernel; that test is kept private, as kernel rules ask. Not run on Intel hardware. Start with `1-BUG-AND-FIX.md`. |
| `xe-userptr-tlb/` | New bug: xe hands userptr pages back to the system while a TLB flush for them is still on its way. TLA+ model, kernel patch (version 2). Not run on Intel hardware. |
| `xe-tlb-timeout/` | New bug: a timeout of a TLB flush runs on the wrong queue and can overlap with a GPU restart. Kernel patch (version 2). |
| `xe-pte-notes/` | Six new bugs: xe loses track of what is in its page tables. Six kernel patches, TLA+ model, fact check, answers to likely objections. The driver's own code was run on a User Mode Linux kernel; tests are kept private, raw output is included. Not run on Intel hardware. |
| `dmem-protection/` | Three new bugs: Linux breaks its promise about protected video memory (cgroup dmem and TTM, all drivers with video memory). Three kernel patches, two TLA+ models, fact check, answers to likely objections. |
| `shader-compiler/` | Wrong results from Intel's shader compilers in Mesa, found by random testing against a software model of an Intel GPU core. Explanation, shaders, fact check, a page (`gpu-check.html`) which tests a real GPU in a browser. |
| `intel-official-compiler/` | Wrong results from Intel's own compiler (IGC: OpenCL, SYCL, oneAPI): rotate, byte swap, broadcast, lost minus, clustered reduction, red and blue, 64-bit halves, byte product sign, dot product. Explanation, fact check, check program for a real GPU, draft fixes (all built and tested), and two write-ups: 4-HASHCAT.md (a real program, hashcat, misses passwords) and 5-BUILD-AND-TEST.md (build IGC from source, untouched and repaired, and reproduce). |
| `tools/`, `hunt-logs/` | Random testers for both compilers, software model of an Intel GPU core, logs of the hunt. `tools/get-downloads.sh` fetches kernel source, Mesa and compiler builds again in the same versions. |
| `xe-svm-stale-map/` | Formal check (TLA+/TLC) that xe's SVM bind upholds no-stale-GPU-mapping, and why: one notifier_lock is held across the pages_valid re-check and the unconditional clear. Current code: no error. A naive clear without that span: TLC counterexample. Not a bug; the engineers' reasoning made explicit. |
| `xe-rediscovered/` | Two real, already-fixed xe races (ddb106d2120, 3ecbac2365b) found by TLC from a model of the code before each fix; current drm-xe-next passes. |

## What is modelled

A *power well* is a hardware power island. Driver code takes a reference
(`intel_display_power_get()`), touches registers behind the well, then drops the
reference (`intel_display_power_put()` or the deferred `intel_display_power_put_async()`).
The well must be on whenever a register behind it is accessed.

| File | Content |
| --- | --- |
| `power-well/PowerWell.tla` | The proposal's model, plus `TypeOK` (the "reference integrity" property, `users ∈ 0..MaxUsers`). |
| `power-well/PowerDomains.tla` | Per-thread model: each thread is `idle`, `held` or `access`; register access has **no** power guard, so safety must come from the protocol; adds a deferred (async) put handled by a worker; `BUGGY` seeds a bug in the worker. |

## Results (TLC, 3 references / 3 threads)

| # | Check | Result |
| --- | --- | --- |
| 1 | `PowerWell`: `TypeOK`, `SafeAccess`, `PowerConsistency`, no deadlock | Pass, 7 distinct states |
| 2 | `PowerDomains`: `TypeOK`, `SafeAccess`, `PowerConsistency`, `RefcountExact`, no deadlock, liveness `DeferredDrains` | Pass, 108 distinct states |
| 3 | `PowerDomains` with `BUGGY = TRUE` (worker switches the well off without looking at the count) | `SafeAccess` violated, 6-state trace below |
| 4 | Does `PowerDomains` refine `PowerWell`? | **No**, trace below |

### Check 3 counterexample (the seeded bug is found)

1. t1 takes a reference → well on, refcount 1.
2. t1 starts register access.
3. t2 takes a reference → refcount 2.
4. t2 does an async put → its reference moves to the worker (`deferred = 1`).
5. Worker runs, drops one reference (refcount 1) **and switches the well off**.
6. t1 is still accessing registers with the well off → `SafeAccess` fails.

### Check 4 counterexample (a limitation of the original model)

1. t2 takes a reference, 2. t1 takes a reference, 3. t1 starts register access,
4. t2 does a synchronous put while t1 is still accessing. Refcount goes 2 → 1 and the well stays on.

Step 4 is safe, yet `PowerWell`'s `Release` forbids it (`~accessing` is a global guard).
So the original model is stricter than a concurrent driver: it rules out
interleavings the real code allows, and proofs about it say nothing about them.
`PowerWell` is also too small to show this alone: only 7 states, and its
`SafeAccess` holds partly because `BeginAccess` is guarded by `power`.

## What this does **not** establish

- No correspondence to real i915 source has been checked. The kernel release is not
  pinned yet; function names above describe the intended mapping only.
- Not modelled: multiple wells per domain and their enable order, wakeref tracking,
  runtime PM (the device-level reference underneath the display reference), DC states,
  the hardware enable/ack latency, and cancellation of the async worker by a later get.
- Results hold for 3 threads only (finite model checking, not a proof for all N).

## Next steps

1. Pin a kernel tag and map each action to a code path (`intel_display_power.c`,
   `intel_display_power_well.c`).
2. Add a well enable state `enabling` between off and on, with an ack, so that
   "access before ack" becomes checkable.
3. Model several wells with a dependency order (a domain enables its wells in order and
   disables them in reverse).
4. Replace `PowerWell` as the abstract spec with one whose `Release` has no global guard,
   and check the refinement again.
