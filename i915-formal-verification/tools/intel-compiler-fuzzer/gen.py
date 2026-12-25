"""Random OpenCL C kernels with an independent calculator for the right answer.
A program is a tree of small nodes; every node can print itself as OpenCL C and
can calculate itself for 32 lanes with numpy. No undefined behaviour on purpose."""
import random
import numpy as np

L = 32
U64 = np.uint64
np.seterr(all='ignore')


class T:
    def __init__(s, n, b, sg): s.n, s.b, s.s = n, b, sg
    def __repr__(s): return s.n
    def __deepcopy__(s, m): return s
    def __copy__(s): return s


UC, C, US, S_, UI, I, UL, LL = T('uchar', 8, 0), T('char', 8, 1), T('ushort', 16, 0), T('short', 16, 1), T('uint', 32, 0), T('int', 32, 1), T('ulong', 64, 0), T('long', 64, 1)
B = T('bool', 1, 0)
ALL = [UC, C, US, S_, UI, I, UL, LL]
BYN = {t.n: t for t in ALL + [B]}
UNS = {C: UC, S_: US, I: UI, LL: UL, UC: UC, US: US, UI: UI, UL: UL}
SGN = {UC: C, US: S_, UI: I, UL: LL, C: C, S_: S_, I: I, LL: LL}
BITS = {(t.b, t.s): t for t in ALL}


def msk(b): return U64((1 << b) - 1)
def W(x, b): return x.astype(U64) & msk(b)
def SX(v, b): return (v << U64(64 - b)).astype(np.int64) >> np.int64(64 - b)
def num(v, t): return [int(x) for x in (SX(v, t.b) if t.s else v)]          # python integers
def arr(l, b): m = (1 << b) - 1; return np.array([x & m for x in l], dtype=U64)
def full(k, b): return np.full(L, k & ((1 << b) - 1), dtype=U64)
def lo(t): return -(1 << t.b - 1) if t.s else 0
def hi(t): return (1 << t.b - 1) - 1 if t.s else (1 << t.b) - 1
def sat(l, t): a, z = lo(t), hi(t); return arr([a if x < a else z if x > z else x for x in l], t.b)
def cst(k, t):
    if t is B: return 'true' if k & 1 else 'false'
    k &= (1 << t.b) - 1
    return '(%s)0x%x%s' % (t.n, k, 'ul' if t.b == 64 else 'u')


class E:
    """expression: op, result type, arguments, extra constant data"""
    __slots__ = ('op', 't', 'a', 'x')
    def __init__(s, op, t, a=(), x=None): s.op, s.t, s.a, s.x = op, t, list(a), x


def wide(t): return UL if t.b == 64 else UI


