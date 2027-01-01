/* swap red and blue of a pixel, only where a flag is set */
kernel void k(global const uint *a, global const uint *flag, global uint *r, global uint *count) {
   size_t i = get_global_id(0);
   uint px = a[i];
   if (flag[i] & 1) {
      px = as_uint(as_uchar4(px).zyxw);
      count[i] = 1;
   }
   r[i] = px;
}
