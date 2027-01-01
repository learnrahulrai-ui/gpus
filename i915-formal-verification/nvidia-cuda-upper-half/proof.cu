// Upper 16 bits of a number which is stored with 32 or with 16 bits. For 16 bit numbers, the result must be 0.
#include <cstring>

__device__ unsigned load(const unsigned *a32, const unsigned short *a16, bool wide, int i)
{
	return wide ? a32[i] : a16[i];
}

extern "C" __global__ void upper_bit_cast(const unsigned *a32, const unsigned short *a16, int wide, unsigned *out)
{
	int i = threadIdx.x;
	out[i] = __builtin_bit_cast(ushort2, load(a32, a16, wide, i)).y;
}

extern "C" __global__ void upper_memcpy(const unsigned *a32, const unsigned short *a16, int wide, unsigned *out)
{
	int i = threadIdx.x;
	unsigned v = load(a32, a16, wide, i);
	ushort2 h;
	memcpy(&h, &v, 4);
	out[i] = h.y;
}

extern "C" __global__ void upper_union(const unsigned *a32, const unsigned short *a16, int wide, unsigned *out)
{
	int i = threadIdx.x;
	union { unsigned u; ushort2 h; } v;
	v.u = load(a32, a16, wide, i);
	out[i] = v.h.y;
}

// control: the same with a shift
extern "C" __global__ void upper_shift(const unsigned *a32, const unsigned short *a16, int wide, unsigned *out)
{
	int i = threadIdx.x;
	out[i] = load(a32, a16, wide, i) >> 16;
}
