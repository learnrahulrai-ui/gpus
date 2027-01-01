## LLVM version and environment

PUT THE FIRST LINE OF `clang --version` HERE, x86-64 Linux.

Also seen with clang 18, 20, 21, 22, 23 and 24 (f11cb31a3155, 19 December) from Ubuntu and apt.llvm.org.

## Reproducer

```c
// clang -O2 -fopenmp-simd particles.c && ./a.out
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

## Expected behaviour

`1 1`, as with `-O0` and with gcc.

## Actual behaviour

`1 0`. `pos[i][1]` is calculated from the old `vel[i][1]`.

## Your commitment regarding this effort

I have a patch with a test, and would like to send it as a pull request. I don't plan to send many issues.

## Related issues / fuzzing campaign

I didn't find a report of this. #231849 would skip the dependence checks for more loops, so they could get this problem, too.

## AI Declaration

Yes. Claude Code found this with random OpenCL programs on PoCL, reduced it to C, and wrote the analysis, the patch and this text. I ran the reproducer myself, and I have read the text.

## Analysis and possible fix (optional)

<details>
<summary> Click to expand ... </summary>

This part is AI-generated, from reading the code and from tests.

`LoopAccessInfo::analyzeLoop()` doesn't look for dependences if the loop is annotated parallel. It returns early, and `getDependences()` is an empty list. That is right for dependences between iterations.

`InterleavedAccessInfo::canReorderMemAccessesForInterleavedGroups()` takes the empty list as "no dependence", and reorders accesses of the same iteration, too. Here, the second load of `vel[i][1]` joins a group with the load of `vel[i][0]`, and moves above the store to `vel[i][1]`.

Stores are sunk in the same way, for example in `p[i][0] = 7; p[i][k[i]] = 0; p[i][1] = 9;`, where the 0 gets lost.

A fix could add the dependences between accesses which are based on the same object. I tested this by replacing `analyzeInterleaving()` in libLLVM from apt.llvm.org, not with a full build:

- Of 1200 random loops, 215 gave a wrong result before, and none after.
- No new failure in the LoopVectorize and PhaseOrdering tests.
- Five typical loops (complex multiplication, butterfly, ...) get the same code as before, unless it was wrong. Assuming a dependence between all accesses fixes the bug, too, but makes them up to 7 times slower.

</details>
