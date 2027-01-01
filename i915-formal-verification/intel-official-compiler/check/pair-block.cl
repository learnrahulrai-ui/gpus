// A 64-byte block, written as 32-bit words and as 64-bit words, as in many hash functions.
// Wrong with IGC 2.44.5: result goes to a garbage address (address register is overwritten).
__attribute__((intel_reqd_sub_group_size(16)))
kernel void block64(global const uint16 *a, global uint16 *r) {
   uint i = get_global_id(0);
   uint16 block = a[i];
   uint *w = (uint *)&block;
   ulong *q = (ulong *)&block;
   w[1] = i;
   q[0] = q[1] + 1;
   r[i] = block;
}
