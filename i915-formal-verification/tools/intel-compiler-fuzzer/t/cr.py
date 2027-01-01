import os, hand, sys
C = [
 ('mh_crash1', 'long', 'long', 'mul_hi(x, (long)((global const uint *)a)[i + 96])', lambda x, y, z: 0),
 ('mh_crash2', 'long', 'long', 'mul_hi((long)((global const uint *)a)[i], y)', lambda x, y, z: 0),
 ('mh_crash3', 'ulong', 'ulong', 'mul_hi(0x3ffffffffffffful, (ulong)((global const uint *)a)[i])', lambda x, y, z: 0),
 ('mh_crash4', 'uint', 'ulong', 'mul_hi((ulong)x, 0x123456789abcdeful)', lambda x, y, z: (x * 0x123456789abcdef) >> 64),
 ('mh_crash5', 'uint', 'ulong', 'mul_hi((ulong)x, (ulong)y << 20)', lambda x, y, z: (x * (y << 20)) >> 64),
 ('mh_crash6', 'uint', 'uint', '(uint)mul_hi((ulong)x * 0x9e3779b97f4a7c15ul, (ulong)y)', lambda x, y, z: ((x * 0x9e3779b97f4a7c15 & 0xffffffffffffffff) * y) >> 64),
]
for v in 'ppa arch conda deb240'.split():
    os.environ['IGC'] = v
    for d in ('bmg', 'tgllp', 'dg2'):
        if d == 'bmg': r = hand.runcases(C, d); print(v, d, {k: x[:14] for k, x in r.items()})
        else:
            import tempfile, fuzz, gen; o = {}
            for n, t, rt, e, f in C:
                src = gen.HEAD + '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16))) kernel void %s(global const %s *a, global %s *r) { uint i = get_local_id(0); %s x = a[i], y = a[i + 32], z = a[i + 64]; r[i] = %s; }\n' % (n, t, rt, t, e)
                with tempfile.TemporaryDirectory(dir=fuzz.D) as q: K, err = fuzz.comp(d, src, q); o[n] = 'ok' if K else 'CRASH ' + err[-20:].strip()
            print(v, d, o)
