#!/usr/bin/env python3
"""pair.py VERSIONS DEVICES: natural programs which look at 32-bit values as 64-bit values and use only a part of them"""
import os, sys, tempfile, struct, numpy as np, fuzz
from multiprocessing import Pool
M32, M64 = (1 << 32) - 1, (1 << 64) - 1
def philox(c, k):
    c = list(c); k = list(k)
    for r in range(3):
        a = 0xD2511F53 * c[0]; b = 0xCD9E8D57 * c[2]; c = [(b >> 32) ^ c[1] ^ k[0], b & M32, (a >> 32) ^ c[3] ^ k[1], a & M32]; k = [(k[0] + 0x9E3779B9) & M32, (k[1] + 0xBB67AE85) & M32]
    return c
PH = 'uint4 ph(uint4 c, uint2 k) { for (int r = 0; r < 3; r++) { ulong a = (ulong)0xD2511F53u * c.x, b = (ulong)0xCD9E8D57u * c.z; c = (uint4)((uint)(b >> 32) ^ c.y ^ k.x, (uint)b, (uint)(a >> 32) ^ c.w ^ k.y, (uint)a); k += (uint2)(0x9E3779B9u, 0xBB67AE85u); } return c; }\n'
q = lambda lo, hi: lo | hi << 32
# name, helper code, body (i, a, r), right answer for lane i
P = {
 'uint4->ulong2 .s1': ('', 'uint4 v = (uint4)(a[i], a[i+32], a[i+64], a[i+96]); r[i] = as_ulong2(v).s1;', lambda a, i: q(a[i+64], a[i+96])),
 'uint4->ulong2 .s1 + 1': ('', 'uint4 v = (uint4)(a[i], a[i+32], a[i+64], a[i+96]); r[i] = as_ulong2(v).s1 + 1;', lambda a, i: q(a[i+64], a[i+96]) + 1),
 'uint4->ulong2 .s0 + 1': ('', 'uint4 v = (uint4)(a[i], a[i+32], a[i+64], a[i+96]); r[i] = as_ulong2(v).s0 + 1;', lambda a, i: q(a[i], a[i+32]) + 1),
 'uint8->ulong4 .s2 + .s3': ('', 'uint8 v = (uint8)(a[i], a[i+32], a[i+64], a[i+96], a[i+1], a[i+33], a[i+65], a[i+97]); ulong4 w = as_ulong4(v); r[i] = w.s2 + w.s3;', lambda a, i: q(a[i+1], a[i+33]) + q(a[i+65], a[i+97])),
 'random generator, .s0': (PH, 'uint4 v = ph((uint4)(a[i], a[i+32], a[i+64], i), (uint2)(a[7], a[9])); r[i] = as_ulong2(v).s0;', lambda a, i: q(*philox((a[i], a[i+32], a[i+64], i), (a[7], a[9]))[:2])),
 'random generator, .s1': (PH, 'uint4 v = ph((uint4)(a[i], a[i+32], a[i+64], i), (uint2)(a[7], a[9])); r[i] = as_ulong2(v).s1;', lambda a, i: q(*philox((a[i], a[i+32], a[i+64], i), (a[7], a[9]))[2:])),
 'random generator, .s1 % n': (PH, 'uint4 v = ph((uint4)(a[i], a[i+32], a[i+64], i), (uint2)(a[7], a[9])); r[i] = as_ulong2(v).s1 >> 11;', lambda a, i: q(*philox((a[i], a[i+32], a[i+64], i), (a[7], a[9]))[2:]) >> 11),
 'compare key half': ('', 'uint4 v = vload4(i, a) ^ (uint4)(a[i+200], a[i+232], a[i+264], a[i+296]); r[i] = as_ulong2(v).s1 > 0x7000000000000000ul ? i : as_ulong2(v).s1;', lambda a, i: (lambda z: i if z > 0x7000000000000000 else z)(q(a[4*i+2] ^ a[i+264], a[4*i+3] ^ a[i+296]))),
 'swizzle .wzyx .s0': ('', 'uint4 v = vload4(i, a); r[i] = as_ulong2(v.wzyx).s0 + 1;', lambda a, i: q(a[4*i+3], a[4*i+2]) + 1),
 'swizzle .xzyw .s1': ('', 'uint4 v = vload4(i, a); r[i] = as_ulong2(v.xzyw).s1 + 1;', lambda a, i: q(a[4*i+1], a[4*i+3]) + 1),
 'rotate vector, .s1': ('', 'uint4 v = rotate(vload4(i, a), (uint4)(7)); r[i] = as_ulong2(v).s1 ^ i;', lambda a, i: q(*[((x << 7) | (x >> 25)) & M32 for x in (a[4*i+2], a[4*i+3])]) ^ i),
 'byte swap of 128 bit, .s1': ('', 'uint4 v = vload4(i, a); v = as_uint4(as_uchar16(v).sfedcba9876543210); r[i] = as_ulong2(v).s1 + 3;', lambda a, i: int.from_bytes(struct.pack('<2I', a[4*i], a[4*i+1])[::-1], 'little') + 3),
 'add then .s1': ('', 'uint4 v = vload4(i, a) + (uint4)(1, 2, 3, 4); r[i] = as_ulong2(v).s1;', lambda a, i: q((a[4*i+2] + 3) & M32, (a[4*i+3] + 4) & M32)),
 'xor block, .s1 in a loop': ('', 'uint4 v = vload4(i, a); ulong s = 0; for (uint k = 0; k < (a[i] & 3u) + 1u; k++) { v ^= vload4(i + k + 1, a); s += as_ulong2(v).s1; } r[i] = s;', None),
}
def loopy(a, i):
    v = list(a[4*i:4*i+4]); s = 0
    for k in range((a[i] & 3) + 1): v = [x ^ y for x, y in zip(v, a[4*(i+k+1):4*(i+k+1)+4])]; s += q(v[2], v[3])
    return s
def src(name, sg):
    h, b, _ = P[name]
    return h + '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))\nkernel void k(global const uint *a, global ulong *r) {\n   uint i = get_local_id(0);\n   %s\n}\n' % (sg, b)
def one(x):
    name, ver, dev, sg = x; os.environ['IGC'] = ver; data = np.random.RandomState(5).bytes(4096); a = [int(z) for z in np.frombuffer(data, '<u4')]; f = P[name][2] or loopy
    w = b''.join(struct.pack('<Q', f(a, i) & M64) for i in range(32)) + b'\xee' * (2048 - 256)
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, src(name, sg), d, '')
        if K is None: return x, 'no build'
        o = fuzz.execute(dev, [('k', K['k'], w)], data, d, ('-a',)).split('\n')[0]; return x, 'ok' if ' ok' in o[:8] else 'WRONG' if 'WRONG' in o else 'garbage address' if 'outside of any' in o else o[2:40]
if __name__ == '__main__':
    V, D = sys.argv[1].split(','), sys.argv[2].split(','); SG = [int(z) for z in os.environ.get('SG', '16,32').split(',')]
    X = [(n, v, d, s) for n in P for v in V for d in D for s in SG]
    with Pool(4) as p: R = dict(p.map(one, X, chunksize=1))
    print('%-28s' % '', ' '.join('%-15s' % ('%s/%s/%d' % (v, d, s)) for v in V for d in D for s in SG))
    for n in P: print('%-28s' % n, ' '.join('%-15s' % R[n, v, d, s][:15] for v in V for d in D for s in SG))
