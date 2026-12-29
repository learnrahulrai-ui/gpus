"""bc.py: values taken from another lane, then used in different ways. case: name, in type, out type, expression (x = a[i], y = a[i+32]), right answer f(i, X, Y, L) with L(n) = item which is lane n of my sub-group"""
import os, sys, tempfile, numpy as np, gen, fuzz
B = {'uchar': 8, 'ushort': 16, 'uint': 32, 'ulong': 64}; m32 = 0xffffffff; m64 = (1 << 64) - 1
by = lambda v, n: v >> 8 * n & 255
def run(cases, v, dev, sg, opts=''):
    os.environ['IGC'] = v; data = bytes(np.random.RandomState(11).bytes(4096)); src = gen.HEAD; exp = {}
    for n, t, rt, e, f in cases:
        f = f or (lambda i, X, Y, L: by(X[L(sg - 1)], 1))
        b, rb = B[t], B[rt]; g = lambda k: int.from_bytes(data[k * b // 8:(k + 1) * b // 8], 'little'); X = [g(k) for k in range(32)]; Y = [g(k + 32) for k in range(32)]
        src += '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const %s *a, global %s *r) { uint i = get_local_id(0); %s x = a[i], y = a[i + 32]; r[i] = %s; }\n' % (sg, n, t, rt, t, e)
        w = bytearray([0xee]) * 2048
        for i in range(32): w[i * rb // 8:(i + 1) * rb // 8] = (f(i, X, Y, lambda q: i // sg * sg + q) & (1 << rb) - 1).to_bytes(rb // 8, 'little')
        exp[n] = bytes(w)
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, src, d, opts)
        if K is None: return {n: 'no build' for n in exp} if len(cases) == 1 else {k: q for c in cases for k, q in run([c], v, dev, sg, opts).items()}
        o = fuzz.execute(dev, [(n, K[n], exp[n]) for n in exp], data, d, ('-a',)); R = {}
        for l in o.splitlines():
            q = l.split()
            if q and q[0] in exp: R[q[0]] = 'ok' if q[1] == 'ok' else 'WRONG' if 'WRONG' in l else ' '.join(q[2:])[:9]
    return {n: R.get(n, '?') for n in exp}
C = [
 ('b4_byte1', 'uint', 'uint', '(sub_group_broadcast(x, 4) >> 8) & 0xff', lambda i, X, Y, L: by(X[L(4)], 1)),
 ('b4_byte0', 'uint', 'uint', 'sub_group_broadcast(x, 4) & 0xff', lambda i, X, Y, L: by(X[L(4)], 0)),
 ('b4_byte3', 'uint', 'uint', 'sub_group_broadcast(x, 4) >> 24', lambda i, X, Y, L: by(X[L(4)], 3)),
 ('b4_half1', 'uint', 'uint', 'sub_group_broadcast(x, 4) >> 16', lambda i, X, Y, L: X[L(4)] >> 16),
 ('b4_half0', 'uint', 'uint', 'sub_group_broadcast(x, 4) & 0xffff', lambda i, X, Y, L: X[L(4)] & 0xffff),
 ('b0_byte1', 'uint', 'uint', '(sub_group_broadcast(x, 0) >> 8) & 0xff', lambda i, X, Y, L: by(X[L(0)], 1)),
 ('bfirst_byte1', 'uint', 'uint', '(sub_group_broadcast_first(x) >> 8) & 0xff', lambda i, X, Y, L: by(X[L(0)], 1)),
 ('blast_byte1', 'uint', 'uint', '(sub_group_broadcast(x, get_sub_group_size() - 1) >> 8) & 0xff', None),
 ('sh4_byte1', 'uint', 'uint', '(intel_sub_group_shuffle(x, 4u) >> 8) & 0xff', lambda i, X, Y, L: by(X[L(4)], 1)),
 ('sh4_byte3', 'uint', 'uint', 'intel_sub_group_shuffle(x, 4u) >> 24', lambda i, X, Y, L: by(X[L(4)], 3)),
 ('sh4_half1', 'uint', 'uint', 'intel_sub_group_shuffle(x, 4u) >> 16', lambda i, X, Y, L: X[L(4)] >> 16),
 ('b4_byte1_minus_y', 'uint', 'uint', '((sub_group_broadcast(x, 4) >> 8) & 0xff) + y', lambda i, X, Y, L: by(X[L(4)], 1) + Y[i]),
 ('sum_4_bytes', 'uint', 'uint', '(sub_group_broadcast(x, 4) & 0xff) + ((sub_group_broadcast(x, 4) >> 8) & 0xff) * 256 + ((sub_group_broadcast(x, 4) >> 16) & 0xff) * 65536 + (sub_group_broadcast(x, 4) >> 24) * 16777216', lambda i, X, Y, L: X[L(4)]),
 ('uc4_to_float', 'uint', 'uint', 'as_uint(convert_float(as_uchar4(sub_group_broadcast(x, 4)).y))', lambda i, X, Y, L: int.from_bytes(__import__('struct').pack('<f', float(by(X[L(4)], 1))), 'little')),
 ('l_neg_b1', 'ulong', 'ulong', '0ul - sub_group_broadcast(x, 1)', lambda i, X, Y, L: -X[L(1)]),
 ('l_y_minus_b1', 'ulong', 'ulong', 'y - sub_group_broadcast(x, 1)', lambda i, X, Y, L: Y[i] - X[L(1)]),
 ('l_y_minus_sh1', 'ulong', 'ulong', 'y - intel_sub_group_shuffle(x, 1u)', lambda i, X, Y, L: Y[i] - X[L(1)]),
 ('l_y_minus_b0', 'ulong', 'ulong', 'y - sub_group_broadcast(x, 0)', lambda i, X, Y, L: Y[i] - X[L(0)]),
 ('l_b1_times_y', 'ulong', 'ulong', 'sub_group_broadcast(x, 1) * y', lambda i, X, Y, L: X[L(1)] * Y[i]),
 ('l_b0_times_y', 'ulong', 'ulong', 'sub_group_broadcast(x, 0) * y', lambda i, X, Y, L: X[L(0)] * Y[i]),
 ('l_sh1_times_y', 'ulong', 'ulong', 'intel_sub_group_shuffle(x, 1u) * y', lambda i, X, Y, L: X[L(1)] * Y[i]),
]
def col(c): return run(C, *c)
if __name__ == '__main__':
    from multiprocessing import Pool
    cols = [(v, d, s) for v in sys.argv[1].split(',') for d in sys.argv[2].split(',') for s in (16, 32)]
    with Pool(4) as p: T = p.map(col, cols, chunksize=1)
    print('%-17s' % '', ' '.join('%-12s' % ('%s/%s/%d' % (c[0][:5], c[1], c[2])) for c in cols))
    for c in C: print('%-17s' % c[0], ' '.join('%-12s' % t[c[0]] for t in T))
