#!/usr/bin/env python3
"""lane.py VERSIONS DEVICES [TYPES]: does an operation keep the lane number of a value taken from another lane?
Each kernel computes OP twice: with sub_group_broadcast(x, 4) (or shuffle) as one input, and with the same value read straight from memory. Both must agree."""
import os, sys, tempfile, re, numpy as np, gen, fuzz
from multiprocessing import Pool
B = {'uchar': 8, 'char': 8, 'ushort': 16, 'short': 16, 'uint': 32, 'int': 32, 'ulong': 64, 'long': 64, 'float': 32}
INT = '''A + B|A - B|A * B|A & B|A | B|A ^ B|A << (B & (T)7)|A >> (B & (T)7)|A << (T)3|A >> (T)3|mul_hi(A, B)|add_sat(A, B)|sub_sat(A, B)|hadd(A, B)|rhadd(A, B)|min(A, B)|max(A, B)|(T)abs_diff(A, B)|rotate(A, B)|rotate(A, (T)3)|(T)(A < B)|(T)(A == B)|A < B ? C : (T)7|A < (T)50 ? B : C|C < (T)50 ? A : B|mad_sat(A, B, C)|clamp(A, (T)3, (T)100)|clamp(A, B, C)|bitselect(A, B, C)|A * B + C|A * B - C|A + B + C|A + B - C|A - B - C|(A & B) | C|(A | B) & C|(A ^ B) & C|(A << (T)3) + B|(A >> (T)4) & (T)7|(T)popcount(A)|(T)clz(A)|(T)ctz(A)|(T)~A|(T)-A|(T)abs(A)|(T)convert_float(A)|(T)convert_uchar_sat(A)|(T)convert_char_sat(A)|(T)(uchar)A|(T)(char)A|A % (T)10|A / (T)10|A / (T)(B | (T)1)|(T)(A + (T)1)|(T)(A * (T)5)|(T)((A > (T)3) && (B < (T)60))'''
I32 = '''(T)(ushort)A|(T)(short)A|A >> 16|A >> 24|(A >> 8) & 0xff|(A >> 16) & 0xff|(A << 8) >> 24|(T)as_uchar4(A).s1|(T)as_char4(A).s2|(T)as_short2(A).s1|as_T(as_uchar4(A).s3210)|as_T(as_uchar4(A).s2103)|as_T(as_uchar4(A).s1032)|as_T(as_ushort2(A).s10)|as_T((uchar4)(as_uchar4(A).s0, as_uchar4(B).s1, as_uchar4(C).s2, (uchar)9))|as_T((uchar4)(as_uchar4(A).s2, as_uchar4(A).s1, as_uchar4(A).s0, (uchar)255))|as_T((ushort2)(as_ushort2(A).s1, as_ushort2(B).s0))|mul24((int)A, (int)B)|mad24((int)A, (int)B, (int)C)|(T)dot_acc_sat_4x8packed_ss_int((uint)A, (uint)B, (int)C)|(T)dot_4x8packed_uu_uint((uint)A, (uint)B)|(T)dot_4x8packed_su_int((uint)A, (uint)B)|(T)convert_short_sat(A)|(T)convert_ushort_sat(A)|(A & 0xff00ff) | (B & 0xff00ff00)|(A << 5) | (B >> 27)|(A << 5) | (A >> 27)|(T)((long)(int)A * (long)(int)B >> 32)|(T)(((ulong)(uint)A * (ulong)(uint)B + (ulong)(uint)C) >> 32)|(T)(((ulong)(uint)A << 32 | (ulong)(uint)B) >> 7)|(T)(mul_hi((uint)A, (uint)B) + (uint)C)|as_T(convert_float(as_uchar4(A).s1))|as_T(convert_float(as_uchar4(A)).s2)|(T)(A & 0xffff) * (T)(B & 0xffff)|(T)((short)A * (short)B)|(T)((ushort)A * (ushort)B + C)'''
I64 = '''(T)(uint)A|A >> 32|A << 32|(A >> 32) | (A << 32)|(T)(int)A|(A >> 8) & (T)0xff|(T)(A != (T)0)|A + (T)(uint)B|A - (T)(uint)B|(T)(uint)A * (T)(uint)B|(T)convert_double(A >> 12)|as_T(as_uint2(A).s10)|as_T(as_uchar8(A).s76543210)|A >> 40|(A >> 13) ^ B'''
FLT = '''A + B|A - B|A * B|A * B + C|A * B - C|C - A * B|fma(A, B, C)|mad(A, B, C)|min(A, B)|max(A, B)|fmin(A, B)|fabs(A)|-A|-fabs(A)|floor(A)|ceil(A)|rint(A)|trunc(A)|A - floor(A)|mix(A, B, C)|clamp(A, 0.0f, 1.0f)|clamp(A, B, C)|A < B ? C : 7.0f|C < 3.0f ? A : B|step(A, B)|sign(A)|copysign(A, B)|as_float(convert_int(A))|as_float(convert_int_sat(A))|as_float((uint)convert_uchar_sat(A))|as_float((int)convert_char_sat(A))|as_float((int)convert_short_sat(A))|convert_float(convert_half(A))|A + B + C|A * 0.5f + 0.25f|native_divide(A, B)|native_recip(A)|native_sqrt(A)|dot((float2)(A, B), (float2)(B, C))|ldexp(A, 3)|as_float(isgreater(A, B))|smoothstep(0.0f, 100.0f, A)'''
def ops(t):
    l = (FLT if t == 'float' else INT + ('|' + I32 if B[t] == 32 else '|' + I64 if B[t] == 64 else '')).replace('\n', '')
    # split at | which separates cases: marked by no spaces around it
    return [q for q in re.split(r'(?<! )\|(?! )', l) if q]
