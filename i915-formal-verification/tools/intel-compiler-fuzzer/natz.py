import os, sys, tempfile, numpy as np, fuzz, struct
from multiprocessing import Pool
def ksrc(c):
    j, k, m, op = c; w = '' if m is None else 'w[%d] = i; ' % m
    return '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))\nkernel void k(global const uint16 *a, global uint16 *r) {\n   uint i = get_local_id(0);\n   uint16 block = a[i];\n   uint *w = (uint *)&block; ulong *q = (ulong *)&block;\n   %sq[%d] = q[%d] %s;\n   r[i] = block;\n}\n' % (w, j, k, op)
def want(c, data):
    j, k, m, op = c; out = b''
    for i in range(32):
        b = bytearray(data[i * 64:i * 64 + 64])
        if m is not None: b[m * 4:m * 4 + 4] = struct.pack('<I', i)
        x = struct.unpack_from('<Q', b, k * 8)[0]; x = {'+ 1': x + 1, '^ 7': x ^ 7, '* 3': x * 3, '>> 5': x >> 5, '<< 5': x << 5, '+ 0x123456789': x + 0x123456789}[op] & (1 << 64) - 1; struct.pack_into('<Q', b, j * 8, x); out += bytes(b)
    return out
def one(a):
    c, ver, dev = a; os.environ['IGC'] = ver; data = np.random.RandomState(5).bytes(4096)
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, ksrc(c), d, '')
        if K is None: return c, 'COMPILER'
        o = fuzz.execute(dev, [('k', K['k'], want(c, data))], data, d, ('-a',)).split('\n')[0]; return c, 'ok' if ' ok' in o[:8] else o[2:60]
if __name__ == '__main__':
    C = [(j, k, m, op) for op in sys.argv[3].split('|') for m in (None, 1, 4) for j in (0, 3, 7) for k in (0, 1, 2, 5) if j != k]
    for ver in sys.argv[1].split(','):
        for dev in sys.argv[2].split(','):
            with Pool(4) as p: R = p.map(one, [(c, ver, dev) for c in C], chunksize=2)
            B = [r for r in R if r[1] != 'ok']; print(ver, dev, len(C), 'programs,', len(B), 'broken'); [print('    ', 'w[%s] = i; ' % c[2] if c[2] is not None else '', 'q[%d] = q[%d] %s' % (c[0], c[1], c[3]), '|', r) for c, r in B[:12]]
