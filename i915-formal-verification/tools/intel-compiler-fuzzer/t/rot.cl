__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void rotr(global const uint *a, global uint *r) { uint i = get_local_id(0); r[i] = rotate(a[i], 32u - a[i + 32]); }
