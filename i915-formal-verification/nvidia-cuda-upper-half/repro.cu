// nvcc repro.cu -o repro && ./repro
//
// Upper 16 bits of a number which is stored with 32 or with 16 bits.
// For the 16 bit numbers, the result must be 0.
#include <cstdio>

__global__ void upper(const unsigned *a32, const unsigned short *a16, bool wide, unsigned *out)
{
	unsigned v = wide ? *a32 : *a16;

	*out = __builtin_bit_cast(ushort2, v).y;
}

int main()
{
	unsigned *a32, *out;
	unsigned short *a16;

	if (cudaMallocManaged(&a32, sizeof(*a32)) || cudaMallocManaged(&a16, sizeof(*a16)) ||
	    cudaMallocManaged(&out, sizeof(*out)))
		return 1;
	*a32 = 5;
	*a16 = 5;

	upper<<<1, 1>>>(a32, a16, true, out);
	cudaDeviceSynchronize();
	printf("5 stored with 32 bits: upper half is %u, expected 0\n", *out);

	upper<<<1, 1>>>(a32, a16, false, out);
	cudaDeviceSynchronize();
	printf("5 stored with 16 bits: upper half is %u, expected 0\n", *out);
	return cudaGetLastError() != cudaSuccess;
}
