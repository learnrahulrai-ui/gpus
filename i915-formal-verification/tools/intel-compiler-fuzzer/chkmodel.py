"""runs the kernels of check/igc-check.c (first work group) through Intel's compiler and the model"""
import re, os, struct, tempfile, subprocess, sys, fuzz, zebin
t = subprocess.run(['gcc', '-E', '-P', 'check/igc-check.c'], capture_output=True, text=True).stdout; T = []
for m in re.finditer(r'\{\s*"([SRBAMCPHKDLQ][\w-]*)"\s*,\s*((?:"(?:[^"\\\\]|\\\\.)*"\s*)+),\s*((?:"(?:[^"\\\\]|\\\\.)*"\s*)+),\s*(e_\w+)\s*,\s*(\d)\s*\}', t): T.append((m.group(1), ''.join(re.findall(r'"((?:[^"\\\\]|\\\\.)*)"', m.group(3))), m.group(4), int(m.group(5))))
assert len(T) == 37, [q[0] for q in T]
T = [q for q in T if q[3] != 2]          # the model has no pictures; for Q2 see imgsym.py
M = (1 << 64) - 1; x = 88172645463325252; X = []; Y = []
def nx():
    global x
    x ^= x << 13 & M; x ^= x >> 7; x ^= x << 17 & M; return x
for i in range(1024): X.append(nx()); Y.append(nx())
u = lambda v: v & 0xffffffff; rol = lambda v, k, b: ((v << k % b | v >> (b - k % b)) & ((1 << b) - 1)) if k % b else v
s32 = lambda v: int.from_bytes(struct.pack('<I', v), 'big'); si = lambda v: v - (1 << 32) if v >> 31 else v; sl = lambda v: v - (1 << 64) if v >> 63 else v
def sw4(x, y):
    v = [x, y, u(x + y), x ^ y]; v = [s32(q) for q in v] if y & 1 else v; return (v[0] << 32 | v[1]) + (v[2] << 32 | v[3]) & M
s16 = lambda v: ((v & 0xffff) ^ 0x8000) - 0x8000
M64 = (1 << 64) - 1
def refill(v, y):
    for n in range(y & 3): v = ((v << 32) & M64) | u(y >> (n + 2))
    return v
rb = lambda v: (v & 0xff00ff00) | ((v >> 16) & 0xff) | ((v & 0xff) << 16)
s8 = lambda v: ((v & 255) ^ 128) - 128; tdiv = lambda a, b: abs(a) // b * (1 if a >= 0 else -1)
F = {'e_pair': lambda i, g: ((X[2 * i + 1] >> 32 << 32 | X[2 * i] >> 32) + 1) & M64, 'e_pairc': lambda i, g: ((u(X[2 * i + 1]) << 32 | u(X[2 * i])) + 1) & M64, 'e_lbyte': lambda i, g: u(X[g + 4]) >> 8 & 255, 'e_lsub': lambda i, g: (Y[i] - X[g]) & M64, 'e_ldot': lambda i, g: u(sum(s8(X[g + 4] >> 8 * n) * s8(Y[i] >> 8 * n) for n in range(4))), 'e_b3d4': lambda i, g: u(tdiv(s8(X[i] * 3), 4)), 'e_bzero': lambda i, g: (256 if (X[i] * (Y[i] & 0xf0)) & 255 == 0 else 512) + ((X[i] * (Y[i] & 0xf0)) & 255), 'e_s3d4': lambda i, g: u(tdiv(((X[i] * 3 & 0xffff) ^ 0x8000) - 0x8000, 4)), 'e_dot': lambda i, g: u(s8(X[i]) * s8(Y[i]) + s8(X[i] >> 8) * s8(Y[i] >> 8)), 'e_rb': lambda i, g: rb(u(X[i])) if Y[i] & 1 else u(X[i]), 'e_hx': lambda i, g: (((X[i] >> 32) | (X[i] << 32)) & M64) ^ Y[i] if Y[i] & 1 else X[i], 'e_refill': lambda i, g: refill(X[i], Y[i]), 'e_min': lambda i, g: u(-s16(X[i])) if Y[i] & 1 else u(X[i]), 'e_msub': lambda i, g: u(Y[i] - s16(X[i])) if Y[i] & 1 else u(X[i]), 'e_clu': lambda i, g: u(X[i]) if not Y[i] & 1 else u(X[i]) ^ (u(X[i ^ 1]) if Y[i ^ 1] & 1 else 0), 'e_cluc': lambda i, g: u(X[i]) ^ u(X[i ^ 1]), 'e_sw4': lambda i, g: sw4(u(X[i]), u(Y[i])), 'e_sw32': lambda i, g: s32(u(X[i])) if Y[i] & 1 else u(X[i]), 'e_swc': lambda i, g: s32(u(X[i])), 'e_sw16': lambda i, g: ((X[i] & 255) << 8 | (X[i] >> 8 & 255)) if Y[i] & 1 else X[i] & 0xffff, 'e_ror': lambda i, g: rol(u(X[i]), u(32 - u(Y[i])), 32), 'e_ror2': lambda i, g: rol(u(X[i]), u(-u(Y[i])), 32),
     'e_rolneg': lambda i, g: rol(u(-u(X[i])), 7, 32), 'e_rolabs': lambda i, g: rol(u(abs(si(u(X[i])))), 7, 32), 'e_rolneg64': lambda i, g: rol(-X[i] & M, 7, 64), 'e_rol': lambda i, g: rol(u(X[i]), u(Y[i]), 32), 'e_xor': lambda i, g: X[i] ^ X[g], 'e_and': lambda i, g: X[i] & u(Y[g]), 'e_add': lambda i, g: X[i] + X[g] & M, 'e_asat': lambda i, g: max(-(1 << 63), min((1 << 63) - 1, 2 * sl(X[i]))) & M}
