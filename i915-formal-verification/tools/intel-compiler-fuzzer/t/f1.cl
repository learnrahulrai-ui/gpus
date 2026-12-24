__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global uint *r) {
   uint lid = (uint)get_local_id(0);
   uchar v0 = ((global const uchar *)a)[lid + 96u];
   ushort v4 = ((global const ushort *)a)[lid + 0u];
   if ((v0 >= (uchar)0x32u)) {
   } else {
      v4 = as_ushort(as_uchar2(v4).s10);
      ((global uchar *)(r + 64))[lid] = v0;
   }
   ((global ushort *)(r + 384))[lid] = v4;
}
