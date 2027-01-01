"""which seeds fail when compiled alone, in which versions"""
import sys, os; os.environ['SPACE'] = 'private'
import memz, fuzz, tempfile, numpy as np
from multiprocessing import Pool
def one(a):
    seed, ver, dev = a; os.environ['IGC'] = ver; data = np.random.RandomState(seed).bytes(4096); p = memz.G(seed); n = 'k%d' % seed
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, p.cl(n), d, '')
        if K is None: return seed, 'COMPILER'
        o = fuzz.execute(dev, [(n, K[n], p.run(data))], data, d, ('-a',)).split('\n')[0]; return seed, 'ok' if ' ok' in o[:16] else 'WRONG' if 'WRONG' in o else 'garbage address' if 'outside of any' in o or 'scratch out' in o else 'bad register' if 'GRF' in o else o[8:40]
if __name__ == '__main__':
    first, cnt = int(sys.argv[1]), int(sys.argv[2])
    for ver in sys.argv[3].split(','):
        for dev in sys.argv[4].split(','):
            with Pool(4) as p: R = p.map(one, [(s, ver, dev) for s in range(first, first + cnt)], chunksize=8)
            T = {}; [T.setdefault(r, []).append(s) for s, r in R]; print(ver, dev, {k: len(v) for k, v in T.items()}, 'first:', {k: v[:6] for k, v in T.items() if k != 'ok'})
