import os, sys; sys.path.insert(0, '.'); import hand, struct
# lane functions need the whole input: python function gets lane through closure trick: evaluate with full arrays
import numpy as np, gen, fuzz, tempfile
def table(cases, versions, devs, sgs=(16, 32), show=True):
    for sg in sgs:
        print('lanes', sg)
        for v in versions:
            os.environ['IGC'] = v
            for dev in devs:
                data = bytearray(np.random.RandomState(9).bytes(4096)); a64 = [int.from_bytes(data[i * 8:i * 8 + 8], 'little') for i in range(512)]; a32 = [int.from_bytes(data[i * 4:i * 4 + 4], 'little') for i in range(1024)]
                src = gen.HEAD; items = []; res = {}
                for n, e, f in cases: src += '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const ulong *a, global ulong *r) { uint i = get_local_id(0); ulong x = a[i]; uint u = ((global const uint *)a)[i + 128]; r[i] = %s; }\n' % (sg, n, e)
                with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
                    K, err = fuzz.comp(dev, src, d)
                    if K is None: print(v, dev, 'build failed', err[-100:]); continue
                    for n, e, f in cases:
                        w = bytearray([0xee]) * 512
                        for i in range(32): w[i * 8:i * 8 + 8] = ((f(a64[i], [a32[128 + i // sg * sg + k] for k in range(sg)], i % sg) if n != 'xor64' else a64[i] ^ a64[i // sg * sg]) & (1 << 64) - 1).to_bytes(8, 'little')
                        items.append((n, K[n], bytes(w)))
                    o = fuzz.execute(dev, items, bytes(data), d, ('-a',))
                    for l in o.splitlines():
                        q = l.split()
                        if q and q[0] in K: res[q[0]] = 'right' if q[1] == 'ok' else 'WRONG' if 'WRONG' in l else ' '.join(q[2:])[:30]
                print('  %-7s %-4s' % (v, dev), ' '.join('%s=%s' % (n, res.get(n, '?')) for n, e, f in cases))
C = [('xor64', 'x ^ sub_group_broadcast(x, 0u)', lambda x, u, l: 0), ('and_u', 'x & (ulong)sub_group_broadcast(u, 0u)', lambda x, u, l: x & u[0]), ('shuf3', 'x ^ (ulong)intel_sub_group_shuffle(u, 3u)', lambda x, u, l: x ^ u[3]),
     ('hi', 'x ^ ((ulong)sub_group_broadcast(u, 0u) << 32)', lambda x, u, l: x ^ (u[0] << 32)), ('pack', '((ulong)sub_group_broadcast(u, 0u) << 32) | (ulong)(uint)x', lambda x, u, l: (u[0] << 32) | (x & 0xffffffff)), ('packlo', '((ulong)u << 32) | (ulong)sub_group_broadcast(u, 1u)', lambda x, u, l: (u[l] << 32) | u[1]),
     ('andn', 'x & ~(ulong)sub_group_broadcast(u, 0u)', lambda x, u, l: x & ~u[0]), ('three', '(x & (ulong)u) ^ (ulong)sub_group_broadcast(u, 2u)', lambda x, u, l: (x & u[l]) ^ u[2]), ('lowword', '(ulong)((uint)x ^ sub_group_broadcast(u, 0u))', lambda x, u, l: (x & 0xffffffff) ^ u[0]), ('hiword', '(ulong)((uint)(x >> 32) ^ sub_group_broadcast(u, 0u))', lambda x, u, l: (x >> 32) ^ u[0]), ('mask', 'x & (0ul - (ulong)(sub_group_broadcast(u, 0u) & 1u))', lambda x, u, l: x & (0 - (u[0] & 1)))]
table(C, ('ppa', 'arch', 'conda', 'deb240'), ('bmg', 'ptl', 'lnl'), (32,))
