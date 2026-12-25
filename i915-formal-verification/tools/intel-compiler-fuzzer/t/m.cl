kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16))) void k(global const long *a, global long *r) { uint i = get_local_id(0); r[i] = a[i] * -255L; }
