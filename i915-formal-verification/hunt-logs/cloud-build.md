# Log: building Intel's compiler in the cloud, and what turned up meanwhile (24 December 2026)

Machine: 4 cores, 15 GB memory, no Intel GPU.

## 09:16 UTC start
- Goal: build Intel's official compiler (IGC) from today's source with LLVM 17, which Intel calls its production version. First
  untouched, then with draft repairs. Then run same tests on both.
- Meanwhile: look at 45 failing random kernels which nobody has examined.

## 09:20 UTC
- Source: master f690610e1848 (24 December, 01:53). LLVM 17.0.6, LLD, Clang, OpenCL-Clang and SPIR-V translator from Ubuntu 24.04. Configured
  at first attempt. Vector compiler (a separate part) is left out.
- One line of source is skipped in local build: `setErrorHandlingKind` (Ubuntu's SPIR-V translator is older). It is about error messages.

## 09:25 UTC two new strong faults
- 12 of 45 failing kernels have same cause: clustered reduction inside an "if" writes its result into sleeping lanes too.
  Cause: last instruction has "no mask". (Bug 44)
- Minus sign gets lost: `v = -q; s = 1 - q;` with 16-bit numbers inside an "if". Cause: `propagateType()` in last compiler stage rebuilds
  inputs and forgets their sign. (Bug 43)
- Both: every chip from Skylake to Panther Lake, every version from 2.5.6 to today's source, also Ubuntu 24.04's normal package.
- Nobody has reported them at Intel (issue list searched).
- Dropped: `(a - 24) + 1` merged with a wrong "never overflows" promise. Real in builds with LLVM 22, but already repaired in today's source.
- Rest of 45: 17 are byte or half swaps in place (bug 16, some with 64-bit halves), 5 are multiply-high of 16-bit numbers (already repaired), 1 is
  bug 17, 3 are `sub_sat(0, smallest number)`, 1 is `rhadd` of biggest number, 4 are a weakness of my model (-(-32768)), rest above.

## 09:29 UTC
- Build runs: about half of steps done. Repairs for both new faults are written, not compiled yet.
- Check program for a real chip has new tests M1, M2, C1. Verified: wrong with four builds on two chips in my model, controls right.
