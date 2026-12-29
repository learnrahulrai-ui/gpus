import sys, bc
from multiprocessing import Pool
s8 = lambda v, n: ((v >> 8 * n & 255) ^ 128) - 128
dot = lambda a, b, N=(0, 1, 2, 3): sum(s8(a, n) * s8(b, n) for n in N)
P = 'as_char4(x)[%d] * as_char4(y)[%d]'
S = lambda a, b, N: ' + '.join('as_char4(%s)[%d] * as_char4(%s)[%d]' % (a, n, b, n) for n in N)
C = [
 ('dot4', 'uint', 'uint', '(uint)(%s)' % S('x', 'y', (0, 1, 2, 3)), lambda i, X, Y, L: dot(X[i], Y[i])),
 ('dot3', 'uint', 'uint', '(uint)(%s)' % S('x', 'y', (0, 1, 2)), lambda i, X, Y, L: dot(X[i], Y[i], (0, 1, 2))),
 ('dot2', 'uint', 'uint', '(uint)(%s)' % S('x', 'y', (0, 1)), lambda i, X, Y, L: dot(X[i], Y[i], (0, 1))),
 ('mul1', 'uint', 'uint', '(uint)(%s)' % S('x', 'y', (1,)), lambda i, X, Y, L: dot(X[i], Y[i], (1,))),
 ('dot4_plus5', 'uint', 'uint', '(uint)(5 + %s)' % S('x', 'y', (0, 1, 2, 3)), lambda i, X, Y, L: 5 + dot(X[i], Y[i])),
 ('dot4_b4', 'uint', 'uint', '(uint)(%s)' % S('sub_group_broadcast(x, 4)', 'y', (0, 1, 2, 3)), lambda i, X, Y, L: dot(X[L(4)], Y[i])),
 ('dot4_b0', 'uint', 'uint', '(uint)(%s)' % S('sub_group_broadcast(x, 0)', 'y', (0, 1, 2, 3)), lambda i, X, Y, L: dot(X[L(0)], Y[i])),
 ('dot4_b0_b4', 'uint', 'uint', '(uint)(%s + %s)' % (S('sub_group_broadcast(x, 0)', 'y', (0, 1, 2, 3)), S('sub_group_broadcast(x, 4)', '(y ^ 0x55555555)', (0, 1, 2, 3))), lambda i, X, Y, L: dot(X[L(0)], Y[i]) + dot(X[L(4)], Y[i] ^ 0x55555555)),
 ('dot4_two', 'uint', 'uint', '(uint)(%s + %s)' % (S('x', 'y', (0, 1, 2, 3)), S('(x ^ 0x12345678)', '(y ^ 0x55555555)', (0, 1, 2, 3))), lambda i, X, Y, L: dot(X[i], Y[i]) + dot(X[i] ^ 0x12345678, Y[i] ^ 0x55555555)),
 ('b_1_2_3_sum', 'uint', 'uint', '(uint)(%s)' % ' + '.join('(%s)' % S('sub_group_broadcast(x, %d)' % k, '(y ^ %du)' % (k * 0x01020304), (0, 1, 2, 3)) for k in range(4)), lambda i, X, Y, L: sum(dot(X[L(k)], Y[i] ^ k * 0x01020304) for k in range(4))),
]
def col(c): return bc.run(C, *c)
if __name__ == '__main__':
    cols = [(v, d, 16) for v in sys.argv[1].split(',') for d in sys.argv[2].split(',')]
    with Pool(4) as p: T = p.map(col, cols, chunksize=1)
    print('%-14s' % '', ' '.join('%-12s' % ('%s/%s' % c[:2]) for c in cols)); [print('%-14s' % c[0], ' '.join('%-12s' % t[c[0]] for t in T)) for c in C]
