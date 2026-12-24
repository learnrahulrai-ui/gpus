#pragma OPENCL EXTENSION cl_intel_subgroups : enable
__attribute__((intel_reqd_sub_group_size(32)))
kernel void k(global const ulong *a, global ulong *r) {
   size_t i = get_global_id(0);
   r[i] = a[i] ^ sub_group_broadcast(a[i], 0u);
}
