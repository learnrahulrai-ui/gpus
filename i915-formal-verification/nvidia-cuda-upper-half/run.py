#!/usr/bin/env python3
"""Wrong numbers from NVIDIA's CUDA compiler: proof on a real chip, about 10 seconds. Changes nothing on the computer.

  python3 run.py        needs only NVIDIA's driver and numpy, no CUDA toolkit

Part 1: proof.cu, built by your driver. If you have a toolkit, you can add its own build for your chip:
          nvcc -cubin -arch=sm_75 proof.cu -o proof.cubin;  ptxas -arch=sm_75 matrix.ptx -o matrix.cubin
Part 2: 371 very small programs, to see how far this fault goes. Output: screen and cuda.txt"""
import ctypes as C, os, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); log = open(os.path.join(here, 'cuda.txt'), 'w')
def say(*a): print(*a, flush=True); print(*a, file=log, flush=True)

def right(title, lo, hi):
    """right answer for one matrix program; lo, hi: the two 32 bit halves of the 8 bytes which it may load"""
    _, t, use = title.split('|'); m32 = 0xffffffff
    if ' or ' in t: a, b = t.split(' or '); t = b if hi >> 31 else a
    c64 = lo | hi << 32; bits = {'u8': 8, 's8': 8, 'u16': 16, 's16': 16, 'u32': 32, 'u64': 64}[t]; v = c64 & ((1 << bits) - 1)
    if t[0] == 's' and v >> (bits - 1): v -= 1 << bits
    if use.startswith('64: '):
        v &= (1 << 64) - 1
        return {'upper 32': v >> 32, 'lower 32': v & m32, 'shr 32': v >> 32, 'piece 1 of 4': v >> 16 & 65535, 'piece 2 of 4': v >> 32 & 65535, 'piece 3 of 4': v >> 48}[use[4:]]
    v &= m32; L, H = v & 65535, v >> 16; sx = lambda x: (x - 65536 if x >> 15 else x) & m32
    return {'upper half': H, 'lower half': L, 'upper half, signed': sx(H), 'upper half != 0': int(H != 0), 'byte 2 of upper half': H & 255, 'byte 3 of upper half': H >> 8, 'byte 1 of lower half': L >> 8, 'bfe 16,16': H, 'bfe 16,8': H & 255, 'bfe 24,8': v >> 24,
            'bfe 8,8': v >> 8 & 255, 'bfe 8,16': v >> 8 & 65535, 'bfe 12,8': v >> 12 & 255, 'shr 16': H, 'shr 24': v >> 24, 'shr 16, u8': H & 255, 'shr 8, u8': v >> 8 & 255, 'shr 16, cvt u16': H, 'sar 16': sx(H), 'sum of halves': L + H, 'halves swapped': H | L << 16,
            'prmt upper': H, 'bytes reversed': int.from_bytes(v.to_bytes(4, 'little'), 'big')}[use]

