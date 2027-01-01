__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global uint *r) {
   uint lid = (uint)get_local_id(0);
   long v0 = ((global const long *)a)[lid + 32u];
   v0 = add_sat(v0, v0);
   ((global long *)(r + 0))[lid] = v0;
}

