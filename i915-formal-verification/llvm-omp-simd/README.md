# Bug 57: Clang reads a number before it has written it

State of 1 January 2027: **reported as [issue 258087](https://github.com/llvm/llvm-project/issues/258087), repair is [pull request 258118](https://github.com/llvm/llvm-project/pull/258118).** No earlier report found. Found with a random program tester, written with an AI assistant (Claude Code).

## Words

- **Compiler:** makes machine code from a C program. **Clang** is such a compiler.
- **LLVM:** code inside Clang. C compilers of Apple, AMD and Intel are made from it, too. I tested only LLVM's own versions.
- **Loop, round:** a loop does same work for many particles. 1 round is for 1 particle.
- **`#pragma omp simd`:** a line above a loop. A programmer promises with it: rounds do not need each other. So a compiler may do several rounds at same time. It is a standard, people use it to get fast programs.

## What goes wrong

[particles.c](particles.c) moves particles: new speed from force, then new place from new speed.

- To make place `y`, Clang reads speed `y` before it has written new speed `y`. So place `y` is made from old speed.
- Result is `1 0`, right is `1 1`. No warning, no crash.
- Clang 18, 20, 21, 22, 23 and 24 (19 December 2026) do it with `-O2`. GCC is right. Also shown with Ubuntu's own Clang 21.1.8 on a real computer.

[picture.c](picture.c) paints pixels and switches 1 color off in each. With Clang, 1024 of 1024 pixels are wrong.

## 2 views, each of them right

- LLVM part A (`LoopAccessInfo`): "rounds do not need each other, so I need not search for conflicts." Its list of conflicts stays empty.
- LLVM part B (`InterleavedAccessInfo`): "that list is empty, so I may change order inside a round, too."
- But that promise says nothing about order **inside** a round.

## Who is hit

- C and C++ programs with `#pragma omp simd` and points as arrays, for example `float v[n][2]`. With 3 or 4 numbers per point: only if it is built for AVX2, for example with `-march=native`.
- OpenCL programs on a CPU with PoCL. This is where I saw it at its beginning.
- Not hit in my tests: points as struct with names `x`, `y`, `z`, loops with threads only (`omp parallel for`), C++17 `unseq`.

## Repair

[Patch](0001-LV-dependences-within-an-iteration.patch) with a test, for LLVM of 1 January 2027, 50 new lines. If a programmer promised that rounds are independent, part B now looks itself for conflicts inside a round: for each array, it goes through all pairs of accesses in order. If 1 of them writes and they may touch same memory, they keep their order.

| check | without patch | with patch |
|---|---|---|
| random loops with a wrong result, from [random-loops.py](random-loops.py) | 1889 of 10000 | 0 of 10000 |
| LLVM's own tests: LoopVectorize, PhaseOrdering, LoopAccessAnalysis (1944, 396 of them cannot run here) | 1541 pass, 5 fail | 1541 pass, same 5 fail |
| its new test, 4 loops | fails | passes |
| machine code of 5 usual loops, SSE2 and AVX2 | | same, except a loop which was wrong before |
| time to compile a monster loop with 2500 accesses | 1.0 s | 2.2 s |

How it was tested: LLVM's tool `opt`, linked from ready-made parts of LLVM 24 (19 December 2026) and this changed file. Not with a full build of LLVM.

A shorter repair (stop all swaps) made loops 2 to 7 times slower, so I threw it away.

Not covered: a program which gives same array to a function under 2 names. With `c` and `a` as names of 1 array, `c[i][0] = a[i][0] + b[i][0]; c[i][1] = a[i][0] + b[i][1];` stays wrong. GCC 13 gives same wrong numbers there.

## Next

- Report: [issue 258087](https://github.com/llvm/llvm-project/issues/258087), text is in [ISSUE-TEXT.md](ISSUE-TEXT.md).
- Repair: [pull request 258118](https://github.com/llvm/llvm-project/pull/258118), from branch [lv-parallel-loop-dependences](https://github.com/learnrahulrai-ui/llvm-project/compare/main...lv-parallel-loop-dependences) of a fork. Its description was written by a human, LLVM demands that.
- Answers to reviewers: a human writes them in their own words.
- If somebody else repairs it: test it with [particles.c](particles.c), [picture.c](picture.c) and [random-loops.py](random-loops.py), and say so in that issue.
