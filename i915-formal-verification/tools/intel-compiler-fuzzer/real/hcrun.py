"""hcrun.py VERSION DEVICE RULES [file]: hashcat's real, unchanged MD5 kernel m00000_s04 (words + rules, one hash), compiled by VERSION, executed in the chip model.
For each word: its MD5 after the rule is given as the hash to find.  Does hashcat's program find it?"""
import sys, os, struct, subprocess, tempfile, hashlib
from importlib.machinery import SourceFileLoader as _S
MD4 = _S('md4', '$R/md4.py').load_module().md4
HASH = os.environ.get('HASH', 'md5')
I = '$I'; sys.path.insert(0, I); os.chdir(I); import fuzz, zebin
from importlib.machinery import SourceFileLoader
R = SourceFileLoader('rule', '$R/rule.py').load_module(); W, RULE = R.W, R.RULE
if os.environ.get('LEN'): W = [('correcthorsebatterystaplewar'[:n] if n else 'x') for n in range(min(28, 32))]
H = '$R/cl/hashcat/OpenCL/'; ver, dev, rules = sys.argv[1], sys.argv[2], sys.argv[3].split(','); f = sys.argv[4] if len(sys.argv) > 4 else ('m01000_a0-optimized.cl' if HASH == 'ntlm' else 'm00000_a0-optimized.cl'); KN = ('m01000_s04' if HASH == 'ntlm' else 'm00000_s04')
os.environ['IGC'] = ver; os.environ['OCT'] = '110'; BASE = 0x300000000
opt = subprocess.run([sys.executable, '$R/opt.py'], env=dict(os.environ, F=H + f), capture_output=True, text=True).stdout.strip()
C = '$R/tmp/hcrun-%s-%s-%s' % (ver, dev, KN); os.makedirs(C, exist_ok=True)
if not os.path.exists(C + '/k.bin') or os.environ.get('NEW'):
    p = subprocess.run([I + '/ocl.sh', dev, H + f, C + '/o', '-options', '-w -cl-intel-greater-than-4GB-buffer-required ' + opt], capture_output=True, text=True); b = [x for x in os.listdir(C + '/o') if x.endswith('.bin')] if os.path.isdir(C + '/o') else []
    if not b: sys.exit('no build ' + p.stdout[-300:])
    open(C + '/k.bin', 'wb').write(open(C + '/o/' + b[0], 'rb').read())
B = open(C + '/k.bin', 'rb').read(); k = zebin.kernels(B)[KN]; S = zebin.sections(B); const = S.get('.data.const', b'')
mem = bytearray(); at = {}
def put(name, data): at[name] = len(mem); mem.extend(data); mem.extend(bytes(-len(mem) % 256 + 256))
pws = bytearray(260 * 32)
for i, w in enumerate(W): pws[260 * i:260 * i + len(w)] = w.encode(); struct.pack_into('<I', pws, 260 * i + 256, len(w))
rb = b''.join(b''.join(struct.pack('<I', ord(c)) for c in r).ljust(128, b'\0') for r in rules)
put('pws', pws); put('rules', rb + bytes(128)); put('digest', bytes(64)); put('plains', bytes(64 * 32)); put('shown', bytes(64)); put('return', bytes(64))
put('param', struct.pack('<11I', 0, 0, 0, 0, 0, 1, len(rules), 1, 0, 0, 0).ljust(48, b'\0') + struct.pack('<QQ', 0, 32)); put('const', const + bytes(64)); put('none', bytes(65536))
ptr = {0: 'pws', 1: 'rules', 14: 'plains', 15: 'digest', 16: 'shown', 19: 'return', 24: 'param'}
end = max(int(a['offset']) + int(a['size']) for a in k['args']); ct = bytearray((end + 63) // 32 * 32 + 64); unk = set()
for a in k['args']:
    t, o, z = a['arg_type'], int(a['offset']), int(a['size'])
    if t == 'arg_bypointer' and z == 8: ct[o:o + 8] = struct.pack('<Q', BASE + at[ptr.get(int(a['arg_index']), 'none')])
    elif t == 'const_base': ct[o:o + 8] = struct.pack('<Q', BASE + at['const'])
    elif t == 'private_base_stateless': ct[o:o + 8] = struct.pack('<Q', 0x500000000)
    elif t in ('local_size', 'enqueued_local_size'): ct[o:o + 12] = struct.pack('<III', 32, 1, 1)
    elif t in ('global_id_offset', 'buffer_offset'): pass
    else: unk.add(t + a.get('addrmode', ''))
inl = k['inline']; rem = max(0, (end - inl + 31) // 32 * 32); ind = bytes(ct[inl:inl + rem])
for t in range(32 // k['simd']): ind += b''.join(struct.pack('<H', t * k['simd'] + i) for i in range(k['simd'])).ljust(int(k['pt'][0]['size']), b'\0')
code = bytearray(k['code']); M = lambda x: struct.pack('<I', len(x)) + x
IV = (0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476)  # MD5 and MD4 share these four init words
dgst = (lambda q: MD4(q.encode('utf-16-le'))) if HASH == 'ntlm' else (lambda q: hashlib.md5(q.encode()).digest())
def ask(word, ri):                                                             # returns list of (word index, rule index) the program reports
    r = rules[ri]; q = word
    for c in r: q = RULE[c](q)
    d = [(x - y) & 0xffffffff for x, y in zip(struct.unpack('<4I', dgst(q)), IV)]; m = bytearray(mem); m[at['digest']:at['digest'] + 16] = struct.pack('<4I', *d)
    return q, M(KN.encode()) + struct.pack('<II', k['simd'], k['grf']) + M(bytes(code)) + M(bytes(ct[:inl])) + M(ind + bytes(64)) + M(bytes(4096)) + M(bytes(m)) + M(bytes(m))
print('%s %s, %d lanes%s' % (ver, dev, k['simd'], ' UNKNOWN ARGS %s' % unk if unk else ''))
for ri, r in enumerate(rules):
    miss = []; err = set()
    with tempfile.TemporaryDirectory(dir='.') as dd:
        procs = []
        for i, w in enumerate(W):
            q, j = ask(w, ri); open(dd + '/j%d' % i, 'wb').write(struct.pack('<I', 1) + j); procs.append((i, w, q, subprocess.Popen(['./bin/clrun', '-p', fuzz.PLAT[dev], '-a', '-o', dd + '/o%d' % i, dd + '/j%d' % i], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)))
            if len(procs) % 4 == 0: [p.wait() for *_, p in procs]
        for i, w, q, p in procs:
            t = p.communicate()[0]
            if 'MODEL' in t or 'DECODE' in t: err.add(t.splitlines()[0][:200]); continue
            o = open(dd + '/o%d' % i, 'rb').read(); n = struct.unpack_from('<I', o, at['return'])[0]; hit = [struct.unpack_from('<QI', o, at['plains'] + 32 * z) for z in range(min(n, 8))]
            if (i, ri) not in hit and not any(W[g] and True and (lambda x: x == q)(__import__('functools').reduce(lambda a, c: RULE[c](a), rules[l], W[g])) for g, l in hit if g < 32 and l < len(rules)): miss.append((w, q))
    print('  rule "%s": %d of 32 passwords found, %d missed%s' % (r, 32 - len(miss) - (32 if err else 0), len(miss), '  MODEL: %s' % err if err else ''))
    for w, q in miss[:int(os.environ.get('SHOW', 5))]: print('       missed: %s  (from word %s)' % (q, w))
