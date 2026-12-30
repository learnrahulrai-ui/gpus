#!/usr/bin/env python3
"""vecz.py VERSIONS DEVICES: load a vector, take a part of it, look at that part as another type, use one element (or some).
Right answer: plain bytes in python."""
import os, sys, tempfile, numpy as np, fuzz
from multiprocessing import Pool
SZ = {'uchar': 1, 'ushort': 2, 'uint': 4, 'ulong': 8}
def cases():
    K = []
    for t, n in (('uint', 8), ('uint', 16), ('uint', 4), ('ulong', 4), ('ulong', 8), ('ushort', 16), ('ushort', 8), ('uchar', 16)):
        z = SZ[t]
        for part, first, cnt in (('', 0, n), ('.lo', 0, n // 2), ('.hi', n // 2, n // 2), ('.lo.hi', n // 4, n // 4), ('.hi.lo', n // 2, n // 4), ('.s%s' % ''.join('%x' % k for k in range(1, 5)), 1, 4)):
            if cnt < 2 or first + cnt > n: continue
            by = cnt * z
            for u, w in SZ.items():
                m = by // w
                if u == t or m not in (2, 4, 8, 16): continue
                for k in sorted({0, 1, m // 2, m - 1}):
                    K.append((t, n, part, u, m, k, first * z + k * w, w))
    return K
WAYS = {'one': ('r[i] = (ulong)%s ^ 7ul;', None), 'store': None, 'two': None}
def src(i, c, way, sg):
    t, n, part, u, m, k, off, w = c; e = 'as_%s%d(v%s).s%x' % (u, m, part, k)
    ld = 'vload%d(i, (global const %s *)a)' % (n, t)
    body = {'use': 'r[i] = (ulong)(%s ^ (%s)0x5a);' % (e, u), 'plus': 'r[i] = (ulong)(%s)(%s + (%s)3) ^ (ulong)i;' % (u, e, u), 'if': 'ulong q = i; if (c & 1u) q = (ulong)(%s)(%s + (%s)3); r[i] = q;' % (u, e, u)}[way]
    return '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void k%d(global const uint *a, global ulong *r) { uint i = get_local_id(0); uint c = a[i + 960]; %s%d v = %s; %s }\n' % (sg, i, t, n, ld, body)
def want(c, way, data):
    t, n, part, u, m, k, off, w = c; out = bytearray([0xee]) * 2048; W = np.frombuffer(data, '<u4')
    for l in range(32):
        b = l * n * SZ[t] + off; x = int.from_bytes(data[b:b + w], 'little'); M = (1 << 8 * w) - 1
        q = x ^ 0x5a if way == 'use' else (((x + 3) & M) ^ l) if way == 'plus' else ((x + 3) & M) if W[960 + l] & 1 else l
        out[l * 8:l * 8 + 8] = q.to_bytes(8, 'little')
    return bytes(out)
def part(a):
    v, dev, sg, way, k, md = a; os.environ['IGC'] = v; data = np.random.RandomState(31).bytes(4096); C = cases(); Q = list(range(len(C)))[k::md]; R = {}
    def go(Q):
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
            K, err = fuzz.comp(dev, ''.join(src(i, C[i], way, sg) for i in Q), d, '')
            if K is None:
                if len(Q) == 1: R[Q[0]] = 'no build'; return
                go(Q[:len(Q) // 2]); go(Q[len(Q) // 2:]); return
            for l in fuzz.execute(dev, [('k%d' % i, K['k%d' % i], want(C[i], way, data)) for i in Q], data, d, ('-a',)).splitlines():
                w = l.split()
                if w and w[0][1:].isdigit() and w[0][0] == 'k': R[int(w[0][1:])] = 'ok' if len(w) > 1 and w[1] == 'ok' else 'WRONG' if 'WRONG' in l else 'model ' + ' '.join(w[2:])[:40]
    for j in range(0, len(Q), 40): go(Q[j:j + 40])
    return a, R
if __name__ == '__main__':
    V, D = sys.argv[1].split(','), sys.argv[2].split(','); SG = [int(q) for q in os.environ.get('SG', '16').split(',')]; WAY = os.environ.get('WAY', 'use,plus,if').split(','); C = cases(); T = {}; n = {}
    with Pool(4) as p:
        for (v, d, s, w, k, m), R in p.imap_unordered(part, [(v, d, s, w, k, 3) for v in V for d in D for s in SG for w in WAY for k in range(3)]):
            for i, r in R.items(): T.setdefault((i, w), {})['%s/%s/%d' % (v, d, s)] = r; q = ('%s/%s/%d' % (v, d, s), r[:5]); n[q] = n.get(q, 0) + 1
    cols = ['%s/%s/%d' % (v, d, s) for v in V for d in D for s in SG]; print(len(C), 'cases'); print('%-46s %-5s %s' % ('', '', ' '.join('%-12s' % c for c in cols)))
    for (i, w), r in sorted(T.items()):
        if any(x != 'ok' and x != 'no build' for x in r.values()): t, nn, pp, u, m, k, *_ = C[i]; print('%-46s %-5s %s' % ('%s%d v; as_%s%d(v%s).s%x' % (t, nn, u, m, pp, k), w, ' '.join('%-12s' % r.get(c, '?')[:12] for c in cols)))
    print({k: x for k, x in sorted(n.items())})
