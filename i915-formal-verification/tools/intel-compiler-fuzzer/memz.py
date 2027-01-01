#!/usr/bin/env python3
"""memz.py DEVICE FIRST COUNT [VERSION]: random loads and stores of different sizes to overlapping places, each lane in its own 64 bytes.
Finds wrong merging, reordering and forwarding of memory accesses. Every result is compared with a byte array in python."""
import random, os, sys, tempfile, re, numpy as np, fuzz
SP = os.environ.get('SPACE', 'global')          # global, private (array of 64 bytes) or local
from multiprocessing import Pool
SZ = {'uchar': 1, 'char': 1, 'ushort': 2, 'short': 2, 'uint': 4, 'int': 4, 'ulong': 8, 'long': 8}
def M(b): return (1 << b) - 1
class G:
    def __init__(s, seed, n=None):
        s.r = r = random.Random(seed); s.seed = seed; s.c = []; s.v = []; s.sg = r.choice((16, 16, 32)); s.k = 0; s.n = n or r.randint(4, 14)
        s.fence = r.random() < .5; s.dyn = r.random() < .5; s.restrict = r.random() < .3; s.small = r.random() < .6          # small: crowd accesses into 16 bytes
        s.idx = r.choice(('lid', 'x0')) if s.dyn else None
        for _ in range(s.n): s.step()
    def ty(s):
        t = s.r.choice(('uchar', 'char', 'ushort', 'short', 'uint', 'uint', 'int', 'ulong', 'ulong', 'long')); n = s.r.choice((1, 1, 1, 1, 2, 2, 4, 3)) if SZ[t] < 8 else s.r.choice((1, 1, 1, 2)); return t, n
    def place(s, t, n):                                                          # (text of a pointer to t, python function lane -> byte offset)
        z = SZ[t]; lim = 16 if s.small else 64; w = z * n
        if w > lim: lim = 64
        o = s.r.randrange(0, (lim - w) // z + 1) * z
        if s.dyn and s.r.random() < .4:                                          # offset which depends on the data: (a word & 3) * size
            m = s.r.choice((1, 3)); m = m if o + m * z + w <= 64 else 0; q = s.r.randrange(4)
            return '(%s %s *)(p + %d + (d%d & %du) * %du)' % (SP, t, o, q, m, z), (o, q, m, z)
        return '(%s %s *)(p + %d)' % (SP, t, o), (o, 0, 0, 0)
    def val(s, t, n):
        b = SZ[t] * 8; c = s.r.randrange(1 << min(b, 32)); L = [v for v in s.v]
        if L and s.r.random() < .75:
            v = s.r.choice(L); e = s.r.randrange(v[2]); op = s.r.choice('+^'); return '(%s)(%s%s %s %du)' % (t, v[0], ('.s%x' % e) if v[2] > 1 else '', op, c), ('v', v[0], e, op, c, 64 if SZ[v[1]] == 8 else 32)
        q = s.r.randrange(4); return '(%s)(d%d + %du)' % (t, q, c), ('d', q, 0, '+', c, 32)
    def step(s):
        t, n = s.ty()
        P, pl = s.place(t, n); u = t if t.startswith('u') else 'u' + t
        if s.r.random() < .5:
            name = 'v%d' % s.k; s.k += 1
            rd = '*%s' % P if n == 1 else 'vload%d(0, %s)' % (n, P)
            T = t + (str(n) if n > 1 else ''); s.c.append(('L', name, t, n, pl, '%s %s = %s;' % (T, name, rd))); s.v.append((name, t, n))
        else:
            e = [s.val(t, n) for _ in range(n)]; T = t + (str(n) if n > 1 else '')
            wr = '*%s = %s;' % (P, e[0][0]) if n == 1 else 'vstore%d((%s)(%s), 0, %s);' % (n, T, ', '.join(q[0] for q in e), P); s.c.append(('S', None, t, n, pl, wr, [q[1] for q in e]))
    def cl(s, name):
        q = 'restrict ' if s.restrict else ''
        if SP != 'global':
            return '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))\nkernel void %s(global const uint * %sa, global uint * %sr) {\n   uint lid = (uint)get_local_id(0); %s\n   uint d0 = a[lid + 512u], d1 = a[lid + 544u], d2 = a[lid + 576u], d3 = a[lid + 608u];\n   vstore16(vload16(lid, a), 0, (%s uint *)p);\n   %s\n   vstore16(vload16(0, (%s uint *)p), lid, r);\n}\n' % (s.sg, name, q, q, 'ulong buf[8]; uchar *p = (uchar *)buf;' if SP == 'private' else 'local ulong buf[256]; local uchar *p = (local uchar *)buf + lid * 64u;', SP, '\n   '.join(c[5] for c in s.c), SP)
        return '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))\nkernel void %s(global const uint * %sa, global uint * %sr) {\n   uint lid = (uint)get_local_id(0); global uchar *p = (global uchar *)r + lid * 64u;\n   uint d0 = a[lid + 512u], d1 = a[lid + 544u], d2 = a[lid + 576u], d3 = a[lid + 608u];\n   vstore16(vload16(lid, a), lid, r);\n%s   %s\n}\n' % (s.sg, name, q, q, '   mem_fence(CLK_GLOBAL_MEM_FENCE);\n' if s.fence else '', '\n   '.join(c[5] for c in s.c))
    def run(s, data):
        out = bytearray(2048); w = np.frombuffer(data, '<u4')
        for l in range(32):
            m = bytearray(data[l * 64:l * 64 + 64]); d = [int(w[512 + 32 * q + l]) for q in range(4)]; V = {}
            for c in s.c:
                t, n, (o, q, k, z) = c[2], c[3], c[4]; b = SZ[t]; at = o + (d[q] & k) * z
                if c[0] == 'L': V[c[1]] = [int.from_bytes(m[at + i * b:at + (i + 1) * b], 'little', signed=not t.startswith('u')) for i in range(n)]
                else:
                    for i, (kind, a1, e, op, cc, wd) in enumerate(c[6]):
                        x = V[a1][e] if kind == 'v' else d[a1]; x = (x + cc if op == '+' else (x & M(64)) ^ cc) & M(wd); m[at + i * b:at + (i + 1) * b] = (x & M(8 * b)).to_bytes(b, 'little')
            out[l * 64:l * 64 + 64] = m
        return bytes(out)
def batch(a):
    dev, ver, first, cnt = a; os.environ['IGC'] = ver; data = np.random.RandomState(first).bytes(4096); P = {'k%d' % k: G(k) for k in range(first, first + cnt)}; R = []
    def go(Q):
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
            K, err = fuzz.comp(dev, ''.join(P[n].cl(n) for n in Q), d, '')
            if K is None:
                if len(Q) == 1: R.append((Q[0], 'COMPILER ' + err[-120:].replace('\n', ' '))); return
                go(Q[:len(Q) // 2]); go(Q[len(Q) // 2:]); return
            o = fuzz.execute(dev, [(n, K[n], P[n].run(data)) for n in Q], data, d, ('-a',))
            for l in o.splitlines():
                w = l.split()
                if w and w[0] in P and not (len(w) > 1 and w[1] == 'ok'): R.append((w[0], ' '.join(w[1:])[:150]))
    go(list(P)); return R
if __name__ == '__main__':
    dev, first, cnt = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); ver = sys.argv[4] if len(sys.argv) > 4 else 'arch'
    with Pool(4) as p: X = [q for R in p.imap_unordered(batch, [(dev, ver, k, 25) for k in range(first, first + cnt, 25)]) for q in R]
    if os.environ.get('SEEDS'): print('SEEDS', ','.join(sorted(n[1:] for n, m in X)))
    T = {}
    for n, m in X: k = re.sub(r'[0-9a-fx]{2,}|\d+', '#', m)[:70]; T.setdefault(k.split(' first')[0][:60], []).append((n, m))
    print(dev, ver, cnt, 'kernels'); [print('  %4d %s | %s' % (len(v), k, v[0][0] + ' ' + v[0][1][:110])) for k, v in sorted(T.items(), key=lambda z: -len(z[1]))]
