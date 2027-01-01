#!/usr/bin/env python3
"""sort_finds.py FOLDER VERSION...: run every saved WRONG find (camp.py keeps them as .pkl) again with other compiler builds"""
import sys, os, pickle, glob, tempfile, re
from multiprocessing import Pool
def one(a):
    f, v = a; os.environ['IGC'] = v; import fuzz
    try:
        q, data, dev = pickle.load(open(f, 'rb'))
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d: r = fuzz.check(dev, {'k0': q}, data, d)
        return os.path.basename(f)[:-4], v, 'ok' if not r else re.sub(r'\s+', ' ', r[0][1])[:110]
    except Exception as e: return os.path.basename(f)[:-4], v, 'cannot run: %r' % e
if __name__ == '__main__':
    F = [f for f in sorted(glob.glob(sys.argv[1] + '/*.pkl')) if 'WRONG' in open(f[:-3] + 'txt', errors='replace').readline()]
    with Pool(4) as p: R = p.map(one, [(f, v) for f in F for v in sys.argv[2:]], chunksize=4)
    T = {}
    for n, v, r in R: T.setdefault(n, {})[v] = r
    for n in T: print(n, '|', open('%s/%s.txt' % (sys.argv[1], n), errors='replace').readline().strip()[3:90], '|', ' | '.join('%s: %s' % (v, T[n][v]) for v in sys.argv[2:]))
    for v in sys.argv[2:]: print('#', v, 'ok' , sum(T[n][v] == 'ok' for n in T), 'of', len(T))
