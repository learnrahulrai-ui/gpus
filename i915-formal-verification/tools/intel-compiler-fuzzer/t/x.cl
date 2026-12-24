__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32)))
kernel void k(global const uint *a, global uint *r) {
   uint lid = (uint)get_local_id(0);
   long v0 = ((global const long *)a)[lid + 32u];
   uint v2 = ((global const uint *)a)[lid + 64u];
   v0 = (long)(v0 ^ sub_group_broadcast((long)v2, 15u));
   ((global long *)(r + 64))[lid] = v0;
}
