/* 8-bit signed numbers: times 3, then divided by 4 */
__attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const char *a, global char *r) {
   size_t i = get_global_id(0);
   char x = a[i];
   char y = x * 3;
   r[i] = y / 4;
}
