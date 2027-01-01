__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const ushort *a, global ushort *r) { uint i = get_local_id(0); ushort x = a[i], y = a[i + 32]; if (y & 1) x = as_ushort(as_uchar2(x).s10); r[i] = x; }
