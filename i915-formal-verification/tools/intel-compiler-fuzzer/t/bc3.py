import os, sys; sys.path.insert(0, '.'); import hand, struct
# lane functions need the whole input: python function gets lane through closure trick: evaluate with full arrays
import numpy as np, gen, fuzz, tempfile
SP = {'bfn': lambda x, a: (x & (x >> 7)) ^ a[2], 'notb': lambda x, a: ~a[0] & x, 'lane17': lambda x, a: x ^ a[17], 'first': lambda x, a: x ^ a[0], 'eq': lambda x, a: int(x == a[0]), 'allsame': lambda x, a: int(x == a[0])}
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
                        for i in range(32): w[i * 8:i * 8 + 8] = ((f(a64[i], [a32[128 + i // sg * sg + k] for k in range(sg)], i % sg) if n not in SP else SP[n](a64[i], a64[i // sg * sg:i // sg * sg + sg])) & (1 << 64) - 1).to_bytes(8, 'little')
                        items.append((n, K[n], bytes(w)))
                    o = fuzz.execute(dev, items, bytes(data), d, ('-a',))
                    for l in o.splitlines():
                        q = l.split()
                        if q and q[0] in K: res[q[0]] = 'right' if q[1] == 'ok' else 'WRONG' if 'WRONG' in l else ' '.join(q[2:])[:30]
                print('  %-7s %-4s' % (v, dev), ' '.join('%s=%s' % (n, res.get(n, '?')) for n, e, f in cases))
C = [('bfn', '(x & (x >> 7)) ^ sub_group_broadcast(x, 2u)', lambda x, u, l: 0), ('notb', '~sub_group_broadcast(x, 0u) & x', lambda x, u, l: 0), ('pairlo', 'upsample(u, sub_group_broadcast(u, 0u))', lambda x, u, l: (u[l] << 32) | u[0]), ('pairhi', 'upsample(sub_group_broadcast(u, 0u), u)', lambda x, u, l: (u[0] << 32) | u[l]), ('pair2', 'as_ulong((uint2)(u, sub_group_broadcast(u, 0u)))', lambda x, u, l: (u[0] << 32) | u[l]), ('lane17', 'x ^ sub_group_broadcast(x, 17u)', lambda x, u, l: 0), ('first', 'x ^ sub_group_broadcast_first(x)', lambda x, u, l: 0), ('eq', '(ulong)(x == sub_group_broadcast(x, 0u))', lambda x, u, l: 0), ('allsame', '(ulong)((x ^ sub_group_broadcast(x, 0u)) == 0ul)', lambda x, u, l: 0)]
table(C, ('ppa', 'arch', 'conda', 'deb240'), ('bmg',), (32,))
