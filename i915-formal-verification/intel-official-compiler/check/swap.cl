kernel void k(global const uint *a, global const uint *b, global uint *r, global uint *s) {
   size_t i = get_global_id(0);
   uint x = a[i];
   if (b[i] & 1) {
      x = (x << 24) | ((x << 8) & 0xff0000u) | ((x >> 8) & 0xff00u) | (x >> 24);
      s[i] = b[i];
   }
   r[i] = x;
}