B = lambda b: struct.pack('<I', len(b)) + b; R = {}
T = [t for t in T if t[0] not in os.environ.get('NOT', '').split(',')]
data = struct.pack('<1024Q', *X) + struct.pack('<1024Q', *Y); cols = [(v, d, w) for v in os.environ.get('CV', 'ppa,arch,conda,deb240').split(',') for d in os.environ.get('CD', 'bmg,ptl').split(',') for w in (16, 32)]
for v, dev, w in cols:
    os.environ['IGC'] = v
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        src = '#pragma OPENCL EXTENSION cl_intel_subgroups : enable\n#pragma OPENCL EXTENSION cl_khr_integer_dot_product : enable\n'; items = []
        for n, e, f, sg in T: src += '__attribute__((reqd_work_group_size(64, 1, 1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void %s(global const ulong *X, global const ulong *Y, global ulong *R) { size_t i = get_global_id(0); ulong x = X[i], y = Y[i]; %s }\n' % (w, n.replace('-', '_'), e if e[0] == '{' else 'R[i] = ' + e + ';')
        K, err = fuzz.comp(dev, src, d)
        if K is None: print(v, dev, [l for l in err.splitlines() if "error" in l][:3]); continue
        for n, e, f, sg in T:
            k = K[n.replace('-', '_')]; end = max(int(a['offset']) + int(a['size']) for a in k['args']); ct = bytearray((end + 63) // 32 * 32 + 64)
            for a in k['args']:
                t, o, z = a['arg_type'], int(a['offset']), int(a['size'])
                if t in ('arg_bypointer', 'buffer_address') and z: ct[o:o + 8] = struct.pack('<Q', (0x100000000, 0x100000000 + 8192, 0x300000000)[int(a['arg_index'])])
                elif t in ('local_size', 'enqueued_local_size'): ct[o:o + 12] = struct.pack('<III', 64, 1, 1)
            inl = k['inline']; rem = max(0, (end - inl + 31) // 32 * 32); ind = bytes(ct[inl:inl + rem])
            for t in range(64 // k['simd']): ind += b''.join(struct.pack('<H', t * k['simd'] + i) for i in range(k['simd'])).ljust(int(k['pt'][0]['size']) if k['pt'] else 64, b'\0')
            want = bytearray([0xee]) * 16384
            for i in range(64):
                want[i * 8:i * 8 + 8] = struct.pack('<Q', F[f](i, i // w * w))
                if 'R[i + 1024] = (ulong)(uint)(1 - q)' in e and Y[i] & 1: want[(1024 + i) * 8:(1024 + i) * 8 + 8] = struct.pack('<Q', u(1 - s16(X[i])))
                if 'R[i + 1024] = (ulong)(uint)(100 - q)' in e and Y[i] & 1: want[(1024 + i) * 8:(1024 + i) * 8 + 8] = struct.pack('<Q', u(100 - s16(X[i])))
                if 'R[i + 1024] = y' in e and Y[i] & 1: want[(1024 + i) * 8:(1024 + i) * 8 + 8] = struct.pack('<Q', Y[i])
            items.append(B(n.encode()) + struct.pack('<II', k['simd'], k['grf']) + B(k['code']) + B(bytes(ct[:inl])) + B(ind + bytes(64)) + B(data) + B(bytes([0xee]) * 16384) + B(bytes(want)))
        open(d + '/j', 'wb').write(struct.pack('<I', len(items)) + b''.join(items)); o = subprocess.run(['bin/clrun', '-p', dev, '-w', '64', '-a', d + '/j'], capture_output=True, text=True).stdout
        for l in o.splitlines():
            q = l.split()
            if q and q[0] in [t[0] for t in T]: R[q[0], v, dev, w] = 'right' if q[1] == 'ok' else 'WRONG' if 'WRONG' in l else ' '.join(q[2:])[:12]
print('%-10s' % '', ' '.join('%-10s' % ('%s/%s' % (v, d)) for v, d, w in cols)); print('%-10s' % 'lanes', ' '.join('%-10d' % w for v, d, w in cols))
for n, *_ in T: print('%-10s' % n, ' '.join('%-10s' % R.get((n,) + c, '?') for c in cols))
