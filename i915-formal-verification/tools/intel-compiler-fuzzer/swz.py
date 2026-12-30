#!/usr/bin/env python3
"""swz.py VERSION DEVICE SIMD: every order of 4 parts: r[i] = as_ulong2(v.ORDER).sK + 1"""
import os, sys, tempfile, struct, itertools, numpy as np, fuzz
from multiprocessing import Pool
C = [(''.join(s), k) for s in itertools.product('xyzw', repeat=4) for k in (0, 1)]
def part(x):
    ver, dev, sg, Q = x; os.environ['IGC'] = ver; data = np.random.RandomState(5).bytes(4096); a = [int(z) for z in np.frombuffer(data, '<u4')]; R = {}
    s = ''.join('__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void k%d(global const uint *a, global ulong *r) { uint i = get_local_id(0); uint4 v = vload4(i, a); r[i] = as_ulong2(v.%s).s%d + 1; }\n' % (sg, n, C[n][0], C[n][1]) for n in Q)
    def want(n):
        o, k = C[n]; e = ['xyzw'.index(c) for c in o[2 * k:2 * k + 2]]
        return b''.join(struct.pack('<Q', ((a[4 * i + e[0]] | a[4 * i + e[1]] << 32) + 1) & (1 << 64) - 1) for i in range(32)) + b'\xee' * (2048 - 256)
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, s, d, '')
        if K is None: return {n: 'no build' for n in Q}
        for l in fuzz.execute(dev, [('k%d' % n, K['k%d' % n], want(n)) for n in Q], data, d, ('-a',)).splitlines():
            w = l.split()
            if w and w[0][0] == 'k' and w[0][1:].isdigit(): R[int(w[0][1:])] = 'ok' if w[1] == 'ok' else 'WRONG' if 'WRONG' in l else 'garbage address' if 'outside of any' in l else ' '.join(w[1:6])
    return R
if __name__ == '__main__':
    ver, dev, sg = sys.argv[1], sys.argv[2], int(sys.argv[3]); R = {}
    with Pool(2) as p:
        for r in p.map(part, [(ver, dev, sg, list(range(len(C)))[k::8]) for k in range(8)]): R.update(r)
    T = {}; [T.setdefault(R.get(n, '?'), []).append('%s.s%d' % C[n]) for n in range(len(C))]
    print(ver, dev, 'simd%d' % sg, {k: len(v) for k, v in T.items()}, 'wrong, e.g.:', [x for k, v in T.items() if k != 'ok' for x in v][:9])
