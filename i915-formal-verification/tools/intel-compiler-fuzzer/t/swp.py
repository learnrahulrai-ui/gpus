import sys; sys.path.insert(0, '.'); from body import table
s16 = lambda x: (x & 255) << 8 | x >> 8 & 255
s32 = lambda x: int.from_bytes((x & 0xffffffff).to_bytes(4, 'little'), 'big')
s64 = lambda x: int.from_bytes(x.to_bytes(8, 'little'), 'big')
table([
 ('sw16_if', 'ushort', 'if (y & 1) { x = as_ushort(as_uchar2(x).s10); r[i + 64] = y; }', lambda x, y: (s16(x) if y & 1 else x, y if y & 1 else None)),
 ('sw16_ifonly', 'ushort', 'if (y & 1) x = as_ushort(as_uchar2(x).s10);', lambda x, y: s16(x) if y & 1 else x),
 ('sw32_if', 'uint', 'if (y & 1) { x = as_uint(as_uchar4(x).s3210); r[i + 64] = y; }', lambda x, y: (s32(x) if y & 1 else x, y if y & 1 else None)),
 ('sw32_ifonly', 'uint', 'if (y & 1) x = as_uint(as_uchar4(x).s3210);', lambda x, y: s32(x) if y & 1 else x),
 ('sw32_loop', 'uint', 'for (uint k = 0; k < (y & 7); k++) { x = as_uint(as_uchar4(x).s3210); x += k; }', lambda x, y: __import__('functools').reduce(lambda v, k: (s32(v) + k) & 0xffffffff, range(y & 7), x)),
 ('sw16_loop', 'ushort', 'for (uint k = 0; k < (y & 7); k++) { x = as_ushort(as_uchar2(x).s10); x += k; }', lambda x, y: __import__('functools').reduce(lambda v, k: (s16(v) + k) & 0xffff, range(y & 7), x)),
 ('sw64_if', 'ulong', 'if (y & 1) { x = as_ulong(as_uchar8(x).s76543210); r[i + 64] = y; }', lambda x, y: (s64(x) if y & 1 else x, y if y & 1 else None)),
 ('halves_if', 'uint', 'if (y & 1) { x = as_uint(as_ushort2(x).s10); r[i + 64] = y; }', lambda x, y: ((x >> 16 | x << 16) & 0xffffffff if y & 1 else x, y if y & 1 else None)),
 ('halves64_if', 'ulong', 'if (y & 1) { x = as_ulong(as_uint2(x).s10); r[i + 64] = y; }', lambda x, y: ((x >> 32 | x << 32) & (1 << 64) - 1 if y & 1 else x, y if y & 1 else None)),
 ('sw32_plain', 'uint', 'x = as_uint(as_uchar4(x).s3210);', lambda x, y: s32(x)),
 ('sw32_shift_if', 'uint', 'if (y & 1) { x = (x << 24) | ((x << 8) & 0xff0000u) | ((x >> 8) & 0xff00u) | (x >> 24); r[i + 64] = y; }', lambda x, y: (s32(x) if y & 1 else x, y if y & 1 else None)),
])
