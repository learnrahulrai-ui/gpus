/* "if this data has other byte order, swap its four words" */
#define SWAP(v) (((v) << 24) | (((v) << 8) & 0xff0000u) | (((v) >> 8) & 0xff00u) | ((v) >> 24))
kernel void k(global const uint *in, global uint *out, uint other_byte_order) {
   size_t i = get_global_id(0) * 4;
   uint a = in[i], b = in[i + 1], c = in[i + 2], d = in[i + 3];
   if (other_byte_order) {
      a = SWAP(a);
      b = SWAP(b);
      c = SWAP(c);
      d = SWAP(d);
   }
   out[i] = a; out[i + 1] = b; out[i + 2] = c; out[i + 3] = d;
}
