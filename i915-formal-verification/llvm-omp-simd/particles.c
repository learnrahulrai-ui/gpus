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
