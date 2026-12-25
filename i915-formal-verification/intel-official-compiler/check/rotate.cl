kernel void k(global const uint *a, global const uint *b, global uint *r) {
   size_t i = get_global_id(0);
   r[i] = rotate(a[i], 32u - b[i]);   /* "rotate right by b": this line goes in wrong direction */
}
