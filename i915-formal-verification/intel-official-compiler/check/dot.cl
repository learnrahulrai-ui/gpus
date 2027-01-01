/* dot product of signed bytes: 4 from a, 2 from b */
#pragma OPENCL EXTENSION cl_khr_integer_dot_product : enable
__attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const uint *a, global const ushort *b, global int *r) {
   size_t i = get_global_id(0);
   r[i] = dot_4x8packed_ss_int(a[i], b[i]);
}
