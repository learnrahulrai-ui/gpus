__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32)))
kernel void k(global const ulong *a, global const uint *b, global ulong *r) { uint i = get_local_id(0); r[i] = a[i] ^ (ulong)sub_group_broadcast(b[i], 0u); }
