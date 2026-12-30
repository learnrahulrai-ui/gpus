#!/usr/bin/env python3
"""mixbytes.py VERSION DEVICE COUNT: inside an if, x = 4 bytes chosen from x (p) and y (q); compares with python"""
import os, sys, struct, random, tempfile, numpy as np, fuzz
from multiprocessing import Pool
def combos(n):
    R = random.Random(3); L = [''.join(R.choice('abcdABCD') for _ in range(4)) for _ in range(6 * n)]; L = [c for c in dict.fromkeys(L) if any(k in c for k in 'abcd') and any(k in c for k in 'ABCD')]; return L[:n]
def part(a):
    v, dev, C = a; os.environ['IGC'] = v; data = np.random.RandomState(4).bytes(4096); A = np.frombuffer(data, '<u4'); R = {}
    s = ''.join('__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16))) kernel void k%s(global const uint *a, global uint *r) { uint i = get_local_id(0); uint x = a[i], y = a[i + 32], c = a[i + 256]; if (c & 1) { uchar4 p = as_uchar4(x), q = as_uchar4(y); x = as_uint((uchar4)(%s)); r[i + 64] = c; } r[i] = x; }\n' % (c, ', '.join(('p' if k.islower() else 'q') + '.' + 'xyzw'['abcd'.index(k.lower())] for k in c)) for c in C)
    def want(c):
        o = np.full(512, 0xeeeeeeee, '<u4')
        for i in range(32):
            x, y, f = int(A[i]), int(A[i + 32]), int(A[i + 256]); b = {k: (x if k.islower() else y) >> 8 * 'abcd'.index(k.lower()) & 255 for k in 'abcdABCD'}
            if f & 1: x = sum(b[k] << 8 * n for n, k in enumerate(c)); o[i + 64] = f
            o[i] = x
        return o.tobytes()
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, e = fuzz.comp(dev, s, d, '')
        if K is None: return {c: 'no build' for c in C}
        for l in fuzz.execute(dev, [('k' + c, K['k' + c], want(c)) for c in C], data, d, ('-a',)).splitlines():
            w = l.split()
            if w and w[0][0] == 'k' and w[0][1:] in C: R[w[0][1:]] = 'ok' if w[1] == 'ok' else 'WRONG'
    return R
if __name__ == '__main__':
    v, dev, n = sys.argv[1], sys.argv[2], int(sys.argv[3]); C = combos(n); R = {}
    with Pool(int(os.environ.get('P', 2))) as p:
        for r in p.map(part, [(v, dev, C[k:k + 25]) for k in range(0, len(C), 25)]): R.update(r)
    W = [c for c in C if R.get(c) == 'WRONG']; print('%-7s %s: %d of %d wrong' % (v, dev, len(W), len(C)), W[:8], {x: list(R.values()).count(x) for x in set(R.values()) if x not in ('ok', 'WRONG')})
