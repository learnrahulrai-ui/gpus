#!/usr/bin/env python3
"""Looks for wrong results of a GPU compiler. Each random program is also calculated here, without the GPU (gen.py).

  python hunt.py                 10 minutes on the NVIDIA chip
  python hunt.py -m 60           60 minutes
  python hunt.py -p Portable     another OpenCL platform, part of its name

It changes nothing on the computer. Results: folder results/, and the last lines of the screen."""
import argparse, os, sys, time
os.environ.setdefault('CUDA_CACHE_DISABLE', '1'); os.environ.setdefault('POCL_KERNEL_CACHE', '0'); os.environ.setdefault('PYOPENCL_NO_CACHE', '1')
import warnings; warnings.filterwarnings('ignore')
import numpy as np, pyopencl as cl, gen, steps
A = argparse.ArgumentParser(); A.add_argument('-p', default='NVIDIA'); A.add_argument('-m', type=float, default=10); A.add_argument('-s', type=int, default=int(time.time()) % 10**7 * 100); A.add_argument('-n', type=int, default=30); A.add_argument('--max', type=int, default=8); A.add_argument('--skip', default=''); o = A.parse_args()
P = [p for p in cl.get_platforms() if o.p.lower() in p.name.lower()]
if not P: sys.exit('STOP: no OpenCL platform with %r in its name. I see: %s' % (o.p, [p.name for p in cl.get_platforms()]))
dev = P[0].get_devices()[0]; ctx = cl.Context([dev]); q = cl.CommandQueue(ctx); mf = cl.mem_flags; OUT = 256 * 40
SKIP = ['bfe', 'bfi', 'bit_reverse', 'dot'] + [x for x in o.skip.split(',') if x]; STD = '-cl-std=CL3.0 -w '; os.makedirs('results', exist_ok=True)
def text(progs): return ''.join(p.cl(n).replace(' __attribute__((intel_reqd_sub_group_size(%d)))' % p.sg, '') for n, p in progs.items())
def build(src, opt):
    try: return cl.Program(ctx, src).build(STD + opt), ''
    except Exception as e: return None, ' '.join(str(e).split())[:400]
def one(prg, n, buf):
    r = cl.Buffer(ctx, mf.READ_WRITE | mf.COPY_HOST_PTR, hostbuf=np.full(OUT, 0xee, np.uint8)); k = cl.Kernel(prg, n); k.set_args(buf, r); cl.enqueue_nd_range_kernel(q, k, (32,), (32,)); h = np.empty(OUT, np.uint8); cl.enqueue_copy(q, h, r); q.finish(); return h.tobytes()
def check(progs, data, opt=''):
    """returns name -> (got, want) for each program with a wrong result; None as got: it does not build"""
    prg, err = build(text(progs), opt)
    if prg is None:
        if len(progs) == 1: return {n: (None, err) for n in progs}
        l = list(progs.items()); h = len(l) // 2; return {**check(dict(l[:h]), data, opt), **check(dict(l[h:]), data, opt)}
    buf = cl.Buffer(ctx, mf.READ_ONLY | mf.COPY_HOST_PTR, hostbuf=np.frombuffer(data, np.uint8)); bad = {}
    for n, p in progs.items():
        got = one(prg, n, buf); want = p.expect(data)
        if got != want: bad[n] = (got, want)
    return bad
def shrink(p, data, until):
    size = lambda z: len(z.cl())
    while time.time() < until:
        c = sorted(steps.steps(p), key=size); best = None
        for a in range(0, len(c), 40):
            if time.time() > until: break
            Q = {'k%d' % (a + i): z for i, z in enumerate(c[a:a + 40])}; b = [n for n, (g, w) in check(Q, data).items() if g is not None]
            if b: best = min((Q[n] for n in b), key=size); break
        if best is None or size(best) >= size(p): break
        p = best
    return p
def first(got, want):
    i = next(k for k in range(OUT) if got[k] != want[k]); s = i // 256; return 'result slot %d, byte %d: GPU %s, right %s' % (s, i % 256, got[i // 8 * 8:i // 8 * 8 + 8].hex(), want[i // 8 * 8:i // 8 * 8 + 8].hex())
print('chip: %s | driver: %s | %s' % (dev.name.strip(), dev.driver_version, dev.opencl_c_version), flush=True)
t0 = time.time(); seed = o.s; done = nobuild = 0; finds = []
if check({'k0': gen.program(1, nosub=True, skip=SKIP)}, bytes(4096)).get('k0', (b'',))[0] is None:
    STD = '-w '; SKIP.append('ctz')
while time.time() - t0 < 60 * o.m and len(finds) < o.max:
    data = np.random.RandomState(seed % 2**32).bytes(4096); B = {'k%d' % s: gen.program(s, nosub=True, skip=SKIP, small=s % 3 == 0) for s in range(seed, seed + o.n)}
    for n, (got, want) in check(B, data).items():
        if len(finds) >= o.max: break
        if got is None:
            nobuild += 1; open('results/does-not-build-%s.txt' % n, 'w').write(want + '\n\n' + text({n: B[n]})); continue
        p = B[n]; again = check({n: p}, data); plain = check({n: p}, data, '-cl-opt-disable')
        kind = 'wrong each time' if again.get(n, (0,))[0] == got else 'wrong, but other result when run alone'; kind += ', RIGHT without optimization' if n not in plain else ', also wrong without optimization'
        print('%5.0f s  FOUND %s: %s. Making it smaller ...' % (time.time() - t0, n, kind), flush=True); z = shrink(p, data, time.time() + 90) if n in again else p; r = check({n: z}, data).get(n); pl = check({n: z}, data, '-cl-opt-disable')
        finds.append((n, kind, len(z.cl()))); open('results/wrong-%s.txt' % n, 'w').write('chip: %s, driver %s\nseed %s, data seed %d\n%s\nsmall version: %s, %s\n\n%s\n\n==== as it was found\n\n%s' % (dev.name, dev.driver_version, n, seed, kind, first(*r) if r and r[0] else 'not wrong any more', 'RIGHT without optimization' if n not in pl else 'also wrong without optimization', z.cl('k'), p.cl('k')))
        print(z.cl('k').replace(' __attribute__((intel_reqd_sub_group_size(%d)))' % z.sg, ''), flush=True)
    done += o.n; seed += o.n
    if done % (o.n * 20) == 0: print('%5.0f s  %d programs, %d wrong, %d do not build' % (time.time() - t0, done, len(finds), nobuild), flush=True)
print('\nRESULT: chip %s, driver %s: %d programs, %d wrong, %d do not build, %.0f seconds' % (dev.name.strip(), dev.driver_version, done, len(finds), nobuild, time.time() - t0))
for f in finds: print('  %s: %s, small version has %d letters, see results/wrong-%s.txt' % (f[0], f[1], f[2], f[0]))
