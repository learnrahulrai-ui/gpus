__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global uint *r) {
   uint lid = (uint)get_local_id(0);
   ushort v2 = (ushort)0x0u;
   v2 = (ushort)(-(uint)((global const ushort *)a)[lid + 0u]);
   ((global ushort *)(r + 0))[lid] = rotate(v2, (ushort)0xbu);
}

