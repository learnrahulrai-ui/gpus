#!/usr/bin/env python3
"""fuzz.py DEVICE FIRST COUNT [-n per file] [-o compiler options] [-z] : random kernels through Intel's compiler into the model"""
import argparse, os, struct, subprocess, sys, tempfile, re, time
import numpy as np, gen, zebin
D = os.path.dirname(os.path.abspath(__file__)); PLAT = {'bmg': 'bmg', 'lnl': 'lnl', 'ptl': 'ptl', 'dg2': 'dg2', 'mtl-u': 'mtl'}
def comp(dev, src, d, opts='', internal=''):
    f = d + '/k.cl'; open(f, 'w').write(src); c = [D + '/ocl.sh', dev, f, d + '/o', '-options', '-cl-std=CL3.0 -w ' + ('-cl-intel-greater-than-4GB-buffer-required ' if dev in ('dg2', 'mtl-u') else '') + opts] + (['-internal_options', internal] if internal else [])
    for x in os.listdir(d + '/o') if os.path.isdir(d + '/o') else []: os.unlink(d + '/o/' + x)
    try: p = subprocess.run(c, capture_output=True, text=True, timeout=120)
    except subprocess.TimeoutExpired: return None, 'TIMEOUT'
    b = [x for x in os.listdir(d + '/o') if x.endswith('.bin')] if os.path.isdir(d + '/o') else []
    if not b: return None, p.stdout + p.stderr + ' rc %d' % p.returncode
    return zebin.kernels(open(d + '/o/' + b[0], 'rb').read()), ''
def job(items, data):                                                          # items: name, kernel, expected
    B = lambda x: struct.pack('<I', len(x)) + x; r = [struct.pack('<I', len(items))]
    for name, k, want in items:
        end = max([int(a['offset']) + int(a['size']) for a in k['args']] + [0]); ct = bytearray((end + 63) // 32 * 32 + 64); ptr = iter((0x100000000, 0x300000000)); bad = ''
        for a in k['args']:
            t, o, z = a['arg_type'], int(a['offset']), int(a['size'])
            if t == 'arg_bypointer' and z: ct[o:o + 8] = struct.pack('<Q', (0x100000000, 0x300000000)[int(a['arg_index'])])
            elif t == 'buffer_address': ct[o:o + 8] = struct.pack('<Q', (0x100000000, 0x300000000)[int(a['arg_index'])])
            elif t in ('local_size', 'enqueued_local_size'): ct[o:o + 12] = struct.pack('<III', 32, 1, 1)
            elif t == 'group_count': ct[o:o + 12] = struct.pack('<III', 1, 1, 1)
            elif t in ('global_id_offset', 'arg_bypointer'): pass
            elif t == 'private_base_stateless': ct[o:o + 8] = struct.pack('<Q', 0x500000000)
            else: bad = t
        if bad: print(name, 'unknown argument', bad)
        inl = k['inline'] or 0; rem = max(0, (end - inl + 31) // 32 * 32) if end > inl else 0; ind = bytes(ct[inl:inl + rem])
        for t in range(32 // k['simd']): ind += b''.join(struct.pack('<H', t * k['simd'] + i) for i in range(k['simd'])).ljust(int(k['pt'][0]['size']) if k['pt'] else 64, b'\0')
        r += [B(name.encode()), struct.pack('<II', k['simd'], k['grf']), B(k['code']), B(bytes(ct[:inl])), B(ind + bytes(64)), B(data), B(bytes([0xee]) * len(want)), B(want)]
    return b''.join(r)
def execute(dev, items, data, d, extra=()):
    open(d + '/job', 'wb').write(job(items, data)); p = subprocess.run([D + '/bin/clrun', '-p', PLAT[dev], *extra, d + '/job'], capture_output=True, text=True, timeout=600); return p.stdout + p.stderr
def check(dev, progs, data, d, opts='', internal='', extra=()):                # progs: name -> Prog.  returns list of (name, message)
    src = gen.HEAD + ''.join(p.cl(n) for n, p in progs.items()); K, err = comp(dev, src, d, opts, internal)
    if K is None:
        if len(progs) == 1: return [(next(iter(progs)), 'COMPILER ' + ' '.join(err.split())[-300:])]
        l = list(progs.items()); h = len(l) // 2; return check(dev, dict(l[:h]), data, d, opts, internal, extra) + check(dev, dict(l[h:]), data, d, opts, internal, extra)
    out = execute(dev, [(n, K[n], p.expect(data)) for n, p in progs.items()], data, d, extra); r = [(l.split()[0], l[len(l.split()[0]) + 1:]) for l in out.splitlines() if re.match(r'k\d+ ', l) and not l.endswith(' ok')]
    if 'RESULT' not in out: r.append(('run', out[-300:]))
    return r
if __name__ == '__main__':
    A = argparse.ArgumentParser(); A.add_argument('dev'); A.add_argument('first', type=int); A.add_argument('count', type=int); A.add_argument('-n', type=int, default=100); A.add_argument('-o', default=''); A.add_argument('-i', default=''); A.add_argument('-z', action='store_true'); A.add_argument('--nosub', action='store_true'); A.add_argument('--small', action='store_true'); A.add_argument('--skip', default=''); A.add_argument('-t', type=float, default=1e9); o = A.parse_args()
    t0 = time.time(); bad = done = 0
    with tempfile.TemporaryDirectory(dir=D) as d:
        for s in range(o.first, o.first + o.count, o.n):
            if time.time() - t0 > o.t: break
            data = np.random.RandomState(s).bytes(4096); P = {'k%d' % k: gen.program(k, nosub=o.nosub, small=o.small, skip=[k for k in o.skip.split(',') if k]) for k in range(s, min(s + o.n, o.first + o.count))}
            for n, m in check(o.dev, P, data, d, o.o, o.i, ('-z',) if o.z else ()): bad += 1; print(n, 'batch', s, m[:230], flush=True)
            done += len(P)
    print('TOTAL', o.dev, 'kernels', done, 'problems', bad, 'seconds %.0f' % (time.time() - t0))
