#pragma OPENCL EXTENSION cl_khr_subgroups : enable
// Every lane should get byte 1 of the value which lane 4 loaded. It gets byte 1 of lane 0.
__attribute__((intel_reqd_sub_group_size(16)))
kernel void lane_byte(global const uint *a, global uint *r) {
   uint i = get_global_id(0);
   r[i] = (sub_group_broadcast(a[i], 4) >> 8) & 0xff;
}
