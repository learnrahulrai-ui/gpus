import sys, os
sys.path.insert(0, 'S/igcx'); os.chdir('S/igcx')
import body
M = 0xffffffff
rol = lambda v, k, b: ((v & (1 << b) - 1) << k % b | (v & (1 << b) - 1) >> (b - k % b)) & (1 << b) - 1 if k % b else v & (1 << b) - 1
s32 = lambda v: v - (1 << 32) if v >> 31 & 1 else v
by = lambda v: [v >> 8 * k & 255 for k in range(4)]
mk = lambda *b: sum(v << 8 * k for k, v in enumerate(b))
iff = lambda g: lambda x, y: (g(x, y), 1) if y & 1 else (x, None)
C = [
 ('rot_plain',            'uint', 'x = rotate(x, y);', lambda x, y: rol(x, y, 32)),
 ('rot_neg',              'uint', 'x = rotate(-x, 7u);', lambda x, y: rol(-x, 7, 32)),
 ('rot_32_minus_y',       'uint', 'x = rotate(x, 32u - y);', lambda x, y: rol(x, 32 - y, 32)),
 ('rot_minus_y',          'uint', 'x = rotate(x, -y);', lambda x, y: rol(x, -y, 32)),
 ('rot_abs_builtin',      'uint', 'x = rotate(abs((int)x), 7u);', lambda x, y: rol(abs(s32(x)), 7, 32)),
 ('rot_abs_byhand',       'uint', 'int v = (int)x; x = rotate((uint)(v < 0 ? -v : v), 7u);', lambda x, y: rol(abs(s32(x)), 7, 32)),
 ('rot_abs_builtin_or1',  'uint', 'x = rotate(abs((int)(x | 1u)), 7u);', lambda x, y: rol(abs(s32(x | 1)), 7, 32)),
 ('rot_by_abs_builtin',   'uint', 'x = rotate(x, abs((int)y));', lambda x, y: rol(x, abs(s32(y)), 32)),
 ('rot_by_abs_byhand',    'uint', 'int v = (int)y; x = rotate(x, (uint)(v < 0 ? -v : v));', lambda x, y: rol(x, abs(s32(y)), 32)),
 ('rot_neg64',            'ulong', 'x = rotate(-x, 7ul);', lambda x, y: rol(-x, 7, 64)),
 ('rot_neg16',            'ushort', 'x = rotate((ushort)-x, (ushort)3);', lambda x, y: rol(-x, 3, 16)),
 ('rb_zyxw_if',           'uint', 'if (y & 1) { x = as_uint(as_uchar4(x).zyxw); r[i + 64] = 1; }', iff(lambda x, y: mk(*[by(x)[k] for k in (2, 1, 0, 3)]))),
 ('rb_zyxw_noif',         'uint', 'x = as_uint(as_uchar4(x).zyxw);', lambda x, y: mk(*[by(x)[k] for k in (2, 1, 0, 3)])),
 ('mix_bytes_if',         'uint', 'if (y & 1) { uchar4 p = as_uchar4(x), q = as_uchar4(y); x = as_uint((uchar4)(q.x, p.x, q.y, p.y)); r[i + 64] = 1; }', iff(lambda x, y: mk(by(y)[0], by(x)[0], by(y)[1], by(x)[1]))),
 ('mix_bytes_noif',       'uint', 'uchar4 p = as_uchar4(x), q = as_uchar4(y); x = as_uint((uchar4)(q.x, p.x, q.y, p.y));', lambda x, y: mk(by(y)[0], by(x)[0], by(y)[1], by(x)[1])),
]
v = sys.argv[1].split(','); d = sys.argv[2].split(',')
body.table(C, versions=v, devs=d, sgs=(16, 32))
