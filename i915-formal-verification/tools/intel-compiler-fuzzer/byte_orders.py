import sys, os
sys.path.insert(0, 'S/igcx'); os.chdir('S/igcx')
import body
by = lambda v: [v >> 8 * k & 255 for k in range(4)]
mk = lambda b: sum(v << 8 * k for k, v in enumerate(b))
iff = lambda g: lambda x, y: (g(x, y), 1) if y & 1 else (x, None)
C = [('sh_' + s, 'uint', 'if (y & 1) { x = as_uint(as_uchar4(x).%s); r[i + 64] = 1; }' % s, iff(lambda x, y, s=s: mk([by(x)['xyzw'.index(c)] for c in s]))) for s in ('zyxw', 'wxyz', 'yxwz', 'wzyx', 'yzwx', 'xxzw', 'yxzw')]
body.table(C, versions=sys.argv[1].split(','), devs=('bmg', 'dg2'), sgs=(16,))
