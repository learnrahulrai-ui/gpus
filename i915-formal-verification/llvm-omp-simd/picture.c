// For each pixel: store its color, switch 1 color off, then make it opaque.
// Each iteration uses only its own pixel, so the loop is a correct "omp simd" loop.
//   clang -O0 picture.c && ./a.out                       right
//   clang -O2 -fopenmp-simd picture.c && ./a.out         wrong colors
#include <stdio.h>

enum { N = 1024 };

__attribute__((noinline))
void paint(unsigned char (*px)[4], const unsigned char *gray, const int *off)
{
	#pragma omp simd
	for (int i = 0; i < N; i++) {
		px[i][0] = gray[i];
		px[i][1] = gray[i];
		px[i][2] = gray[i];
		px[i][off[i]] = 0;	// 0, 1 or 2
		px[i][3] = 255;
	}
}

int main(void)
{
	static unsigned char px[N][4], gray[N];
	static int off[N];
	int bad = 0;

	for (int i = 0; i < N; i++) {
		gray[i] = 100;
		off[i] = i % 3;
	}
	paint(px, gray, off);
	for (int i = 0; i < N; i++)
		bad += px[i][off[i]] != 0;
	printf("%d of %d pixels are wrong\n", bad, N);
	return bad != 0;
}
