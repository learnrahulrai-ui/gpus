kernel void k(global const int *a, global const int *c, global int *r, global int *s) {
   size_t i = get_global_id(0);
   int v = a[i];
   if (c[i] & 1) {
      short q = (short)v;
      v = -q;
      s[i] = 1 - q;
   }
   r[i] = v;
}
