# ptxas: wrong upper 16 bits of an 8 or 16 bit load, -O1 to -O3, still in 13.5.79

Sent to NVIDIA on 1 January 2027, [bug 7372347](https://developer.nvidia.com/bugs/7372347). Only NVIDIA and its reporter can open that page.

If a program loads an 8 or 16 bit value into a 32 bit register and uses only its upper half, ptxas returns the lower half instead of 0. There is no warning.

**To reproduce:** `nvcc repro.cu -o repro && ./repro`

```cpp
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
```

**Expected:** 0 and 0. With `-Xptxas -O0` it is right.

**Actual:** 0 and 5.

**Analysis:** The PTX is right, the SASS is wrong. Minimal PTX:

```
ld.global.u16 %r1, [%rd1];
mov.b32 {%rs1, %rs2}, %r1;
st.global.u16 [%rd2], %rs2;    // must store 0
```

SASS for sm_90:

```
LDG.E.U16 R3, desc[UR4][R2.64] ;
STG.E.U16 desc[UR4][R4.64], R3 ;
```

For a 32 bit load, ptxas loads only the 16 bits at offset 2, which is fine. It looks as if the same optimization handles loads which are narrower already, and then the upper half becomes the lower half.

- It needs a load (global or shared, signed or unsigned), and only the upper half may be used.
- `v >> 16` is right, because it becomes `shr.u32`.
- `memcpy()` to a `ushort2` and a union are wrong, too.
- OpenCL is affected as well: `as_ushort2((uint)x).s1` for a uchar x.

**Versions:** ptxas 12.9.86 and 13.5.79 generate this code for sm_75, sm_80, sm_86, sm_89, sm_90, sm_100, sm_103 and sm_120. 13.1.115 does, too (sm_75 and sm_90).

**Tested on:** a Turing chip (sm_75), driver 580.196.11, Ubuntu. 256 of 256 values were wrong, with code from nvcc 13.5.79 and with the JIT compiler of the driver.

Found with randomly generated programs. An AI assistant (Claude Code) helped to find it and to write this report.
