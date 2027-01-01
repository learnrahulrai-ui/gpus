## LLVM version and environment

```text
Ubuntu clang version 21.1.8 (6ubuntu1)
Target: x86_64-pc-linux-gnu
```

Claude Code also saw it with clang 18, 20, 22, 23 and 24 (f11cb31a3155, 19 December 2026) from Ubuntu and apt.llvm.org.

## Reproducer

```c
#include <stdio.h>

enum { N = 1024 };

__attribute__((noinline))
void move(float (*pos)[2], float (*vel)[2], float (*force)[2])
{
	#pragma omp simd
	for (int i = 0; i < N; i++) {
		vel[i][0] += force[i][0];
		vel[i][1] += force[i][1];
		pos[i][0] += vel[i][0];
		pos[i][1] += vel[i][1];
	}
}

int main(void)
{
	static float pos[N][2], vel[N][2], force[N][2];

	for (int i = 0; i < N; i++)
		force[i][0] = force[i][1] = 1;
	move(pos, vel, force);
	printf("%g %g\n", pos[5][0], pos[5][1]);
}
```

Ran locally with the commands below.

## Expected behaviour

`1 1` (matches `clang -O0` and `gcc -O2 -fopenmp-simd`).

## Actual behaviour

```text
$ clang -O0 particles.c -o p0 && ./p0
1 1
$ clang -O2 -fopenmp-simd particles.c -o p2 && ./p2
1 0
$ gcc -O2 -fopenmp-simd particles.c -o g2 && ./g2
1 1
```

`pos[i][1]` is calculated from the old `vel[i][1]`.

## Your commitment regarding this effort

I have a patch with a test, and can send it as a pull request. No bulk issue campaign.

## Related issues / fuzzing campaign

No duplicate found in `llvm/llvm-project`. PR #231849 would let more loops bypass the dependence checks in `LoopAccessInfo`, so they could get this problem, too.

## AI Declaration

Yes. Claude Code found this with its own random OpenCL program generator on PoCL 7.2 and reduced it to C. AI assistants also drafted this report, the analysis below and the patch. I ran the commands above locally.

## Analysis and possible fix (optional)

<details>
<summary> Click to expand (AI-generated analysis) </summary>

[AI-generated]

`LoopAccessInfo::analyzeLoop()` returns early when `TheLoop->isAnnotatedParallel()` is true, leaving `DepChecker->getDependences()` empty. That metadata guarantees independence across iterations, not within the same iteration.

`InterleavedAccessInfo::analyzeInterleaving()` uses `collectDependences()` and `canReorderMemAccessesForInterleavedGroups()`. Because `Dependences` is empty, it treats accesses in the same iteration as independent and groups the post-store reload of `vel[i][1]` with the earlier load of `vel[i][0]`. In `-print-after=loop-vectorize`, `pos[i][1] += vel[i][1]` uses the `<4 x float>` load from before the store to `vel`.

A fix could add the dependences between accesses which are based on the same object. This was tested by replacing `analyzeInterleaving()` in libLLVM 24 from apt.llvm.org, not with a full build. Of 1200 random loops, 215 gave a wrong result before, and none after. There was no new failure in the LoopVectorize and PhaseOrdering tests. It doesn't look at two pointer parameters which may point to the same array.

</details>
