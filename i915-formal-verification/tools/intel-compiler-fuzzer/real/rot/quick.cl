typedef unsigned int uint32_t;
#define ROTL32(x, n) rotate((x), (uint32_t)(n))
#define ROTR32(x, n) rotate((x), (uint32_t)(32-n))
kernel void k(global const uint *a, global uint *r) { size_t i = get_global_id(0); uint32_t mix[2] = { a[2 * i], a[2 * i + 1] }; uint32_t data; data = ROTR32(mix[0], mix[1] % 32); r[i] = data; }
