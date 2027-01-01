/* only lanes with an odd c enter the "if": swap the 32-bit halves of x and xor with a key */
kernel void k(global const ulong *a, global const uint *c, global const ulong *key, global ulong *r, global uint *t) {
   size_t i = get_global_id(0);
   ulong x = a[i];
   if (c[i] & 1) {
      x = as_ulong(as_uint2(x).yx ^ as_uint2(key[i]));
      t[i] = c[i];
   }
   r[i] = x;
}
