"""XMRig's generated math block, unchanged, executed on the model; right answers calculated in python from same source lines"""
import sys, re; sys.path.insert(0, '.'); from body import table
G = 'real/rot/gen/src-%d.cl'; M = 0xffffffff
def block(p):
    s = open(G % p).read(); a = s.index('uint32_t data;\n') + len('uint32_t data;\n'); b = s.index('// consume global load data'); return [l.strip() for l in s[a:b].split('\n') if re.match(r'\s*(mix\[|data|offset)', l)]
CD = lambda o: (o * 2246822519 + 3266489917) & M
def py(lines):
    c = []
    for l in lines:
        l = l.rstrip(';'); l = l.replace('PROGPOW_CACHE_WORDS', '4096'); l = re.sub(r'c_dag\[offset\]', 'CD(offset)', l); d, e = l.split(' = ', 1); c.append('%s = (%s) & M' % (d, e))
    return compile('\n'.join(c), 'x', 'exec')
rot = lambda v, n: ((v << (n & 31)) | (v >> (32 - (n & 31)))) & M if n & 31 else v
E = {'M': M, 'CD': CD, 'ROTL32': lambda x, n: rot(x, n), 'ROTR32': lambda x, n: rot(x, 32 - n), 'mul_hi': lambda a, b: a * b >> 32, 'min': min, 'clz': lambda v: 32 - v.bit_length(), 'popcount': lambda v: bin(v).count('1')}
def case(p, keep):
    L = block(p); code = py(L)
    body = '''uint mix[32]; for (uint k = 0; k < 32; k++) mix[k] = (x + k) * 2654435761u ^ (y * (2u * k + 1u)); uint offset, data; ''' + ' '.join(L) + ' x = mix[%d]; r[i + 64] = mix[%d]; r[i + 128] = mix[%d]; r[i + 192] = mix[%d];' % keep
    def f(x, y):
        d = dict(E); d['mix'] = [((x + k) * 2654435761 & M) ^ (y * (2 * k + 1) & M) for k in range(32)]; exec(code, d); return tuple(d['mix'][k] for k in keep)
    return 'xmrig_%d' % p, 'uint', body, f
import gen
gen.HEAD = gen.HEAD + '#define ROTL32(x, n) rotate((x), (uint)(n))\n#define ROTR32(x, n) rotate((x), (uint)(32-n))\n#define PROGPOW_CACHE_WORDS 4096\n#define CDF(o) ((o) * 2246822519u + 3266489917u)\n'
cs = []
for p, keep in ((1000000, None), (1000001, (4, 9, 27, 2)), (1000002, None), (1000003, None)):
    L = block(p)
    if keep is None:
        # registers which receive data-rotated values, then fill with others
        t = [re.match(r'mix\[(\d+)\]', L[i + 1]).group(1) for i, l in enumerate(L) if re.search(r'% 32\)', l)]; keep = tuple(int(q) for q in t)[:4]; keep += tuple(k for k in range(32) if k not in keep)[:4 - len(keep)]
    n, ty, b, f = case(p, keep); cs.append((n, ty, b.replace('c_dag[offset]', 'CDF(offset)'), f))
table(cs, wide=14)
