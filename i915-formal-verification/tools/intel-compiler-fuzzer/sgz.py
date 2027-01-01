#!/usr/bin/env python3
"""sgz.py VERSIONS DEVICES: every sub-group function, every type, in three places: plain, inside an if, inside a loop which lanes leave one by one.
Right answers follow the OpenCL rules: only lanes which are awake take part."""
import os, sys, tempfile, numpy as np, fuzz, re
from multiprocessing import Pool
B = {'char': 8, 'uchar': 8, 'short': 16, 'ushort': 16, 'int': 32, 'uint': 32, 'long': 64, 'ulong': 64}
OPS = ['add', 'min', 'max', 'mul', 'and', 'or', 'xor']
def sg(t): return not t.startswith('u')
def wrap(v, t): b = B[t]; v &= (1 << b) - 1; return v - (1 << b) if sg(t) and v >> (b - 1) else v
def ident(o, t): b = B[t]; return {'add': 0, 'mul': 1, 'or': 0, 'xor': 0, 'and': wrap(-1, t), 'min': (1 << (b - 1)) - 1 if sg(t) else (1 << b) - 1, 'max': -(1 << (b - 1)) if sg(t) else 0}[o]
def ap(o, a, b, t): return wrap({'add': a + b, 'mul': a * b, 'and': a & b, 'or': a | b, 'xor': a ^ b, 'min': min(a, b), 'max': max(a, b)}[o], t)
def red(o, L, t):
    r = ident(o, t)
    for x in L: r = ap(o, r, x, t)
    return r
