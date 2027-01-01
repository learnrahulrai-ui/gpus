#pragma OPENCL EXTENSION cl_intel_subgroups : enable
__attribute__((reqd_work_group_size(64,1,1))) kernel void k(global const ulong *X, global const ulong *Y, global ulong *R) { size_t i = get_global_id(0); ulong x = X[i], y = Y[i]; R[i] = (ulong)rotate((uint)x, 32u - (uint)y); }
