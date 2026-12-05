# Q4 — local address-space atomic code generation

Exam anchor: PDF page 2, question 4. The question asks for the number of local-variable copies and shared-memory-variable copies across 10 × 10 blocks, each with 16 × 16 × 4 threads.

Case: LLVM NVPTX issue 232801.

Issue: https://github.com/llvm/llvm-project/issues/232801
Mailing-list copy of the original report: https://www.mail-archive.com/llvm-bugs%40lists.llvm.org/msg104670.html

The NVPTX backend emits atom instructions with the .local state-space qualifier for compare-and-exchange on a local pointer or an alloca rewritten to local address space. The PTX ISA permits scalar atom only for .global and .shared state spaces (or generic addressing that resolves to one of those spaces). PTXAS rejects the generated .local atom instruction.

Exact reported toolchain and target:
- LLVM 23.1.1; also reproduced by the reporter on LLVM main in September 2026.
- PTXAS 13.4.
- Target: sm_75.
- Issue status at inspection: open.

Reported output includes:
- atom.relaxed.sys.local.cas.b32
- PTXAS: State space incorrect for instruction 'atom'
- PTXAS: Modifier '.relaxed' cannot be applied to '.local' space

Fit: LOCAL-STORAGE COMPILER DEFECT. It concerns thread-local address space, but it does not change the exam's copy-count rules. The exam asks how many storage instances exist; this issue asks whether an atomic instruction is legal for a thread-private address.

Local status: NOT REPRODUCED. The user's recorded CUDA toolkit is 12.4, while the report uses PTXAS 13.4 and LLVM 23.1.1. The target architecture sm_75 matches, but the compiler versions do not.
