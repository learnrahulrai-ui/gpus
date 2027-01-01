#!/usr/bin/env python3
"""camp.py DEVICE FIRST COUNT TAG [-z] [-o options]: random kernels, every failure is shrunk and kept in camp/TAG-SEED.txt"""
import pickle, sys, os, argparse, tempfile, time, numpy as np, gen, fuzz, shrink, re
A = argparse.ArgumentParser(); A.add_argument('dev'); A.add_argument('first', type=int); A.add_argument('count', type=int); A.add_argument('tag'); A.add_argument('-z', action='store_true'); A.add_argument('-o', default=''); A.add_argument('-i', default=''); A.add_argument('--nosub', action='store_true'); A.add_argument('--small', action='store_true'); A.add_argument('--skip', default=''); A.add_argument('-t', type=float, default=1e9); A.add_argument('--no-shrink', action='store_true'); o = A.parse_args()
os.makedirs('camp', exist_ok=True); t0 = time.time(); x = ('-z',) if o.z else (); done = bad = 0
with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
    for s in range(o.first, o.first + o.count, 100):
        if time.time() - t0 > o.t: break
        data = np.random.RandomState(s).bytes(4096); P = {'k%d' % k: gen.program(k, nosub=o.nosub, small=o.small, skip=[k for k in o.skip.split(',') if k]) for k in range(s, min(s + 100, o.first + o.count))}; done += len(P)
        for n, m in fuzz.check(o.dev, P, data, d, o.o, o.i, x):
            bad += 1; kind = next((k for k in ('WRONG', 'HAZARD', 'COMPILER', 'MODEL') if k in m), 'odd'); f = 'camp/%s-%s.txt' % (o.tag, n[1:]); q = P.get(n)
            if q is None: print(n, m); continue
            if not o.no_shrink and kind != 'MODEL':
                try: q = shrink.shrink(o.dev, q, data, kind, d, o.o, o.i, x, limit=40); r = fuzz.check(o.dev, {'k0': q}, data, d, o.o, o.i, x); m = r[0][1] if r else 'gone?'
                except Exception as e: m += ' SHRINK %r' % e
            pickle.dump((q, data, o.dev), open(f[:-3] + 'pkl', 'wb'))
            open(f, 'w').write('// %s %s seed %s batch %d: %s\n%s' % (o.dev, kind, n[1:], s, m[:300], q.cl('k')))
print('DONE', o.tag, 'kernels', done, 'problems', bad, 'seconds %.0f' % (time.time() - t0))