# ---------------------------------------------------------------- printing
def show(e):
    a = [show(x) for x in e.a]; o, t, x = e.op, e.t, e.x
    at = e.a[0].t if e.a else None
    if o == 'c': return cst(x, t)
    if o == 'v': return x
    if o in ('+', '-', '*'): w = wide(t); return '(%s)((%s)%s %s (%s)%s)' % (t.n, w.n, a[0], o, w.n, a[1])
    if o in ('&', '|', '^'): return '(%s %s %s)' % (a[0], o, a[1]) if t is B else '(%s)(%s %s %s)' % (t.n, a[0], o, a[1])
    if o == '~': return '(%s)(~%s)' % (t.n, a[0])
    if o == 'neg': w = wide(t); return '(%s)(-(%s)%s)' % (t.n, w.n, a[0])
    if o == 'shl': w = wide(t); return '(%s)((%s)%s << (%s & %d))' % (t.n, w.n, a[0], a[1], t.b - 1)
    if o == 'shr': return '(%s)(%s >> (%s & %d))' % (t.n, a[0], a[1], t.b - 1)
    if o in ('<', '<=', '>', '>=', '==', '!='): return '(%s %s %s)' % (a[0], o, a[1])
    if o in ('&&', '||'): return '(%s %s %s)' % (a[0], o, a[1])
    if o == '!': return '(!%s)' % a[0]
    if o == '?': return '(%s)(%s ? %s : %s)' % (t.n, a[0], a[1], a[2])
    if o in ('/', '%'): return '(%s)(%s %s %s)' % (t.n, a[0], o, cst(x, t))
    if o in ('/v', '%v'): return '(%s)(%s %s (%s | (%s)1))' % (t.n, a[0], o[0], a[1], t.n)
    if o == 'cast': return '(%s)%s' % (t.n, a[0])
    if o == 'csat': return 'convert_%s_sat(%s)' % (t.n, a[0])
    if o in ('min', 'max', 'add_sat', 'sub_sat', 'hadd', 'rhadd', 'mul_hi', 'rotate', 'abs_diff', 'upsample', 'abs', 'clz', 'ctz', 'popcount', 'mad_hi', 'mad_sat', 'bitselect', 'bit_reverse'): return '%s(%s)' % (o, ', '.join(a))
    if o in ('mad24', 'mul24'): return '%s(%s & 0xffffffu, %s & 0xffffffu%s)' % (o, a[0], a[1], ', ' + a[2] if len(a) > 2 else '')
    if o == 'clamp': return 'clamp(%s, %s, %s)' % (a[0], cst(x[0], t), cst(x[1], t))
    if o == 'bfe': return 'bitfield_extract_%s(%s, %du, %du)' % ('signed' if t.s else 'unsigned', a[0], x[0], x[1])
    if o == 'bfi': return 'bitfield_insert(%s, %s, %du, %du)' % (a[0], a[1], x[0], x[1])
    if o == 'part': n = at.b // t.b; return 'as_%s%d(%s).s%x' % (t.n, n, a[0], x)
    if o == 'join': n = len(a); return 'as_%s((%s%d)(%s))' % (t.n, e.a[0].t.n, n, ', '.join(a))
    if o == 'swz': return 'as_%s(as_%s%d(%s).s%s)' % (t.n, x[0], len(x[1]), a[0], ''.join('%x' % k for k in x[1]))
    if o == 'dot': return 'dot%s_4x8packed_%s_%s(%s)' % ('_acc_sat' if len(a) == 3 else '', x, t.n, ', '.join(a))
    if o == 'arr': return '%s[%s & %d]' % (x[0], a[0], x[1] - 1)
    if o == 'load': return '((global const %s *)a)[%s & %d]' % (t.n, a[0], x - 1)
    if o == 'loadl': return '((global const %s *)a)[lid + %du]' % (t.n, x)
    if o == 'sgb': return 'sub_group_broadcast(%s, %du)' % (a[0], x)
    if o == 'sgs': return 'intel_sub_group_shuffle(%s, %s & %du)' % (a[0], a[1], x - 1)
    if o == 'sgx': return 'intel_sub_group_shuffle_xor(%s, %du)' % (a[0], x)
    if o == 'sgr': return 'sub_group_non_uniform_%s(%s)' % (x, a[0])
    if o == 'sgl': return 'sub_group_ballot(%s).s0' % a[0]
    if o == 'sgc': return 'sub_group_ballot_bit_count(sub_group_ballot(%s))' % a[0]
    if o == 'sgf': return 'sub_group_broadcast_first(%s)' % a[0]
    if o == 'sgq': return 'sub_group_clustered_%s(%s, %du)' % (x[0], a[0], x[1])
    if o == 'any': return '(sub_group_non_uniform_any(%s) != 0)' % a[0]
    if o == 'all': return '(sub_group_non_uniform_all(%s) != 0)' % a[0]
    raise KeyError(o)


# ------------------------------------------------------------- calculating
RED = {'add': lambda a, b: a + b, 'min': min, 'max': max, 'and': lambda a, b: a & b, 'or': lambda a, b: a | b, 'xor': lambda a, b: a ^ b, 'mul': lambda a, b: a * b}


def ident(op, t): return {'add': 0, 'or': 0, 'xor': 0, 'mul': 1, 'and': (1 << t.b) - 1 if not t.s else -1, 'min': hi(t), 'max': lo(t)}[op]


