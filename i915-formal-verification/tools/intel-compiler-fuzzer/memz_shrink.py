import sys, os; os.environ['SPACE'] = 'private'
import memz_versions, copy, re, memz, fuzz, tempfile, numpy as np
from multiprocessing import Pool
def bad(p, seed, dev, ver):
    os.environ['IGC'] = ver; data = np.random.RandomState(seed).bytes(4096); n = 'k%d' % seed
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, p.cl(n), d, '')
        return K is not None and ' ok' not in fuzz.execute(dev, [(n, K[n], p.run(data))], data, d, ('-a',)).split('\n')[0][:16]
def shrink(a):
    seed, dev, ver = a; p = memz.G(seed)
    if not bad(p, seed, dev, ver): return seed, None
    ch = True
    while ch:
        ch = False
        for i in range(len(p.c)):
            c = p.c[i]; t = copy.copy(p); t.c = p.c[:i] + p.c[i + 1:]
            if c[0] == 'L' and any(re.search(r'\b%s\b' % c[1], z[5]) for z in t.c): continue
            if bad(t, seed, dev, ver): p = t; ch = True; break
        if p.restrict:
            t = copy.copy(p); t.restrict = False
            if bad(t, seed, dev, ver): p = t; ch = True
        if p.sg == 32:
            t = copy.copy(p); t.sg = 16
            if bad(t, seed, dev, ver): p = t; ch = True
    return seed, p.cl('k%d' % seed)
if __name__ == '__main__':
    S = [int(q) for q in sys.argv[1].split(',')]
    with Pool(4) as p:
        if len(sys.argv) > 4: print('master f690610:', p.map(memz_versions.one, [(s, 'mine', 'bmg') for s in S])); 
        for s, t in p.imap(shrink, [(s, sys.argv[2], sys.argv[3]) for s in S]): print('=====', s); print('\n'.join(l for l in (t or 'ok').split('\n') if l.startswith('   ')))
