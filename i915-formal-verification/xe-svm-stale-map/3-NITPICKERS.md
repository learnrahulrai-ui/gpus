# Objections and answers

Intel has its own repair now (`4-TEST-OF-INTELS-REPAIR.md`), so patch of this folder is not sent. These answers still help to understand this bug.

Words are explained in `1-BUG-AND-FIX.md`. Numbers in brackets point to facts in `2-FACT-CHECK.md`.

**1. We ask again before we write. That catches it.**
It asks whether range has mapped pages (fact 7), not whether they are pages which entries were made from. After a page fault has mapped new ones, answer is yes.

**2. `range->lock` protects this.**
It is meant to (fact 17), and page fault worker keeps it until entries are written. Prefetch drops it after mapping (fact 4) and prepares and writes entries without it (fact 5).

**3. Lock of whole VM protects this.**
Until 6 August 2026 it did. Now it is lowered to read for a call which only prefetches (fact 2), and page faults hold it for read too (fact 3).

**4. VM's reservation lock is held from preparing to writing.**
Yes, but fault worker maps pages before it needs that lock (fact 11). Mapping is what turns "not mapped" back into "mapped".

**5. Fault worker writes right entries a moment later.**
Yes. But without a flush (fact 13), so GPU can go on with copies of old entries. In test it still read old data after everything was done.

**6. Your test waits on purpose.**
A test with a hook does, to show each step. Another test does not wait anywhere: wrong entries within seconds on 4 CPUs, 4 of 14900 ranges in 90 seconds.

**7. Does this happen on a real GPU?**
Not tried. Code and locks are xe's own, only GPU and firmware were pretended. Needed: a program which prefetches shared memory while GPU already works on it, and Linux changing pages there at that moment.

**8. Then it is too rare to matter.**
It is silent: wrong data, no message. And more ranges in a call make that gap longer, because entries of all ranges are prepared before any is written.

**9. Holding many `range->lock`s will deadlock.**
Others hold 1 at a time and never wait for another meanwhile. Only 1 prefetch per VM runs at a time, because each bind call begins with VM lock held for write. Lock checker had nothing to say about xe. Same range asked for several times in a call was tested.

**10. It makes page faults wait.**
Only faults on ranges of that running prefetch, and only while entries are prepared and written. After that worker finds a valid mapping and is done. Cost was not measured.

**11. Why not compare a counter or sequence number instead?**
Works in model (`RepairAskSame`). But fault worker also frees list of page addresses which prefetch is reading without a lock (fact 16). Keeping `range->lock` solves that too.

**12. Why not keep VM lock for write?**
Then page faults and threaded prefetch would wait for each other again. Avoiding that was why that series was written.

**13. Was this written by an AI?**
Found and written with help of an AI coding assistant, and patch says so. Model, facts with line numbers, and test on driver's own code are there to be checked. Test is available on request.
