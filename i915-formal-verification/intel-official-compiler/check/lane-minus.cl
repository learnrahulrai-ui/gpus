#pragma OPENCL EXTENSION cl_khr_subgroups : enable
// Every lane should subtract the value which lane 0 loaded. It subtracts its own.
// Chips without 64-bit integers in hardware: Tiger Lake to Arrow Lake, Arc A-series.
__attribute__((intel_reqd_sub_group_size(16)))
kernel void lane_minus(global const long *a, global const long *b, global long *r) {
   uint i = get_global_id(0);
   r[i] = b[i] - sub_group_broadcast(a[i], 0);
}