# name, OpenCL text (x: value, y: index 0..7), function(values of awake lanes {lane: x}, {lane: y}, this lane, sg size) -> value
F = []
for o in OPS:
    k = 'non_uniform_'
    F.append(('reduce_' + o, 'sub_group_%sreduce_%s(x)' % (k, o), lambda X, Y, l, S, t, o=o: red(o, [X[i] for i in sorted(X)], t)))
    F.append(('scan_in_' + o, 'sub_group_%sscan_inclusive_%s(x)' % (k, o), lambda X, Y, l, S, t, o=o: red(o, [X[i] for i in sorted(X) if i <= l], t)))
    F.append(('scan_ex_' + o, 'sub_group_%sscan_exclusive_%s(x)' % (k, o), lambda X, Y, l, S, t, o=o: red(o, [X[i] for i in sorted(X) if i < l], t)))
    for c in (2, 4, 8, 16): F.append(('clust%d_%s' % (c, o), 'sub_group_clustered_reduce_%s(x, %du)' % (o, c), lambda X, Y, l, S, t, o=o, c=c: red(o, [X[i] for i in sorted(X) if i // c == l // c], t)))
F.append(('bcast_first', 'sub_group_broadcast_first(x)', lambda X, Y, l, S, t: X[min(X)]))
F.append(('all_equal', '(T)sub_group_non_uniform_all_equal((T)(x & (T)1))', lambda X, Y, l, S, t: int(len({X[i] & 1 for i in X}) == 1)))
F.append(('ballot_count', '(T)sub_group_ballot_bit_count(sub_group_ballot((int)(x & (T)1)))', lambda X, Y, l, S, t: sum(X[i] & 1 for i in X)))
F.append(('ballot_incl', '(T)sub_group_ballot_inclusive_scan(sub_group_ballot((int)(x & (T)1)))', lambda X, Y, l, S, t: sum(X[i] & 1 for i in X if i <= l)))
F.append(('ballot_excl', '(T)sub_group_ballot_exclusive_scan(sub_group_ballot((int)(x & (T)1)))', lambda X, Y, l, S, t: sum(X[i] & 1 for i in X if i < l)))
F.append(('elect', '(T)(sub_group_elect() ? 5 : 9)', lambda X, Y, l, S, t: 5 if l == min(X) else 9))
WHERE = ('plain', 'if', 'loop', 'ifelse')
HEAD = '#pragma OPENCL EXTENSION cl_khr_subgroups : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_non_uniform_arithmetic : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_clustered_reduce : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_ballot : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_non_uniform_vote : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_extended_types : enable\n'
def make(t, S, data):
    b = B[t]; g = lambda k: wrap(int.from_bytes(data[k * b // 8:(k + 1) * b // 8], 'little'), t); X = [g(k) for k in range(32)]; W = np.frombuffer(data, '<u4')[512:544]; K = []
    for n, e, f in F:
        if 'clust16' in n and S < 16: continue
        for w in WHERE:
            q = e.replace('T)', t + ')').replace('(T', '(' + t); nm = '%s_%s_%s' % (n, w, t)
            body = {'plain': 'r[i] = %s;' % q, 'if': 'if (c & 1u) x = %s; r[i] = x;' % q, 'loop': 'uint n = c & 3u; for (uint k = 0; k <= n; k++) x = %s; r[i] = x;' % q,
                    'ifelse': 'if (c & 2u) x = %s; else x = (%s)(x + (%s)3); r[i] = x;' % (q, t, t)}[w]
            src = '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const %s *a, global %s *r) { uint i = get_local_id(0); %s x = a[i]; uint c = ((global const uint *)a)[i + 512]; %s }\n' % (S, nm, t, t, t, body)
            R = [0] * 32
            for s in range(32 // S):
                cur = {l: X[s * S + l] for l in range(S)}; c = {l: int(W[s * S + l]) for l in range(S)}
                if w == 'plain': on = [list(cur)]
                elif w == 'if': on = [[l for l in cur if c[l] & 1]]
                elif w == 'ifelse': on = [[l for l in cur if c[l] & 2]]
                else: on = [[l for l in cur if (c[l] & 3) >= k] for k in range(4)]
                old = dict(cur)
                for A in on:
                    if A: V = {l: cur[l] for l in A}; new = {l: wrap(f(V, None, l, S, t), t) for l in A}; cur.update(new)
                if w == 'ifelse':
                    for l in cur:
                        if not c[l] & 2: cur[l] = wrap(old[l] + 3, t)
                for l in cur: R[s * S + l] = cur[l]
            out = bytearray([0xee]) * 2048
            for i in range(32): out[i * b // 8:(i + 1) * b // 8] = (R[i] & (1 << b) - 1).to_bytes(b // 8, 'little')
            K.append((nm, src, bytes(out), n, w))
    return K
def part(a):
    v, dev, S, t, k, m = a; os.environ['IGC'] = v; data = np.random.RandomState(21).bytes(4096); K = make(t, S, data)[k::m]; R = {}
    def go(Q):
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
            C, err = fuzz.comp(dev, HEAD + ''.join(q[1] for q in Q), d, '-cl-std=CL3.0')
            if C is None:
                if len(Q) == 1: R[Q[0][3], Q[0][4]] = 'no build'; return
                go(Q[:len(Q) // 2]); go(Q[len(Q) // 2:]); return
            o = fuzz.execute(dev, [(q[0], C[q[0]], q[2]) for q in Q], data, d, ('-a',)); D = {}
            for l in o.splitlines():
                w = l.split()
                if w: D[w[0]] = 'ok' if len(w) > 1 and w[1] == 'ok' else 'WRONG' if 'WRONG' in l else 'model'
            for q in Q: R[q[3], q[4]] = D.get(q[0], '?')
    go(K); return a, R
if __name__ == '__main__':
    V, D = sys.argv[1].split(','), sys.argv[2].split(','); TY = sys.argv[3].split(',') if len(sys.argv) > 3 else ['uint', 'long']; SG = [int(q) for q in os.environ.get('SG', '16').split(',')]; m = 4
    with Pool(4) as p: X = p.map(part, [(v, d, s, t, k, m) for v in V for d in D for s in SG for t in TY for k in range(m)], chunksize=1)
    T = {}; cols = ['%s/%s/%d' % (v, d, s) for v in V for d in D for s in SG]; n = {}
    for (v, d, s, t, k, _), R in X:
        for (f, w), r in R.items(): T.setdefault((t, f, w), {})['%s/%s/%d' % (v, d, s)] = r; n['%s/%s/%d' % (v, d, s), r] = n.get(('%s/%s/%d' % (v, d, s), r), 0) + 1
    print('%-7s %-16s %-7s %s' % ('type', 'function', 'where', ' '.join('%-12s' % c for c in cols)))
    for (t, f, w), r in T.items():
        if 'WRONG' in r.values(): print('%-7s %-16s %-7s %s' % (t, f, w, ' '.join('%-12s' % r.get(c, '?') for c in cols)))
    for c in cols: print('#', c, {q[1]: x for q, x in n.items() if q[0] == c})
