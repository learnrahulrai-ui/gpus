#pragma OPENCL EXTENSION cl_khr_subgroups : enable
// Product of 4 bytes of lane 4 with 4 own bytes. Byte 0 comes from lane 0, the others from lane 4.
__attribute__((intel_reqd_sub_group_size(16)))
kernel void lane_dot(global const int *a, global const int *b, global int *r) {
   uint i = get_global_id(0);
   int x = a[i], y = b[i];
   r[i] = as_char4(sub_group_broadcast(x, 4))[0] * as_char4(y)[0] + as_char4(sub_group_broadcast(x, 4))[1] * as_char4(y)[1] +
          as_char4(sub_group_broadcast(x, 4))[2] * as_char4(y)[2] + as_char4(sub_group_broadcast(x, 4))[3] * as_char4(y)[3];
}
