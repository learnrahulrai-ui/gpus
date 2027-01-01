// 4 numbers of 32 bits are looked at as 2 numbers of 64 bits. Only .s1 is used.
// Wrong with IGC 2.44.5 and newer source: .s0 is used, and 2 registers of something else are overwritten.
__attribute__((intel_reqd_sub_group_size(16)))
kernel void vector64(global const uint4 *a, global ulong *r) {
   int i = get_global_id(0);
   uint4 v = a[i];
   r[i] = as_ulong2(v.xzyw).s1 + 1;
}
