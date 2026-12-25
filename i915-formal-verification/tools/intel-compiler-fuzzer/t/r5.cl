__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global uint *r) {
   uint lid = (uint)get_local_id(0);
   long v0 = (long)0x0ul;
   long v1 = ((global const long *)a)[lid + 0u];
   long v2 = (long)0x0ul;
   v2 = v1;
   v1 = (long)((global const uint *)a)[lid + 32u];
   v0 = (long)((ulong)v2 * (ulong)(long)0xffffffffffffff01ul);
   ((global long *)(r + 64))[lid] = v0;
   ((global long *)(r + 128))[lid] = v1;
}
