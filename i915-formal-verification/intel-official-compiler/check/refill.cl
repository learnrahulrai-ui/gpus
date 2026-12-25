/* 32 new bits come in from the right, as in a decompressor or a random number generator */
kernel void k(global const ulong *a, global const uint *b, global const uint *n, global ulong *r) {
   size_t i = get_global_id(0);
   ulong x = a[i];
   for (uint k = 0; k < n[i]; k++)
      x = (x << 32) | b[i + k];
   r[i] = x;
}
