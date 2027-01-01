# Formal verification of the i915 display power-well protocol (TLA+)

Starting point: a proposal to verify parts of the Linux `i915` driver, beginning with
display power wells. The proposal contained a TLA+ module, `PowerWell`, that had not
been run through a model checker. This directory runs it, and adds a second model.

Run everything: `./run.sh` (Java 11+; downloads `tla2tools.jar` v1.8.0 on first run).

**[ready-to-send/](ready-to-send/README.md): links and 1 command per patch.** **[ALL-BUGS.md](ALL-BUGS.md) lists all 62 bugs with their state. [CONTINUE-HERE.md](CONTINUE-HERE.md) says what is open and how to go on. [KEEP-HUNTING.md](KEEP-HUNTING.md) has open leads. [HOW-TO-BE-AHEAD.md](HOW-TO-BE-AHEAD.md) says where Intel does not look. [NOT-JUST-A-SMALL-BUG.md](NOT-JUST-A-SMALL-BUG.md) answers "this is just ...". [WHERE-TO-HUNT-IN-LINUX.md](WHERE-TO-HUNT-IN-LINUX.md) lists places which need no hardware.**

## Start here

1. **Newest releases of Intel's own compiler (IGC 2.44.0 to 2.44.6) build 64-bit numbers from wrong registers.** `((ulong)p.z << 32) | p.w` with `p` from `read_imageui()` does not depend on the image at all on Battlemage and Panther Lake. A new shortcut from October reads and writes vector elements at their full position, although the compiler gave room only to the used ones. Cause and commit are known. Ready to send: `intel-official-compiler/PACKED-PAIR-REPORT-FOR-INTEL.md`; explanation: `intel-official-compiler/7-PACKED-PAIR.md`. Found with a rule that needs no GPU and no expected answer: every access must end inside its own variable (`tools/intel-compiler-fuzzer/oob.py`).
2. **Intel's own compiler (IGC) forgets from which lane a value comes, and Intel's AI toolkit OpenVINO is hit.** `(sub_group_broadcast(x, 4) >> 8) & 0xff` takes a byte of lane 0. OpenVINO's 8-bit matrix product, compiled unchanged, reads 240 bytes, all from lane 0. The cause is found, in today's source too. Ready to send: `intel-official-compiler/LOST-LANE-REPORT-FOR-INTEL.md`.
3. **Intel's own compiler (IGC) drops a minus in front of a rotated number.** `rotate(-x, k)` gives the rotate of `x`, in every version we have and in today's source. IGC folds the minus into the rotate instruction, and IGC's own documentation says that this instruction takes none. Two-line fix, built and tested alone. Another team's program shows it on a real Intel chip (TornadoVM #1339). Ready to send: `intel-official-compiler/ROTATE-REPORT-FOR-INTEL.md`.
4. **What today's compiler source gets wrong, on which chip:** `intel-official-compiler/CURRENT-MASTER-STATUS.md`.
5. **Linux driver xe loses track of what is in its page tables.** Six bugs with patches. The GPU can write into memory of somebody else, or faults without end. Start with `xe-pte-notes/1-BUG-AND-FIX.md`.
6. **How TLA+ finds a bug in a driver without a GPU:** `xe-svm-stale-map/1-BUG-AND-FIX.md`. Page faults alone are fine, prefetch alone is fine, together they leave the GPU on pages which Linux has taken back. The model runs in 10 seconds. Intel found the same bug on its own and posted a repair on 22 December 2026, before us; `4-TEST-OF-INTELS-REPAIR.md` tests that repair.

What the evidence is: TLA+ models checked with TLC, the driver's own code on a test kernel, machine code, a software model of an Intel GPU core, and reading of Intel's source. We ran nothing on Intel hardware; where somebody else did, it is said.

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
| `xe-svm-read-only/` | New on 1 January: an Intel GPU may not read memory which is read-only, for example constants or a file. Two patches (RFC), tested with the real driver code on User Mode Linux, not on Intel hardware. |
| `dmem-protection/` | Three new bugs: Linux breaks its promise about protected video memory (cgroup dmem and TTM, all drivers with video memory). Three kernel patches, one of them sent, two TLA+ models, fact check, answers to likely objections. Bugs and patches were shown on a real AMD chip. |
| `shader-compiler/` | Wrong results from Intel's shader compilers in Mesa, found by random testing against a software model of an Intel GPU core. Explanation, shaders, fact check, a page (`gpu-check.html`) which tests a real GPU in a browser. |
| `intel-official-compiler/` | Wrong results from Intel's own compiler (IGC: OpenCL, SYCL, oneAPI): rotate, byte swap, broadcast, lost minus, clustered reduction, red and blue, 64-bit halves, byte product sign, dot product. Explanation, fact check, check program for a real GPU, draft fixes (all built and tested), and two write-ups: 4-HASHCAT.md (a real program, hashcat, misses passwords) and 5-BUILD-AND-TEST.md (build IGC from source, untouched and repaired, and reproduce). |
| `tools/`, `hunt-logs/` | Random testers for both compilers, software model of an Intel GPU core, logs of the hunt. `tools/get-downloads.sh` fetches kernel source, Mesa and compiler builds again in the same versions. |
| `xe-svm-stale-map/` | Known at Intel since 22 December 2026, found here without knowing that: a prefetch of shared memory writes page table entries for pages which Linux has taken back, if a GPU page fault maps the same range again in between. TLA+ model, own kernel patch (not sent), test of Intel's repair, fact check. The driver's own code was run on a User Mode Linux kernel; the test is kept private, as kernel rules ask. Not run on Intel hardware. Start with `1-BUG-AND-FIX.md`. |
| `network-hunt/` | Instructions for an agent which hunts logic faults in Linux networking code, with a packed kit of test tools. No finds in it. |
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