HEAD = '#pragma OPENCL EXTENSION cl_khr_subgroups : enable\n#pragma OPENCL EXTENSION cl_intel_subgroups : enable\n#pragma OPENCL EXTENSION cl_khr_integer_dot_product : enable\n#pragma OPENCL EXTENSION cl_khr_fp16 : enable\n#pragma OPENCL FP_CONTRACT OFF\n'
def kernels(t, how, sg):
    K = []
    for e in ops(t):
        for p in 'ABC':
            if not re.search(r'\b%s\b' % p, e): continue
            sub = lambda q: re.sub(r'\b([ABC])\b', lambda m: {'A': 'x', 'B': 'y', 'C': 'z'}[m.group(1)] if m.group(1) != p else q, e.replace('as_T', 'as_' + t).replace('(T)', '(%s)' % t))
            c = {'A': 0, 'B': 32, 'C': 64}[p]; src = {'A': 'x', 'B': 'y', 'C': 'z'}[p]; b = {'b': 'sub_group_broadcast(%s, 4)', 's': 'intel_sub_group_shuffle(%s, 4u)'}[how] % src
            ld = (lambda o: 'convert_float(((volatile global short *)a)[2 * (%s)]) * 0.25f' % o) if t == 'float' else (lambda o: '((volatile global %s *)a)[%s]' % (t, o))
            n = 'k%d' % len(K)
            K.append((n, e, p, '__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global %s *a, global uint *r) { uint i = get_local_id(0); %s x = %s, y = %s, z = %s, v = %s; %s w = %s; volatile global %s *s = (volatile global %s *)(r + 128), *q = (volatile global %s *)(r + 256); s[i] = %s; q[i] = %s; volatile global %s *su = (volatile global %s *)s, *qu = (volatile global %s *)q; uint same = su[i] == qu[i]; su[i] = (%s)0xeeeeeeeeeeeeeeeeul; qu[i] = (%s)0xeeeeeeeeeeeeeeeeul; r[i] = same; }\n' % (
                sg, n, t, t, ld('i'), ld('i + 32'), ld('i + 64'), ld('i / %d * %d + 4 + %d' % (sg, sg, c)), t, b, t, t, t, sub('w'), sub('v'), INTOF[t], INTOF[t], INTOF[t], INTOF[t], INTOF[t])))
    return K
INTOF = {t: 'u' + t if t in ('char', 'short', 'int', 'long') else 'uint' if t == 'float' else t for t in B}
def part(a):
    v, dev, sg, t, how, k, m = a; os.environ['IGC'] = v; K = kernels(t, how, sg)[k::m]; data = bytes(np.random.RandomState(7).bytes(4096)); want = b'\1\0\0\0' * 32 + b'\xee' * (2048 - 128); R = {}
    def go(Q):
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
            C, err = fuzz.comp(dev, HEAD + ''.join(q[3] for q in Q), d, '')
            if C is None:
                if len(Q) == 1: R[Q[0][1], Q[0][2]] = 'no build'; return
                go(Q[:len(Q) // 2]); go(Q[len(Q) // 2:]); return
            o = fuzz.execute(dev, [(q[0], C[q[0]], want) for q in Q], data, d, ('-a',)); D = {}
            for l in o.splitlines():
                w = l.split()
                if w: D[w[0]] = 'ok' if len(w) > 1 and w[1] == 'ok' else 'WRONG' if 'WRONG' in l else 'model'
            for q in Q: R[q[1], q[2]] = D.get(q[0], '?')
    go(K); return a, R
if __name__ == '__main__':
    V, D = sys.argv[1].split(','), sys.argv[2].split(','); TY = sys.argv[3].split(',') if len(sys.argv) > 3 else ['uint', 'int', 'ulong', 'long', 'ushort', 'short', 'uchar', 'char', 'float']; how = os.environ.get('HOW', 'b'); SG = [int(q) for q in os.environ.get('SG', '16').split(',')]
    M = 3; J = [(v, d, s, t, how, k, M) for v in V for d in D for s in SG for t in TY for k in range(M)]
    with Pool(4) as p: X = p.map(part, J, chunksize=1)
    T = {}
    for (v, d, s, t, h, k, m), R in X:
        for (e, q), r in R.items(): T.setdefault((t, e, q), {})['%s/%s/%d' % (v, d, s)] = r
    cols = ['%s/%s/%d' % (v, d, s) for v in V for d in D for s in SG]; n = {}
    print('%-7s %-62s %s  %s' % ('type', 'operation', 'lane value is', ' '.join('%-12s' % c for c in cols)))
    for (t, e, q), r in T.items():
        for c in cols: n[c, r.get(c, '?')] = n.get((c, r.get(c, '?')), 0) + 1
        if 'WRONG' in r.values(): print('%-7s %-62s %-12s  %s' % (t, e, q, ' '.join('%-12s' % r.get(c, '?') for c in cols)))
    for c in cols: print('#', c, {k[1]: x for k, x in n.items() if k[0] == c})
