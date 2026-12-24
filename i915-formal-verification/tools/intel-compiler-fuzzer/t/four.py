import sys; sys.path.insert(0, '.'); from body import table
M = 0xffffffff; S = lambda x: int.from_bytes((x & M).to_bytes(4, 'little'), 'big'); W = lambda v: '{0} = ({0} << 24) | (({0} << 8) & 0xff0000u) | (({0} >> 8) & 0xff00u) | ({0} >> 24); '.format(v)
def four(n, cond, c):
    V = ['x', 'x1', 'x2', 'x3', 'x4', 'x5', 'x6', 'x7'][:n]; E = ['x', 'x * 3u', 'x ^ y', 'x + y', 'x - y', 'x | y', 'x & y', 'x * y'][:n]
    F = [lambda x, y: x, lambda x, y: x * 3, lambda x, y: x ^ y, lambda x, y: x + y, lambda x, y: x - y, lambda x, y: x | y, lambda x, y: x & y, lambda x, y: x * y][:n]
    b = ''.join('uint %s = %s; ' % (v, e) for v, e in zip(V[1:], E[1:])) + 'if (%s) { %s} ' % (cond, ''.join(W(v) for v in V)) + ''.join('r[i + %d] = %s; ' % (64 * k, v) for k, v in enumerate(V) if k)
    return b, lambda x, y: tuple((S(f(x, y)) if c(y) else f(x, y) & M) for f in F)
cs = []
for n in (1, 2, 4, 8):
    for nm, cond, c in (('perlane', 'y & 1', lambda y: y & 1),): b, f = four(n, cond, c); cs.append(('swap%d_%s' % (n, nm), 'uint', b, f))
table(cs, wide=16)
