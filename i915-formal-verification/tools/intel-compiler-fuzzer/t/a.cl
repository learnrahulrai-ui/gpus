kernel void k(global const uint *a, global uint *r) {
  uint i = get_global_id(0);
  uint x = a[i], b = a[i + 64];
  r[i] = x >= b ? x - b : 77u;
}