def ev(e, env):
    o, t, x = e.op, e.t, e.x
    if o == 'c': return full(int(x), t.b)
    if o == 'v': return env[x]
    if o == 'loadl': b = t.b; i = [(k + x) * (b // 8) for k in range(L)]; d = env['#in']; return np.array([int.from_bytes(d[k:k + b // 8], 'little') for k in i], dtype=U64)
    if o in ('?', '&&', '||'):                                               # C runs only the side it needs: matters for lanes which take part in subgroup functions
        m0 = env['#mask']; c = ev(e.a[0], env); n = c != 0; env['#mask'] = m0 & (~n if o == '||' else n); a1 = ev(e.a[1], env)
        if o == '?': env['#mask'] = m0 & ~n; a2 = ev(e.a[2], env); env['#mask'] = m0; return np.where(n, a1, a2)
        env['#mask'] = m0; return c & a1 if o == '&&' else c | a1
    a = [ev(k, env) for k in e.a]; b = t.b; A = a[0]; at = e.a[0].t
    if o == '+': return W(A + a[1], b)
    if o == '-': return W(A - a[1], b)
    if o == '*': return W(A * a[1], b)
    if o == '&': return A & a[1]
    if o == '|': return A | a[1]
    if o == '^': return A ^ a[1]
    if o == '~': return W(~A, b)
    if o == 'neg': return W(U64(0) - A, b)
    if o == 'shl': return W(A << (a[1] & U64(b - 1)), b)
    if o == 'shr': k = a[1] & U64(b - 1); return W(SX(A, b) >> k.astype(np.int64), b) if t.s else A >> k
    if o in ('<', '<=', '>', '>=', '==', '!='):
        p, q = (SX(A, at.b), SX(a[1], at.b)) if at.s else (A, a[1])
        return {'<': p < q, '<=': p <= q, '>': p > q, '>=': p >= q, '==': p == q, '!=': p != q}[o].astype(U64)
    if o == '&&': return A & a[1]
    if o == '||': return A | a[1]
    if o == '!': return A ^ U64(1)
    if o == '?': return np.where(A != 0, a[1], a[2])
    if o in ('/', '%', '/v', '%v'):
        n = num(A, t); d = [int(SX(full(x, b), b)[0]) if t.s else x & ((1 << b) - 1)] * L if o in ('/', '%') else [k for k in num(a[1] | U64(1), t)]; r = []
        for p, q in zip(n, d): z = abs(p) // abs(q); z = -z if (p < 0) != (q < 0) else z; r.append(z if o[0] == '/' else p - z * q)
        return arr(r, b)
    if o == 'cast': return W(SX(A, at.b), b) if at.s else A & msk(b)
    if o == 'csat': return sat(num(A, at), t)
    n = [num(v, k.t) for v, k in zip(a, e.a)] if o not in ('part', 'join', 'swz', 'arr', 'load', 'loadl', 'sgb', 'sgs', 'sgx', 'sgf') else None
    if o == 'min': return arr([min(p, q) for p, q in zip(*n)], b)
    if o == 'max': return arr([max(p, q) for p, q in zip(*n)], b)
    if o == 'clamp': l, h = (int(SX(full(k, b), b)[0]) if t.s else k & ((1 << b) - 1) for k in x); return arr([min(max(p, l), h) for p in n[0]], b)
    if o == 'add_sat': return sat([p + q for p, q in zip(*n)], t)
    if o == 'sub_sat': return sat([p - q for p, q in zip(*n)], t)
    if o == 'hadd': return arr([(p + q) >> 1 for p, q in zip(*n)], b)
    if o == 'rhadd': return arr([(p + q + 1) >> 1 for p, q in zip(*n)], b)
    if o == 'mul_hi': return arr([(p * q) >> b for p, q in zip(*n)], b)
    if o == 'mad_hi': return arr([((p * q) >> b) + r for p, q, r in zip(*n)], b)
    if o == 'mad_sat': return sat([p * q + r for p, q, r in zip(*n)], t)
    if o == 'mul24': return arr([(p & 0xffffff) * (q & 0xffffff) for p, q in zip(*n)], b)
    if o == 'mad24': return arr([(p & 0xffffff) * (q & 0xffffff) + r for p, q, r in zip(*n)], b)
    if o == 'abs': return arr([abs(p) for p in n[0]], b)
    if o == 'abs_diff': return arr([abs(p - q) for p, q in zip(*n)], b)
    if o == 'rotate': return arr([(int(p) << (int(k) % b)) | (int(p) >> ((b - int(k) % b) % b)) if int(k) % b else int(p) for p, k in zip(A, a[1])], b)
    if o == 'upsample': return W((A << U64(at.b)) | a[1], b)
    if o == 'clz': return arr([b - int(p).bit_length() for p in A], b)
    if o == 'ctz': return arr([b if not p else (int(p) & -int(p)).bit_length() - 1 for p in A], b)
    if o == 'popcount': return arr([bin(int(p)).count('1') for p in A], b)
    if o == 'bitselect': return (A & ~a[2] & msk(b)) | (a[1] & a[2])
    if o == 'bit_reverse': return arr([int(format(int(p), '0%db' % b)[::-1], 2) for p in A], b)
    if o == 'bfe':
        off, c = x
        if not c: return full(0, b)
        r = (A >> U64(off)) & msk(c); return W(SX(r, c), b) if t.s else r
    if o == 'bfi': off, c = x; m = U64((((1 << c) - 1) << off) & ((1 << b) - 1)); return (A & ~m) | (W(a[1] << U64(off), b) & m)
    if o == 'part': return (A >> U64(b * x)) & msk(b)
    if o == 'join': r = full(0, b); w = at.b; return np.bitwise_or.reduce([v << U64(w * k) for k, v in enumerate(a)])
    if o == 'swz': w = BYN[x[0]].b; return np.bitwise_or.reduce([((A >> U64(w * s)) & msk(w)) << U64(w * k) for k, s in enumerate(x[1])])
    if o == 'dot':
        r = []
        for k in range(L):
            z = 0
            for j in range(4):
                p, q = (int(A[k]) >> 8 * j) & 255, (int(a[1][k]) >> 8 * j) & 255
                if x[0] == 's' and p > 127: p -= 256
                if x[1] == 's' and q > 127: q -= 256
                z += p * q
            r.append(z + (n[2][k] if len(a) == 3 else 0))
        return sat(r, t) if len(a) == 3 else arr(r, b)
    if o == 'arr': m = env[x[0]]; return m[(A & U64(x[1] - 1)).astype(int), np.arange(L)]
    if o == 'load': i = (A & U64(x - 1)).astype(int) * (b // 8); d = env['#in']; return np.array([int.from_bytes(d[k:k + b // 8], 'little') for k in i], dtype=U64)
    sg, m = env['#sg'], env['#mask']
    if o == 'sgb': return np.array([A[k // sg * sg + x] for k in range(L)], dtype=U64)
    if o == 'sgs': return np.array([A[k // sg * sg + (int(a[1][k]) & (x - 1))] for k in range(L)], dtype=U64)
    if o == 'sgx': return np.array([A[k // sg * sg + (k % sg ^ x)] for k in range(L)], dtype=U64)
    r = full(0, b)
    for g in range(0, L, sg):
        on = [k for k in range(g, g + sg) if m[k]]
        if not on: continue
        if o == 'sgf':
            for k in on: r[k] = A[on[0]]
        elif o == 'sgl' or o == 'sgc':
            v = sum(1 << (k - g) for k in on if A[k])
            for k in on: r[k] = v if o == 'sgl' else bin(v).count('1')
        elif o == 'any' or o == 'all':
            v = (any if o == 'any' else all)(bool(A[k]) for k in on)
            for k in on: r[k] = int(v)
        elif o == 'sgq':
            f = RED[x[0].split('_')[-1]]
            for c in range(g, g + sg, x[1]):
                p = [k for k in on if c <= k < c + x[1]]
                if p:
                    v = num(A, at); z = v[p[0]]
                    for k in p[1:]: z = f(z, v[k])
                    for k in p: r[k] = z & ((1 << b) - 1)
        else:
            kind, op = x.rsplit('_', 1); f = RED[op]; v = num(A, at); z = ident(op, t)
            if kind == 'reduce':
                for k in on: z = f(z, v[k])
                for k in on: r[k] = z & ((1 << b) - 1)
            else:
                for k in on:
                    if kind == 'scan_exclusive': r[k] = z & ((1 << b) - 1)
                    z = f(z, v[k])
                    if kind == 'scan_inclusive': r[k] = z & ((1 << b) - 1)
    return r


# -------------------------------------------------------------- statements
class St:
    """kinds: set(var, e)  aset(arr, i, e)  out(slot, e)  if(e, A, B)  for(var, n, A)  break(e)  cont(e)  switch(e, cases)"""
    __slots__ = ('k', 'x', 'e', 'b')
    def __init__(s, k, x=None, e=None, b=()): s.k, s.x, s.e, s.b = k, x, e, [list(z) for z in b]


def text(p, ind='   '):
    r = []
    for s in p:
        if s.k == 'set': r.append('%s%s = %s;' % (ind, s.x, show(s.e)))
        elif s.k == 'aset': r.append('%s%s[%s & %d] = %s;' % (ind, s.x[0], show(s.e[0]), s.x[1] - 1, show(s.e[1])))
        elif s.k == 'out': r.append('%s((global %s *)(r + %d))[lid] = %s;' % (ind, s.e.t.n, 64 * s.x, show(s.e)))
        elif s.k == 'if':
            r.append('%sif (%s) {' % (ind, show(s.e))); r += text(s.b[0], ind + '   ')
            if s.b[1]: r.append(ind + '} else {'); r += text(s.b[1], ind + '   ')
            r.append(ind + '}')
        elif s.k == 'for': r.append('%sfor (uint %s = 0u; %s < %s; %s++) {' % (ind, s.x, s.x, show(s.e), s.x)); r += text(s.b[0], ind + '   '); r.append(ind + '}')
        elif s.k == 'break': r.append('%sif (%s) break;' % (ind, show(s.e)))
        elif s.k == 'cont': r.append('%sif (%s) continue;' % (ind, show(s.e)))
        elif s.k == 'switch':
            r.append('%sswitch (%s & %du) {' % (ind, show(s.e), s.x[0] - 1))
            for v, fall, body in zip(s.x[1], s.x[2], s.b): r.append('%s%s:' % (ind, 'default' if v < 0 else 'case %du' % v)); r += text(body, ind + '   '); r += [] if fall else [ind + '   break;']
            r.append(ind + '}')
    return r


class Loop:
    def __init__(s): s.brk = np.zeros(L, bool); s.con = np.zeros(L, bool)


def run(p, env, m, loop=None):
    """returns lanes which are still going on after this list"""
    for s in p:
        if loop is not None: m = m & ~loop.brk & ~loop.con
        env['#mask'] = m
        if s.k == 'set': v = ev(s.e, env); env[s.x] = np.where(m, v, env[s.x])
        elif s.k == 'aset':
            i = (ev(s.e[0], env) & U64(s.x[1] - 1)).astype(int); v = ev(s.e[1], env); a = env[s.x[0]].copy(); w = np.nonzero(m)[0]; a[i[w], w] = v[w]; env[s.x[0]] = a
        elif s.k == 'out':
            v = ev(s.e, env); n = s.e.t.b // 8; o = env['#out']
            for k in np.nonzero(m)[0]: q = 256 * s.x + int(k) * n; o[q:q + n] = int(v[k]).to_bytes(n, 'little')
        elif s.k == 'if': c = ev(s.e, env) != 0; run(s.b[0], env, m & c, loop); run(s.b[1], env, m & ~c, loop)
        elif s.k == 'break': c = ev(s.e, env) != 0; loop.brk |= m & c
        elif s.k == 'cont': c = ev(s.e, env) != 0; loop.con |= m & c
        elif s.k == 'for':
            l = Loop(); go = m.copy(); env[s.x] = np.where(m, U64(0), env.get(s.x, full(0, 32))); g = 0
            while True:
                env['#mask'] = go; go = go & ((env[s.x] < ev(s.e, env)))
                if not go.any() or g > 64: break
                g += 1; run(s.b[0], env, go, l); go = go & ~l.brk; l.con[:] = False
                env[s.x] = np.where(go, W(env[s.x] + U64(1), 32), env[s.x])
        elif s.k == 'switch':
            v = ev(s.e, env) & U64(s.x[0] - 1); act = np.zeros(L, bool); taken = np.zeros(L, bool); hasd = -1 in s.x[1]
            for c in s.x[1]: taken |= (v == U64(c)) if c >= 0 else False
            for c, fall, body in zip(s.x[1], s.x[2], s.b):
                act = act | (m & ((v == U64(c)) if c >= 0 else ~taken)); run(body, env, act, loop)
                if not fall: act = np.zeros(L, bool)


# --------------------------------------------------------------- generator
class Gen:
    def __init__(g, seed, sg=None, ops=None, nosub=False, small=False, skip=()):
        g.r = random.Random(seed); g.seed = seed; r = g.r
        g.sg = sg or r.choice((16, 32)); g.vars = []; g.arrs = []; g.loops = 0; g.nl = 0; g.outs = 0; g.uni = True; g.skip = set(skip)
        g.types = r.sample(ALL, r.choice((2, 3, 4, 8)));
        if not any(t.b == 32 for t in g.types): g.types.append(UI)
        g.subgroups = not nosub and r.random() < 0.5; g.arrays = r.random() < 0.35; g.div = r.random() < 0.3; g.deep = r.choice((1, 2, 2, 3)); g.special = r.random()
        g.body = []; g.decl = []
        for k in range(r.randint(2, 6)): t = r.choice(g.types); g.vars.append(('v%d' % k, t)); g.decl.append(('v%d' % k, t, E('loadl', t, (), 32 * r.randrange(4))))
        if g.arrays:
            for k in range(r.choice((1, 2))): g.arrs.append(('p%d' % k, r.choice(g.types), r.choice((2, 4, 8, 16))))
        if small: g.deep = r.choice((2, 3, 3, 4)); g.vars = g.vars[:3]; g.decl = g.decl[:3]; g.arrs = g.arrs if r.random() < 0.3 else []
        g.body = g.block(r.randint(1, 3) if small else r.randint(3, 9), 2 if small else 0)
        for n, t in g.vars: g.body.append(St('out', g.slot(), E('v', t, (), n)))
    def slot(g): g.outs += 1; return g.outs - 1
    def k(g, t):
        r = g.r; c = r.random(); b = t.b
        if c < 0.35: return r.choice((0, 1, 2, 3, 4, 5, 7, 8, 15, 16, 31, 32, 63, 255, 256))
        if c < 0.6: return (1 << r.randrange(b)) + r.choice((-1, 0, 0, 1))
        if c < 0.75: return -r.choice((1, 2, 3, 4, 8, 16, 128, 255))
        return r.getrandbits(b)
    def leaf(g, t):
        r = g.r; c = [v for v in g.vars if v[1] is t]
        if c and r.random() < 0.75: return E('v', t, (), r.choice(c)[0])
        if r.random() < 0.35: return E('c', t, (), g.k(t))
        if r.random() < 0.5 and g.vars: v = r.choice(g.vars); return E('cast', t, [E('v', v[1], (), v[0])]) if v[1] is not t else E('v', t, (), v[0])
        return E('loadl', t, (), 32 * r.randrange(8))
    def cond(g, d):
        r = g.r; c = r.random()
        if d <= 0 or c < 0.65: t = r.choice(g.types); return E(r.choice(('<', '<=', '>', '>=', '==', '!=')), B, [g.ex(t, d - 1), g.ex(t, d - 1) if r.random() < 0.6 else E('c', t, (), g.k(t))])
        if c < 0.75: return E('!=', B, [E('&', UI, [g.ex(UI, d - 1), E('c', UI, (), 1 << r.randrange(6))]), E('c', UI, (), 0)])
        if c < 0.93:
            q = g.cond(d - 1); u = g.uni; g.uni = False; e = E(r.choice(('&&', '||')), B, [q, g.cond(d - 1)]); g.uni = u; return e
        if g.subgroups and c < 0.96: return E(r.choice(('any', 'all')), B, [g.cond(d - 1)])
        return E('!', B, [g.cond(d - 1)])
    def ex(g, t, d):
        for _ in range(20):
            e = g.ex1(t, d)
            if not g.skip or not g.known(e): return e
        return g.leaf(t)
    def known(g, e): return e.op in g.skip or e.op + ':' + e.t.n in g.skip or any(e.op + '(' + a.op + ')' in g.skip for a in e.a)
    def ex1(g, t, d):
        r = g.r
        if d <= 0 or r.random() < 0.08: return g.leaf(t)
        x = lambda tt=t: g.ex(tt, d - 1)
        c = r.random()
        if c < 0.30: return E(r.choice('++-*&|^'), t, [x(), x() if r.random() < 0.7 else E('c', t, (), g.k(t))])
        if c < 0.38: return E(r.choice(('shl', 'shr')), t, [x(), E('c', UI, (), r.randrange(t.b)) if r.random() < 0.7 else x(UI)])
        if c < 0.41: return E(r.choice(('~', 'neg')), t, [x()])
        if c < 0.50:
            q = g.cond(d - 1); u = g.uni; g.uni = False; e = E('?', t, [q, x(), x()]); g.uni = u; return e
        if c < 0.56: o = r.choice([q for q in g.types + ALL if q is not t]); return E('cast', t, [x(o)])
        if c < 0.60: o = r.choice([q for q in g.types + ALL]); return E('csat', t, [x(o)])
        if c < 0.70: return E(r.choice(('min', 'max', 'add_sat', 'sub_sat', 'hadd', 'rhadd')), t, [x(), x()])
        if c < 0.72: l, h = sorted((g.k(t), g.k(t)), key=lambda k: int(SX(full(k, t.b), t.b)[0]) if t.s else k & ((1 << t.b) - 1)); return E('clamp', t, [x()], (l, h))
        if c < 0.745: return E(r.choice(('mul_hi', 'mul_hi', 'mad_hi')), t, [x(), x(), x()][:r.choice((2, 3))]) if False else (E('mul_hi', t, [x(), x()]) if t.s or r.random() < 0.6 else E('mad_hi', t, [x(), x(), x()]))
        if c < 0.755: return E('mad_sat', t, [x(), x(), x()])
        if c < 0.775: return E('rotate', t, [x(), E('c', t, (), r.randrange(t.b)) if r.random() < 0.6 else x()])
        if c < 0.80: return E(r.choice(('clz', 'ctz', 'popcount')), t, [x()])
        if c < 0.82 and not t.s: o = SGN[t]; return E('abs', t, [x(o)]) if r.random() < 0.5 else E('abs_diff', t, [x(o), x(o)] if r.random() < 0.5 else [x(), x()])
        if c < 0.835: return E('bitselect', t, [x(), x(), x()])
        if c < 0.85: n = r.randrange(1, t.b + 1); f = r.randrange(t.b - n + 1); return E('bfe', t, [x()], (f, n)) if r.random() < 0.6 else E('bfi', t, [x(), x()], (f, n))
        if c < 0.855: return E('bit_reverse', t, [x()])
        if c < 0.885 and t.b < 64: q = r.choice([z for z in (US, UI, UL) if z.b > t.b]); return E('part', t, [x(q)], r.randrange(q.b // t.b))
        if c < 0.91 and t.b > 8: q = r.choice([z for z in ALL if z.b < t.b]); return E('join', t, [g.ex(q, d - 2) for _ in range(t.b // q.b)])
        if c < 0.92 and t.b > 8: q = r.choice([z for z in (UC, US, UI) if z.b < t.b]); n = t.b // q.b; return E('swz', t, [x()], (q.n, [r.randrange(n) for _ in range(n)]))
        if c < 0.93 and t.b > 8 and not t.s: q = BITS[(t.b // 2, 0)]; return E('upsample', t, [x(q), x(q)])
        if c < 0.94 and t.b == 32: k = r.choice(('uu',) if not t.s else ('ss', 'su', 'us')); return E('dot', t, [x(UI), x(UI)] + ([x()] if r.random() < 0.5 else []), k)
        if c < 0.955 and t is UI: return E(*r.choice((('mul24', t, [x(), x()]), ('mad24', t, [x(), x(), x()]))))
        if c < 0.965:
            K = 0
            while not K & ((1 << t.b) - 1) or (t.s and K & ((1 << t.b) - 1) == (1 << t.b) - 1): K = g.k(t)
            return E(r.choice('/%'), t, [x()], K)
        if c < 0.97 and g.div and not t.s: return E(r.choice(('/v', '%v')), t, [x(), x()])
        if c < 0.98: return E('load', t, [x(UI)], r.choice((16, 64, 256)))
        if g.arrs and c < 0.99:
            p = r.choice(g.arrs); e = E('arr', p[1], [x(UI)], (p[0], p[2])); return e if p[1] is t else E('cast', t, [e])
        if g.subgroups: return g.sub(t, d)
        return g.leaf(t)
    def sub(g, t, d):
        r = g.r; x = g.ex(t, d - 1); c = r.random()
        if g.uni and c < 0.25: return E('sgb', t, [x], r.randrange(g.sg))
        if g.uni and c < 0.5: return E('sgs', t, [x, g.ex(UI, d - 1)], g.sg)
        if g.uni and c < 0.55: return E('sgx', t, [x], r.randrange(g.sg))
        if c < 0.85: return E('sgr', t, [x], r.choice(('reduce', 'scan_inclusive', 'scan_exclusive')) + '_' + r.choice(('add', 'min', 'max', 'and', 'or', 'xor', 'mul')))
        if c < 0.9: return E('sgf', t, [x])
        if c < 0.94: return E('sgq', t, [x], ('reduce_' + r.choice(('add', 'min', 'max', 'and', 'or', 'xor')), r.choice((2, 4, 8, 16))))
        e = E(r.choice(('sgl', 'sgc')), UI, [g.cond(d - 1)]); return e if t is UI else E('cast', t, [e])
    def block(g, n, depth):
        r = g.r; o = []
        for _ in range(n):
            c = r.random(); D = g.deep
            if depth >= 3: c *= 0.7
            if c < 0.55: v = r.choice(g.vars); o.append(St('set', v[0], g.ex(v[1], D)))
            elif c < 0.62 and g.arrs: p = r.choice(g.arrs); o.append(St('aset', (p[0], p[2]), (g.ex(UI, 1), g.ex(p[1], D))))
            elif c < 0.66 and g.outs < 20: o.append(St('out', g.slot(), g.ex(r.choice(g.types), D)))
            elif c < 0.70 and g.subgroups and g.uni: v = r.choice(g.vars); o.append(St('set', v[0], g.sub(v[1], D)))
            elif c < 0.72 and g.loops: o.append(St(r.choice(('break', 'cont')), None, g.cond(1)))
            elif c < 0.88: u = g.uni; g.uni = False; o.append(St('if', None, g.cond(D), (g.block(r.randint(1, 3), depth + 1), g.block(r.randint(0, 2), depth + 1)))); g.uni = u
            elif c < 0.95:
                u = g.uni; g.uni = False; n_ = 'i%d' % g.nl; g.nl += 1; lim = E('c', UI, (), r.randint(1, 6)) if r.random() < 0.5 else E('&', UI, [g.ex(UI, 1), E('c', UI, (), r.choice((3, 7)))])
                # the bound must not change inside: keep it in a variable of its own
                bn = 'n%d' % g.nl; o.append(St('set', bn, lim)); g.decl.append((bn, UI, E('c', UI, (), 0))); g.loops += 1; g.vars.append((n_, UI)); b = g.block(r.randint(1, 3), depth + 1); g.vars.remove((n_, UI)); g.loops -= 1
                b = [s for s in b if not (s.k == 'set' and s.x == n_)]; g.fix(b, n_); o.append(St('for', n_, E('v', UI, (), bn), (b,))); g.uni = u
            elif g.special < 0.5:
                u = g.uni; g.uni = False; m = r.choice((4, 8)); cs = r.sample(range(m), r.randint(1, 3)) + ([-1] if r.random() < 0.6 else []); l = g.loops; g.loops = 0; o.append(St('switch', (m, cs, [r.random() < 0.2 for _ in cs[:-1]] + [False]), g.ex(UI, 1), [g.block(r.randint(1, 2), depth + 1) for _ in cs])); g.loops = l; g.uni = u
        return o
    def fix(g, b, n):
        for s in b:
            for z in s.b: z[:] = [q for q in z if not (q.k == 'set' and q.x == n)]; g.fix(z, n)


class Prog:
    """what is needed to print and to calculate: declarations, arrays, body"""
    def __init__(p, sg, decl, arrs, body, name='k'): p.sg, p.decl, p.arrs, p.body, p.name = sg, decl, arrs, body, name
    def cl(p, name=None):
        r = ['__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d)))' % p.sg, 'kernel void %s(global const uint *a, global uint *r) {' % (name or p.name), '   uint lid = (uint)get_local_id(0);']
        for n, t, e in p.decl: r.append('   %s %s = %s;' % (t.n, n, show(e)))
        for n, t, k in p.arrs: r.append('   %s %s[%d]; for (uint z = 0u; z < %du; z++) %s[z] = (%s)(z * 37u + lid);' % (t.n, n, k, k, n, t.n))
        return '\n'.join(r + text(p.body) + ['}', ''])
    def expect(p, data, prefill=0xee):
        env = {'#in': data, '#sg': p.sg, '#out': bytearray([prefill]) * (256 * 40), '#mask': np.ones(L, bool), 'lid': np.arange(L, dtype=U64)}
        for n, t, e in p.decl: env[n] = ev(e, env)
        for n, t, k in p.arrs: env[n] = np.array([[(z * 37 + l) & ((1 << t.b) - 1) for l in range(L)] for z in range(k)], dtype=U64)
        run(p.body, env, np.ones(L, bool)); return bytes(env['#out'])


def program(seed, **kw): g = Gen(seed, **kw); return Prog(g.sg, g.decl, g.arrs, g.body)


HEAD = '''#pragma OPENCL EXTENSION cl_khr_subgroups : enable
#pragma OPENCL EXTENSION cl_intel_subgroups : enable
#pragma OPENCL EXTENSION cl_intel_subgroups_char : enable
#pragma OPENCL EXTENSION cl_intel_subgroups_short : enable
#pragma OPENCL EXTENSION cl_intel_subgroups_long : enable
'''

if __name__ == '__main__':
    import sys
    p = program(int(sys.argv[1])); print(HEAD + p.cl()); d = np.random.RandomState(1).bytes(4096); print(p.expect(d)[:64].hex())
