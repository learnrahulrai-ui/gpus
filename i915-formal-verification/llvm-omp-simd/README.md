# Bug 57: Clang reads a number before it has written it

State of 1 January 2027: **not reported yet. No such report found.** Found with a random program tester, written with an AI assistant (Claude Code).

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

[Patch](0001-LV-dependences-within-an-iteration.patch) with a test, for LLVM of 1 January 2027: part B also looks for conflicts inside a round, if A did not search.

| check | today | with patch |
|---|---|---|
| random loops with a wrong result, from [random-loops.py](random-loops.py) | 215 of 1200 | 0 of 1200 |
| LLVM's own tests which broke | | 0 |
| speed of 5 usual loops | | same machine code, if it was right before |

A shorter repair (stop all swaps) was 2 to 7 times slower, so I threw it away.

Tested by replacing 1 function in ready-made LLVM 24, not with a full build of LLVM.

Not covered: a program which gives same array to a function under 2 names. With `c` and `a` as names of 1 array, `c[i][0] = a[i][0] + b[i][0]; c[i][1] = a[i][0] + b[i][1];` stays wrong. GCC 13 gives same wrong numbers there.

## How to report it, 5 minutes

1. In a terminal:

   ```bash
   sudo apt install -y clang
   clang --version
   clang -O2 -fopenmp-simd particles.c -o p && ./p
   gcc -O2 -fopenmp-simd particles.c -o g && ./g
   ```

   Clang prints `1 0`, GCC prints `1 1`.
2. Open [LLVM's form for such bugs](https://github.com/llvm/llvm-project/issues/new?template=fuzzer-bug.md).
3. Title: `[fuzzer-found] [LV] Load is moved above a store to the same address in an omp simd loop`
4. Delete all text in its big field. Paste [ISSUE-TEXT.md](ISSUE-TEXT.md). Its version lines are for Ubuntu's Clang 21.1.8.
5. Read it, then press "Create".

LLVM's rules: AI help must be named (it is), you must have run that program yourself, and **text of a pull request must be your own words**. So do not send that patch before somebody asks, and write its description yourself.
