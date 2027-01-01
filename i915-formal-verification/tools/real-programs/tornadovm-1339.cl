// The program of TornadoVM issue 1339, rebuilt from its description.
// in = { x, n }. Both outputs have to be -x rotated right by n.
__kernel void k(__global long *in, __global long *out) {
  int x = (int) in[0];
  int n = (int) in[1];
  int v = (int) (0u - (uint) x);
  out[0] = (int) (((uint) v >> (n & 31)) | ((uint) v << ((0 - n) & 31)));
  out[1] = (int) rotate((uint) v, (uint) ((32 - n) & 31));
}
