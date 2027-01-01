kernel void k(global const ushort *a, global ushort *r) { size_t i = get_global_id(0); ushort x = a[i], y = a[i + 32]; if (y & 1) { x = (ushort)((x << 8) | (x >> 8)); r[i + 64] = y; } r[i] = x; }
