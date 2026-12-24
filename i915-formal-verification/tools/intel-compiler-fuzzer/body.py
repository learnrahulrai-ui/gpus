"""body.py: hand written kernels with a python function for the right answer.  case: name, element type, statements using x (value), y (another value), i, r (output uint), func(x, y) -> value stored for item i"""
import os, sys, tempfile, numpy as np, gen, fuzz
BITS = {'uchar': 8, 'ushort': 16, 'uint': 32, 'ulong': 64}
def table(cases, versions=('ppa', 'arch', 'conda', 'deb240'), devs=('bmg', 'ptl'), sgs=(16, 32), opts='', wide=22):
    print('%-*s' % (wide, 'case'), ' '.join('%-14s' % ('%s/%s/%d' % (v, d, s)) for v in versions for d in devs for s in sgs)); R = {}
    for v in versions:
        os.environ['IGC'] = v
        for dev in devs:
            for sg in sgs:
                data = bytearray(np.random.RandomState(11).bytes(4096)); src = gen.HEAD; items = []; exp = {}
                for n, t, body, f in cases:
                    b = BITS[t]; g = lambda k: int.from_bytes(data[k * b // 8:(k + 1) * b // 8], 'little')
                    src += '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const %s *a, global %s *r) { uint i = get_local_id(0); %s x = a[i], y = a[i + 32]; %s r[i] = x; }\n' % (sg, n, t, t, t, body)
                    w = bytearray([0xee]) * 2048
                    for i in range(32):
                        z = f(g(i), g(i + 32)); z = z if isinstance(z, tuple) else (z,)
                        w[i * b // 8:(i + 1) * b // 8] = (z[0] & (1 << b) - 1).to_bytes(b // 8, 'little')
                        for q, e in enumerate(z[1:], 1):
                            if e is not None: w[(q * 64 + i) * b // 8:(q * 64 + i + 1) * b // 8] = (e & (1 << b) - 1).to_bytes(b // 8, 'little')
                    exp[n] = bytes(w)
                with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
                    K, err = fuzz.comp(dev, src, d, opts)
                    if K is None: print('BUILD FAILED', v, dev, err[-300:]); continue
                    o = fuzz.execute(dev, [(n, K[n], exp[n]) for n in exp], bytes(data), d, ('-a',))
                for l in o.splitlines():
                    q = l.split()
                    if q and q[0] in exp: R[q[0], v, dev, sg] = 'right' if q[1] == 'ok' else 'WRONG' if 'WRONG' in l else ' '.join(q[2:])[:14]
    for c in cases: print('%-*s' % (wide, c[0]), ' '.join('%-14s' % R.get((c[0], v, d, s), '?') for v in versions for d in devs for s in sgs))
    return R
