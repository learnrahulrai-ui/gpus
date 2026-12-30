// A 64-bit value is stored in a picture element: upper half in .z, lower half in .w.
// Wrong with IGC 2.44.5 and newer source: the read message returns 2 parts (z, w) in 2 places,
// but the code takes places 2 and 3, where some other register is.
__attribute__((intel_reqd_sub_group_size(16)))
kernel void picture64(read_only image2d_t im, global const ulong *a, global ulong *r) {
   int i = get_global_id(0);
   uint4 p = read_imageui(im, (int2)(i, 0));
   ulong v = ((ulong)p.z << 32) | p.w;
   r[i] = v + a[i];
}