class Cuda:
    def __init__(s):
        try: s.l = C.CDLL('libcuda.so.1')
        except OSError as e: sys.exit('STOP: %s' % e)
        s.ck(s.l.cuInit(0), 'cuInit'); d = C.c_int(); s.ck(s.l.cuDeviceGet(C.byref(d), 0), 'cuDeviceGet'); n = C.create_string_buffer(100); s.l.cuDeviceGetName(n, 100, d); v = C.c_int(); s.l.cuDriverGetVersion(C.byref(v)); a, b = C.c_int(), C.c_int(); s.l.cuDeviceGetAttribute(C.byref(a), 75, d); s.l.cuDeviceGetAttribute(C.byref(b), 76, d)
        s.name, s.arch, s.ver = n.value.decode(), '%d%d' % (a.value, b.value), '%d.%d' % (v.value // 1000, v.value % 1000 // 10); s.ctx = C.c_void_p(); s.ck(s.l.cuCtxCreate_v2(C.byref(s.ctx), 0, d), 'cuCtxCreate')
    def ck(s, r, what):
        if r:
            p = C.c_char_p(); s.l.cuGetErrorName(r, C.byref(p)); raise RuntimeError('%s: %s' % (what, p.value.decode() if p.value else r))
    def module(s, image, opt=None):
        err = C.create_string_buffer(4000); ids = [5, 6]; val = [C.cast(err, C.c_void_p), C.c_void_p(4000)]
        if opt is not None: ids.append(7); val.append(C.c_void_p(opt))
        m = C.c_void_p(); r = s.l.cuModuleLoadDataEx(C.byref(m), C.c_char_p(image + b'\0'), C.c_uint(len(ids)), (C.c_int * len(ids))(*ids), (C.c_void_p * len(ids))(*[v.value for v in val]))
        if r: say(err.value.decode(errors='replace')[:600])
        s.ck(r, 'load'); return m
    def run(s, mod, name, args, n, out):
        f = C.c_void_p(); s.ck(s.l.cuModuleGetFunction(C.byref(f), mod, name.encode()), name); bufs = []; par = []
        for a in args:
            if isinstance(a, np.ndarray):
                p = C.c_uint64(); s.ck(s.l.cuMemAlloc_v2(C.byref(p), C.c_size_t(a.nbytes)), 'alloc'); s.ck(s.l.cuMemcpyHtoD_v2(p, a.ctypes.data_as(C.c_void_p), C.c_size_t(a.nbytes)), 'copy'); bufs.append(p); par.append(p)
            else: par.append(C.c_int(a))
        pp = (C.c_void_p * len(par))(*[C.cast(C.byref(x), C.c_void_p) for x in par]); s.ck(s.l.cuLaunchKernel(f, 1, 1, 1, n, 1, 1, 0, None, pp, None), 'launch ' + name); s.ck(s.l.cuCtxSynchronize(), 'run ' + name); r = np.empty(n, out.dtype); s.ck(s.l.cuMemcpyDtoH_v2(r.ctypes.data_as(C.c_void_p), bufs[-1], C.c_size_t(r.nbytes)), 'copy back')
        for p in bufs: s.l.cuMemFree_v2(p)
        return r

def main():
    c = Cuda(); rd = lambda f: open(os.path.join(here, f), 'rb').read(); say('chip %s (sm_%s), driver for CUDA %s' % (c.name, c.arch, c.ver)); N = 256; rng = np.random.RandomState(1)
    a32 = rng.randint(0, 2**32, N, np.uint32); a32[:3] = [5, 70000, 131073]; a16 = rng.randint(0, 2**16, N).astype(np.uint16); a16[:3] = [5, 1000, 40000]; zero = np.zeros(N, np.uint32)
    say('\n== Part 1: upper half of a number. Stored with 16 bits, it must be 0'); builds = [('your toolkit', 'proof.cubin', None), ('your driver', 'proof.ptx', None), ('your driver, -O0', 'proof.ptx', 0)]
    for label, f, opt in builds:
        if not os.path.exists(os.path.join(here, f)): continue
        try: m = c.module(rd(f), opt)
        except RuntimeError as e: say('   %-22s %s' % (label, e)); continue
        for k in ('upper_bit_cast', 'upper_memcpy', 'upper_union', 'upper_shift'):
            w = c.run(m, k, [a32, a16, 1, zero], N, zero); n = c.run(m, k, [a32, a16, 0, zero], N, zero); say('   %-22s %-15s 32 bits: %3d of %d wrong   16 bits: %3d of %d wrong, for 5, 1000, 40000 it gives %s' % (label, k, (w != a32 >> 16).sum(), N, (n != 0).sum(), N, n[:3].tolist()))
    say('\n== Part 2: small programs, each on %d numbers' % N); names = rd('matrix.txt').decode().split('\n')[:-1]; cell = rng.randint(0, 2**32, 2 * N, np.uint32); cell[:128:2] = np.arange(64); cell[1:128:4] &= 0x7fffffff; cell[3:128:4] |= 0x80000000
    want = {i: np.array([right(t, int(cell[2 * j]), int(cell[2 * j + 1])) for j in range(N)], np.uint32) for i, t in enumerate(names)}; res = {}
    for label, f, opt in (('toolkit', 'matrix.cubin', None), ('driver', 'matrix.ptx', None), ('driver -O0', 'matrix.ptx', 0)):
        if not os.path.exists(os.path.join(here, f)): continue
        try: m = c.module(rd(f), opt)
        except RuntimeError as e: say('   %s: %s' % (label, e)); continue
        for i in range(len(names)): h = c.run(m, 'm%d' % i, [cell, zero], N, zero); res.setdefault(i, {})[label] = (int((h != want[i]).sum()), next(('%#x got %#x right %#x' % (cell[2 * j], h[j], want[i][j]) for j in range(N) if h[j] != want[i][j]), ''))
    bad = [i for i in res if any(x[0] for x in res[i].values())]
    for i in bad: say('   WRONG %-40s %s   e.g. %s' % (names[i].replace('|', ', '), ', '.join('%s: %d' % (l, x[0]) for l, x in res[i].items()), next(x[1] for x in res[i].values() if x[1])))
    say('\n%d of %d small programs give wrong numbers' % (len(bad), len(names))); say('DONE. All of it is in cuda.txt')
if __name__ == '__main__': main()
