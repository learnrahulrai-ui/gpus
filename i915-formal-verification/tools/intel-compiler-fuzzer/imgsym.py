#!/usr/bin/env python3
"""imgsym.py VERSION DEVICE SIMD KIND: follow every byte of lane 0 through Intel's in-between listing.
Program: uint4 p = <read a picture element>; r[i] = as_ulong(p.AB) + 1;   question: does the addition really get parts A and B?"""
import dump_seed, glob, re, sys, oob
from multiprocessing import Pool
KIND = {'plain': ('read_only image2d_t im', 'read_imageui(im, (int2)(i, 3))'), 'sampler': ('read_only image2d_t im, sampler_t s', 'read_imageui(im, s, (float2)(i * 0.1f, 0.3f))'), 'rw': ('read_write image2d_t im', 'read_imageui(im, (int2)(i, 3))'), 'buffer': ('read_only image1d_buffer_t im', 'read_imageui(im, (int)i)')}
def follow(t, sg, grf=64):
    D = {}
    for m in re.finditer(r'^\s*\.decl (V\d+)\s+v_type=G\s+type=(\w+)\s+num_elts=(\d+)(.*)$', t, re.M):
        a = re.search(r'alias=<(V\d+),\s*(\d+)>', m.group(4)); D[m.group(1)] = (oob.TS.get(m.group(2), 4), int(m.group(3)), a and (a.group(1), int(a.group(2))))
    def root(v):
        o = 0
        while v in D and D[v][2]: v, k = D[v][2]; o += k
        return v, o
    B = {}; size = lambda v: D[v][0] * D[v][1]
    def pos(q):
        m = re.match(r'(V\d+)\((\d+),(\d+)\)', q); v = m.group(1); rv, o = root(v); return rv, o + int(m.group(2)) * grf + int(m.group(3)) * D[v][0], D[v][0]
    msg = None
    for l in t[t.index('_main_0:'):].split('\n'):
        l = re.sub(r'\s+', ' ', re.sub(r'///.*', '', l)).strip()
        m = re.match(r'(?:load_lz|sample_lz|sample|load|sample_l)\.([RGBA]+) \(M1, \d+\) .*?(?:%bss|T\d+|S\d+)\S* (?:\S* )??(V\d+)\.0', l) or re.match(r'(?:lsc_load_quad|lsc_load)\.tgm\S* \(M1, \d+\) (?P<d>V\d+):d32\.(?P<c>[xyzw]+)', l)
        if m:
            if 'c' in m.groupdict() and m.groupdict().get('c'): ch, v = m.group('c'), m.group('d')
            else: ch, v = ''.join('xyzw'['RGBA'.index(c)] for c in m.group(1)), m.group(2)
            rv, o = root(v); msg = ch
            for s, c in enumerate(ch):
                for k in range(4): B[rv, o + s * sg * 4 + k] = c
            continue
        m = re.match(r'mov \(M1(?:_NM)?, \d+\) (V\d+\(\d+,\d+\))<\d+> (V\d+\(\d+,\d+\))<', l)
        if m:
            d, do, dz = pos(m.group(1)); s, so, sz = pos(m.group(2)); new = [B.get((s, so + k), '#' if so + k >= size(s) else '?') if k < sz else '0' for k in range(dz)]
            for k in range(dz): B[d, do + k] = new[k]
            continue
        m = re.match(r'add \(M1, \d+\) V\d+\(\d+,\d+\)<1> (V\d+\(\d+,\d+\))<\d+;\d+,\d+> 0x1:', l)
        if m: s, so, sz = pos(m.group(1)); return msg, ''.join(B.get((s, so + k), '#' if so + k >= size(s) else '?') for k in range(sz))
    return msg, None
def one(x):
    ab, v, d, sg, kind = x; arg, call = KIND[kind]
    s = '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))\nkernel void k(%s, global ulong *r) {\n   uint i = get_local_id(0);\n   uint4 p = %s; r[i] = as_ulong(p.%s) + 1;\n}\n' % (sg, arg, call, ab)
    o = dump_seed.dump(0, v, d, s, 'iy-%s%s%s%d%s' % x); f = glob.glob(o + '/*.visaasm')
    if not f: return ab, None, 'no build'
    return (ab,) + follow(open(f[0]).read(), sg)
if __name__ == '__main__':
    v, d, sg, kind = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
    with Pool(2) as p: R = p.map(one, [(a + b, v, d, sg, kind) for a in 'xyzw' for b in 'xyzw'], chunksize=1)
    good = [ab for ab, m, g in R if g == ab[0] * 4 + ab[1] * 4]; bad = [(ab, m, g) for ab, m, g in R if g != ab[0] * 4 + ab[1] * 4]
    print(v, d, 'simd%d' % sg, kind, '| %d right, %d wrong' % (len(good), len(bad)), '|', '; '.join('.%s asks %s gets %s' % (ab, m, g and g[0] + g[4]) for ab, m, g in bad))
