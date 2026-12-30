import imgsym, dump_seed, glob, sys
from multiprocessing import Pool
N = {'((ulong)p.z << 32) | p.w': 'wz', '((ulong)p.w << 32) | p.z': 'zw', '((ulong)p.x << 32) | p.w': 'wx', 'upsample(p.z, p.w)': 'wz', '((ulong)a[i] << 32) | p.w': 'w?', '((ulong)p.w << 32) | a[i]': '?w', 'as_ulong((uint2)(p.w, a[i]))': 'w?', '((ulong)p.w << 32) | i': '?w', '(ulong)p.z * 0x100000000ul + p.w': 'wz'}
def one(x):
    e, v, d, sg = x
    s = '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))\nkernel void k(read_only image2d_t im, global const uint *a, global ulong *r) {\n   uint i = get_local_id(0);\n   uint4 p = read_imageui(im, (int2)(i, 3)); r[i] = (%s) + 1;\n}\n' % (sg, e)
    o = dump_seed.dump(0, v, d, s, 'in-%d%s%s%d' % (list(N).index(e), v, d, sg)); f = glob.glob(o + '/*.visaasm'); return x, imgsym.follow(open(f[0]).read(), sg) if f else ('', None)
V = sys.argv[1].split(',')
with Pool(4) as p: R = dict(p.map(one, [(e, v, 'bmg', 16) for e in N for v in V], chunksize=1))
for e, w in N.items(): print('%-34s' % e, ' | '.join('%s: %s' % (v, (lambda m, g: 'cannot follow' if g is None else ('right' if all(g[k * 4:k * 4 + 4] == w[k] * 4 for k in (0, 1) if w[k] != '?') else 'WRONG, asks %s gets %s%s' % (m, g[0], g[4])))(*R[e, v, 'bmg', 16])) for v in V))
