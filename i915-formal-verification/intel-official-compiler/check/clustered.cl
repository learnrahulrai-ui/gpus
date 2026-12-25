/* only lanes with an odd c enter the "if"; x of all other lanes must stay as it is */
__attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global const uint *c, global uint *r) {
   size_t i = get_global_id(0);
   uint x = a[i];
   if (c[i] & 1)
      x = sub_group_clustered_reduce_xor(x, 2u);
   r[i] = x;
}
