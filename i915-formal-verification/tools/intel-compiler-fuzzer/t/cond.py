import sys, os, subprocess, glob, re; sys.path.insert(0, '.'); import zebin
SW = lambda v: '(({0} << 24) | (({0} << 8) & 0xff0000u) | (({0} >> 8) & 0xff00u) | ({0} >> 24))'.format(v)
D = 'S/igcx'; R = D + '/arch/x/usr'
def gen(n, flag, after, extra=''):
    b = ''.join('uint x%d = a[i * %d + %d]; ' % (k, n, k) for k in range(n)); s = ''.join('x%d = %s; ' % (k, SW('x%d' % k)) for k in range(n)); o = ''.join('r[i * %d + %d] = x%d; ' % (n, k, k) for k in range(n)) if after == 'store' else 'uint h = 5; ' + ''.join('h = h * 31 + x%d; ' % k for k in range(n)) + 'r[i] = h; '
    return 'kernel void k(global const uint *a, global const uint *b, global uint *r, uint big) { size_t i = get_global_id(0); %s if (%s) { %s%s} %s}\n' % (b, flag, s, extra, o)
def test(src, v, dev):
    open(D + '/t/c1.cl', 'w').write(src); o = D + '/t/c1o'; subprocess.run('rm -rf ' + o, shell=True); subprocess.run([D + '/ocl.sh', dev, D + '/t/c1.cl', o], env=dict(os.environ, IGC=v), capture_output=True); b = glob.glob(o + '/*.bin')
    if not b: return 'nobuild'
    c = next(iter(zebin.kernels(open(b[0], 'rb').read()).values()))['code']; open(D + '/t/c1.t', 'wb').write(c); p = {'adlp': '12p1', 'tgllp': '12p1', 'dg2': '12p71', 'bmg': '2', 'lnl': '2'}[dev]
    t = subprocess.run([R + '/lib/ld-linux-x86-64.so.2', '--library-path', R + '/lib', R + '/bin/iga64', '-p=' + p, '-d', D + '/t/c1.t'], capture_output=True, text=True).stdout; live = {}; hit = 0; tot = 0
    for l in t.splitlines():
        m = re.search(r'mov \((\d+)\|M\d+\)\s+(r\d+)\.(\d+)<\d>:ub\s+(r\d+)\.(\d+)<\d+;1,0>:ub', l)
        if m:
            x, d, di, s, si = m.groups(); tot += 1
            if d == s: hit += (d, si, di, x) in live; live[(d, di, si, x)] = 1
    return 'DATA LOST' if hit else 'ok, jump removed' if not re.search(r'\b(if|goto|jmpi)\b', t) else 'ok'
print('%-46s' % 'swap inside if, value used afterwards', ' '.join('%-18s' % (v + ' ' + d) for v, d in (('u2404', 'adlp'), ('ppa', 'adlp'), ('ppa', 'lnl'), ('arch', 'bmg'))))
for n in (1, 2, 3, 4, 8, 16):
    for f, fn in (('b[i] & 1', 'flag differs per item'), ('big', 'flag same for all')):
        print('%-46s' % ('%d numbers, %s' % (n, fn)), ' '.join('%-18s' % test(gen(n, f, 'store'), v, d) for v, d in (('u2404', 'adlp'), ('ppa', 'adlp'), ('ppa', 'lnl'), ('arch', 'bmg'))))
