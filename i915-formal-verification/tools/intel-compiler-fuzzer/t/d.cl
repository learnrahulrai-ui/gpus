#pragma OPENCL EXTENSION cl_khr_integer_dot_product : enable
kernel void k(global uint *a) { a[0] = dot_4x8packed_uu_uint(a[1], a[2]); a[5] = dot_acc_sat_4x8packed_su_int(a[1], a[2], (int)a[3]); }
