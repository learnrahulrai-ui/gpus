kernel void k(global const uint *a, global ulong *r) { size_t i = get_global_id(0); r[i] = mul_hi((ulong)a[i], 0x123456789abcdeful); }
