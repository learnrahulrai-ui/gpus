import sys, os, struct, tempfile, numpy as np, fuzz, zebin, gen, re
# small hand written kernels: r[i] = EXPR(x = a[i], y = b[i]); python function gives the right answer
def runcases(cases, dev, sg=16, seed=5, show=True, opts=''):
    data = bytearray(np.random.RandomState(seed).bytes(4096)); src = gen.HEAD
    for n, t, rt, e, f in cases: src += '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const %s *a, global %s *r) { uint i = get_local_id(0); %s x = a[i], y = a[i + 32], z = a[i + 64]; r[i] = %s; }\n' % (sg, n, t, rt, t, e)
    bits = {'char': 8, 'uchar': 8, 'short': 16, 'ushort': 16, 'int': 32, 'uint': 32, 'long': 64, 'ulong': 64}; out = {}
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        items = []; K, err = fuzz.comp(dev, src, d, opts)
        if K is None:
            if len(cases) == 1: return {cases[0][0]: 'COMPILER CRASH ' + err[-80:].strip()}
            for c in cases: out.update(runcases([c], dev, sg, seed, False, opts))
            return out
        for n, t, rt, e, f in cases:
            b, rb = bits[t], bits[rt]; m = (1 << rb) - 1; g = lambda k: int.from_bytes(data[k * b // 8:(k + 1) * b // 8], 'little', signed=not t.startswith('u')); w = bytearray([0xee]) * 2048
            for i in range(32): w[i * rb // 8:(i + 1) * rb // 8] = (f(g(i), g(i + 32), g(i + 64)) & m).to_bytes(rb // 8, 'little')
            items.append((n, K[n], bytes(w)))
        o = fuzz.execute(dev, items, bytes(data), d, ('-a',))
        for l in o.splitlines():
            w = l.split()
            if w and w[0] in K: out[w[0]] = 'right' if w[1] == 'ok' else ' '.join(w[2:])[:60]
    return out
rol = lambda x, k, b: ((x & ((1 << b) - 1)) << (k % b) | (x & ((1 << b) - 1)) >> (b - k % b)) if k % b else x
sat = lambda x, b: max(-(1 << b - 1), min((1 << b - 1) - 1, x)); usat = lambda x, b: max(0, min((1 << b) - 1, x))
CASES = [
 ('mulhi_us_ge', 'ushort', 'ushort', '(ushort)(mul_hi(x, y) >= (ushort)0x8000 ? 1 : 0)', lambda x, y, z: int((x * y >> 16) >= 0x8000)),
 ('mulhi_us_bit', 'ushort', 'ushort', '(ushort)(mul_hi(x, y) & 0x8000)', lambda x, y, z: (x * y >> 16) & 0x8000),
 ('mulhi_us', 'ushort', 'ushort', 'mul_hi(x, y)', lambda x, y, z: x * y >> 16),
 ('mulhi_us_big', 'ushort', 'ushort', 'mul_hi((ushort)(x | 0xf000), (ushort)(y | 0xf000))', lambda x, y, z: (x | 0xf000) * (y | 0xf000) >> 16),
 ('mulhi_us_ge2', 'ushort', 'ushort', '(ushort)(mul_hi((ushort)(x | 0xf000), (ushort)(y | 0xf000)) >= (ushort)0x8000 ? 1 : 0)', lambda x, y, z: 1),
 ('mulhi_us_wide', 'ushort', 'uint', '(uint)mul_hi((ushort)(x | 0xf000), (ushort)(y | 0xf000)) << 16', lambda x, y, z: ((x | 0xf000) * (y | 0xf000) >> 16) << 16),
 ('mulhi_us_short', 'ushort', 'int', '(int)(short)mul_hi((ushort)(x | 0xf000), (ushort)(y | 0xf000))', lambda x, y, z: ((x | 0xf000) * (y | 0xf000) >> 16) - 65536),
 ('c_us_mul', 'ushort', 'uint', '((uint)x * (uint)y) >> 16', lambda x, y, z: x * y >> 16),
 ('rot_neg_amount', 'uint', 'uint', 'rotate(x, -y)', lambda x, y, z: rol(x, -y, 32)),
 ('rot_32_minus', 'uint', 'uint', 'rotate(x, 32u - y)', lambda x, y, z: rol(x, 32 - y, 32)),
 ('rotr_shift', 'uint', 'uint', '(x >> (y & 31)) | (x << (-y & 31))', lambda x, y, z: rol(x, -y, 32)),
 ('rot_neg_value', 'uint', 'uint', 'rotate(-x, y)', lambda x, y, z: rol(-x, y, 32)),
 ('rot_neg_value_c', 'uint', 'uint', 'rotate(-x, 7u)', lambda x, y, z: rol(-x, 7, 32)),
 ('rot_neg_value_int', 'int', 'int', 'rotate(-x, 7)', lambda x, y, z: rol(-x, 7, 32)),
 ('rot_abs_value', 'int', 'int', 'rotate((int)abs(x), 7)', lambda x, y, z: rol(abs(x), 7, 32)),
 ('rot_abs_amount', 'int', 'int', 'rotate(x, (int)abs(y))', lambda x, y, z: rol(x, abs(y), 32)),
 ('rot_abs_diff', 'int', 'int', 'rotate((int)abs_diff(x, y), 7)', lambda x, y, z: rol(abs(x - y), 7, 32)),
 ('rot_sub', 'uint', 'uint', 'rotate(y - x, 7u)', lambda x, y, z: rol(y - x, 7, 32)),
 ('rot_neg_long', 'ulong', 'ulong', 'rotate(-x, 7ul)', lambda x, y, z: rol(-x, 7, 64)),
 ('rot_neg_amt_long', 'ulong', 'ulong', 'rotate(x, -y)', lambda x, y, z: rol(x, -y, 64)),
 ('rot_neg_short', 'ushort', 'ushort', 'rotate((ushort)-x, (ushort)3)', lambda x, y, z: rol(-x, 3, 16)),
 ('rot_amt_short', 'ushort', 'ushort', 'rotate(x, (ushort)-y)', lambda x, y, z: rol(x, -y, 16)),
 ('addsat_ll_xx', 'long', 'long', 'add_sat(x, x)', lambda x, y, z: sat(2 * x, 64)),
 ('addsat_ll_xy', 'long', 'long', 'add_sat(x, y)', lambda x, y, z: sat(x + y, 64)),
 ('subsat_ll_xy', 'long', 'long', 'sub_sat(x, y)', lambda x, y, z: sat(x - y, 64)),
 ('subsat_ll_0x', 'long', 'long', 'sub_sat(0l, x)', lambda x, y, z: sat(-x, 64)),
 ('addsat_ii_xx', 'int', 'int', 'add_sat(x, x)', lambda x, y, z: sat(2 * x, 32)),
 ('madsat_l', 'long', 'long', 'mad_sat(x, y, z)', lambda x, y, z: sat(x * y + z, 64)),
 ('madsat_l0', 'long', 'long', 'mad_sat(x, 0l, z)', lambda x, y, z: sat(z, 64)),
 ('madsat_small', 'long', 'long', 'mad_sat(x >> 40, y >> 40, z >> 8)', lambda x, y, z: sat((x >> 40) * (y >> 40) + (z >> 8), 64)),
 ('mulhi_l', 'long', 'long', 'mul_hi(x, y)', lambda x, y, z: (x * y) >> 64),
 ('mulhi_l_u', 'long', 'long', 'mul_hi((long)(uint)x, y)', lambda x, y, z: ((x & 0xffffffff) * y) >> 64),
 ('mulhi_ul', 'ulong', 'ulong', 'mul_hi(x, y)', lambda x, y, z: (x * y) >> 64),
 ('dot_ss', 'uint', 'int', 'dot_4x8packed_ss_int(x, y)', lambda x, y, z: sum((((x >> 8 * k & 255) ^ 128) - 128) * (((y >> 8 * k & 255) ^ 128) - 128) for k in range(4))),
 ('dot_ss_us', 'uint', 'int', 'dot_4x8packed_ss_int((uint)(ushort)x, y)', lambda x, y, z: sum((((x >> 8 * k & 255) ^ 128) - 128) * (((y >> 8 * k & 255) ^ 128) - 128) for k in range(2))),
 ('dot_ss_us1', 'uint', 'int', 'dot_4x8packed_ss_int((uint)(ushort)(x + 1), 1u)', lambda x, y, z: (((x + 1 & 255) ^ 128) - 128)),
]
if __name__ == '__main__':
    R = {}
    cols = [(i, d, s) for i in os.environ.get('V', 'ppa arch conda deb240').split() for d in ('bmg', 'ptl') for s in (16,)]
    for i, d, s in cols: os.environ['IGC'] = i; R[i, d, s] = runcases(CASES, d, s)
    print('%-18s' % 'case', ' '.join('%-11s' % ('%s %s %d' % (i, d, s)) for i, d, s in cols))
    for c in CASES: print('%-18s' % c[0], ' '.join('%-11s' % R[k].get(c[0], '?').split(' first')[0][:11] for k in cols))
