#!/usr/bin/env python3
"""shrink.py DEVICE SEED [BATCH] [-k KIND]: make a failing kernel as small as possible. KIND: WRONG (default), COMPILER, HAZARD"""
import sys, copy, tempfile, numpy as np, gen, fuzz, argparse, os
from gen import E, St, T
def exprs(p):                                                                  # every place which holds an expression: (container, key)
    o = []
    def ex(c, k):
        o.append((c, k))
        for i in range(len(c[k].a)) if isinstance(c, (list, tuple)) else range(len(getattr(c, k).a)): ex((c[k] if isinstance(c, (list, tuple)) else getattr(c, k)).a, i)
    def st(l):
        for s in l:
            if s.k == 'aset': s.e = list(s.e); ex(s.e, 0); ex(s.e, 1)
            elif s.e is not None: ex(s, 'e')
            for z in s.b: st(z)
    st(p.body)
    for i, d in enumerate(p.decl): p.decl[i] = d = list(d); ex(d, 2)
    return o
def lists(p):
    o = []
    def st(l):
        o.append(l)
        for s in l:
            for z in s.b: st(z)
    st(p.body); return o
def strip(l): return [s for s in l if s.k not in ('break', 'cont')]
def used(p):
    u = set()
    def ex(e):
        if e.op == 'v': u.add(e.x)
        if e.op == 'arr': u.add(e.x[0])
        for a in e.a: ex(a)
    def st(l):
        for s in l:
            if s.k == 'set': u.add(s.x)
            if s.k == 'aset': u.add(s.x[0]); ex(s.e[0]); ex(s.e[1])
            elif s.e is not None: ex(s.e)
            for z in s.b: st(z)
    st(p.body); return u
def get(c, k): return c[k] if isinstance(c, list) else getattr(c, k)
def put(c, k, v):
    if isinstance(c, list): c[k] = v
    else: setattr(c, k, v)
def steps(p):
    r = []
    def new(): return copy.deepcopy(p)
    for li, l in enumerate(lists(p)):
        if len(l) > 3:
            for a in range(0, len(l), max(1, len(l) // 2)): q = new(); del lists(q)[li][a:a + max(1, len(l) // 2)]; r.append(q)
        for i, s in enumerate(l):
            q = new(); del lists(q)[li][i]; r.append(q)
            for j in range(len(s.b)): q = new(); b = s.b[j]; b = strip(copy.deepcopy(b)) if s.k == 'for' else copy.deepcopy(b); lists(q)[li][i:i + 1] = b; r.append(q)
            if s.k == 'if' and s.b[1]: q = new(); lists(q)[li][i].b[1][:] = []; r.append(q)
            if s.k == 'switch' and len(s.b) > 1:
                for j in range(len(s.b)): q = new(); z = lists(q)[li][i]; m, cs, fl = z.x; z.x = (m, cs[:j] + cs[j + 1:], fl[:j] + fl[j + 1:]); del z.b[j]; r.append(q)
    n = len(exprs(p))
    for i in range(n):
        e = get(*exprs(p)[i]); c = []
        if e.op == 'c':
            for k in (0, 1): c += [E('c', e.t, (), k)] if e.x not in (0, 1) else []
        else:
            c += [E('c', e.t, (), 0), E('c', e.t, (), 1)]
            for a in e.a: c.append(a if a.t is e.t else E('cast', e.t, [a]) if e.t is not gen.B and a.t is not gen.B else None)
            for a in e.a:
                for b in a.a: c.append(b if b.t is e.t else None)
            if e.op not in ('v', 'loadl') and e.t is not gen.B: c.append(E('loadl', e.t, (), 0))
        for z in c:
            if z is not None: q = new(); put(*exprs(q)[i], copy.deepcopy(z)); r.append(q)
    u = used(p)
    for i, d in enumerate(p.decl):
        if d[0] not in u: q = new(); del q.decl[i]; r.append(q)
    for i, d in enumerate(p.arrs):
        if d[0] not in u: q = new(); del q.arrs[i]; r.append(q)
    if p.sg == 32: q = new(); q.sg = 16; r.append(q)
    return [q for q in r if legal(q) and used(q) <= {d[0] for d in q.decl} | {a[0] for a in q.arrs} | loops(q)]
def legal(p):
    bad = [False]
    def ex(e, u):
        if e.op in ('sgb', 'sgs', 'sgx') and not u: bad[0] = True
        for i, a in enumerate(e.a): ex(a, u and not (e.op in ('?', '&&', '||') and i))
    def st(l, u):
        for s in l:
            if s.k == 'aset': ex(s.e[0], u); ex(s.e[1], u)
            elif s.e is not None: ex(s.e, u and s.k != 'for')
            for z in s.b: st(z, False)
    st(p.body, True); return not bad[0]
def loops(p):
    o = set()
    def st(l):
        for s in l:
            if s.k == 'for': o.add(s.x)
            for z in s.b: st(z)
    st(p.body); return o
def shrink(dev, p, data, kind, d, opts='', internal='', extra=(), say=print, limit=60):
    size = lambda q: len(q.cl())
    for turn in range(limit):
        c = sorted(steps(p), key=size); best = None
        for a in range(0, len(c), 60):
            P = {'k%d' % (a + i): q for i, q in enumerate(c[a:a + 60])}; bad = [n for n, m in fuzz.check(dev, P, data, d, opts, internal, extra) if kind in m]
            if bad: best = min((P[n] for n in bad if n in P), key=size); break
        if best is None or size(best) >= size(p): break
        p = best
    return p
if __name__ == '__main__':
    A = argparse.ArgumentParser(); A.add_argument('dev'); A.add_argument('seed', type=int); A.add_argument('batch', type=int, nargs='?'); A.add_argument('-k', default='WRONG'); A.add_argument('-o', default=''); A.add_argument('-i', default=''); A.add_argument('-z', action='store_true'); A.add_argument('--nosub', action='store_true'); A.add_argument('--small', action='store_true'); A.add_argument('--skip', default=''); o = A.parse_args()
    data = np.random.RandomState(o.batch if o.batch is not None else o.seed).bytes(4096); p = gen.program(o.seed, nosub=o.nosub, small=o.small, skip=[k for k in o.skip.split(',') if k]); x = ('-z',) if o.z else ()
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        r = fuzz.check(o.dev, {'k0': p}, data, d, o.o, o.i, x)
        if not r or o.k not in r[0][1]: print('does not fail alone:', r); sys.exit(1)
        p = shrink(o.dev, p, data, o.k, d, o.o, o.i, x); r = fuzz.check(o.dev, {'k0': p}, data, d, o.o, o.i, x); print('// seed', o.seed, r[0][1][:300]); print(p.cl('k'))
