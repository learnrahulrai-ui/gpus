import sys; sys.path.insert(0, '.'); from body import table
M = 0xffffffff; F = (1 << 64) - 1
lo = lambda x: x & M; hi = lambda x: x >> 32
C = lambda f: (lambda x, y: (f(x, y) if y & 1 else x, y if y & 1 else None))
W = lambda s: 'if (y & 1) { %s r[i + 64] = y; }' % s
rotl = lambda x, k: ((x << k) | (x >> (64 - k))) & F
table([
 ('v2_yx', 'ulong', 'uint2 v = as_uint2(x); if (y & 1) { v = v.yx; r[i + 64] = y; } x = as_ulong(v);', C(lambda x, y: lo(x) << 32 | hi(x))),
 ('v2_neg', 'ulong', 'uint2 v = as_uint2(x); if (y & 1) { v = (uint2)(-v.y, v.x); r[i + 64] = y; } x = as_ulong(v);', C(lambda x, y: lo(x) << 32 | (-hi(x) & M))),
 ('f2_rot', 'ulong', 'float2 v = as_float2(x); if (y & 1) { v = (float2)(-v.y, v.x); r[i + 64] = y; } x = as_ulong(v);', C(lambda x, y: lo(x) << 32 | (hi(x) ^ 0x80000000))),
 ('v4_s3210', 'ulong', 'ushort4 v = as_ushort4(x); if (y & 1) { v = v.s3210; r[i + 64] = y; } x = as_ulong(v);', C(lambda x, y: (x & 0xffff) << 48 | (x >> 16 & 0xffff) << 32 | (x >> 32 & 0xffff) << 16 | x >> 48)),
 ('v8_rev', 'ulong', 'uchar8 v = as_uchar8(x); if (y & 1) { v = v.s76543210; r[i + 64] = y; } x = as_ulong(v);', C(lambda x, y: int.from_bytes(x.to_bytes(8, 'little'), 'big'))),
 ('v4b_rev', 'uint', 'uchar4 v = as_uchar4(x); if (y & 1) { v = v.s3210; r[i + 64] = y; } x = as_uint(v);', C(lambda x, y: int.from_bytes(x.to_bytes(4, 'little'), 'big'))),
 ('v4b_rgb', 'uint', 'uchar4 v = as_uchar4(x); if (y & 1) { v = v.s2103; r[i + 64] = y; } x = as_uint(v);', C(lambda x, y: (x & 0xff00ff00) | (x & 255) << 16 | (x >> 16 & 255))),
 ('rot64_32', 'ulong', W('x = rotate(x, 32ul);'), C(lambda x, y: rotl(x, 32))), ('rot64_7', 'ulong', W('x = rotate(x, 7ul);'), C(lambda x, y: rotl(x, 7))), ('rot64_y', 'ulong', W('x = rotate(x, y >> 5);'), C(lambda x, y: rotl(x, (y >> 5) % 64) if (y >> 5) % 64 else x)),
 ('halves64', 'ulong', W('x = (x << 32) | (x >> 32);'), C(lambda x, y: rotl(x, 32))), ('shl64', 'ulong', W('x = x << 13;'), C(lambda x, y: x << 13 & F)), ('mul64', 'ulong', W('x = x * x;'), C(lambda x, y: x * x & F)), ('neg64', 'ulong', W('x = -x;'), C(lambda x, y: -x & F)),
 ('rot32_16', 'uint', W('x = rotate(x, 16u);'), C(lambda x, y: (x << 16 | x >> 16) & M)), ('bitrev', 'uint', W('x = bit_reverse(x);'), C(lambda x, y: int(format(x, '032b')[::-1], 2))), ('swapinhalf', 'uint', W('x = ((x & 0xff00ffu) << 8) | ((x >> 8) & 0xff00ffu);'), C(lambda x, y: (x & 0xff00ff) << 8 & M | x >> 8 & 0xff00ff)),
 ('swap16b', 'ushort', W('x = (ushort)((x << 8) | (x >> 8));'), C(lambda x, y: (x << 8 | x >> 8) & 0xffff)), ('spread', 'uint', W('x = x * 0x01010101u;'), C(lambda x, y: x * 0x01010101 & M)),
], opts='', wide=12)
