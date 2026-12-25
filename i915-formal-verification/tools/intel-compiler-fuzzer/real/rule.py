"""words through hashcat's rule engine, compiled by VERSION for DEVICE, executed in the chip model"""
import sys, os, struct, subprocess, tempfile
I = '$I'; sys.path.insert(0, I); os.chdir(I); import fuzz
H = '$R/cl/hashcat/OpenCL'
W = ['password', 'correcthorse', 'hashcat', 'letmein123', 'qwertyuiop', 'iloveyou', 'dragonfly77', 'sunshine', 'abc', 'x', 'ab', 'trustno1', 'administrator', 'batterystaple', 'supercalifragilistic', 'monkey', 'football2024', 'shadow', 'masterpiece', 'whatever!!', 'a1b2c3d4e5', 'princess', 'starwars1977', 'mustang', 'basketball', 'thequickbrownfox', 'jumpsoverlazydog', 'zxcvbnm', 'q', 'welcome1', 'computer', 'internetexplorer']
RULE = {'r': lambda w: w[::-1], 'f': lambda w: w + w[::-1] if 2 * len(w) < 32 else w, 'u': str.upper, 'd': lambda w: w + w if 2 * len(w) < 32 else w, 'l': str.lower, ':': lambda w: w, 'c': lambda w: w[0].upper() + w[1:].lower()}
def go(ver, dev, rule):
    os.environ['IGC'] = ver; a = bytearray(4096)
    for i, w in enumerate(W): a[i * 32:i * 32 + len(w)] = w.encode(); struct.pack_into('<I', a, (256 + i) * 4, len(w))
    for i, c in enumerate(rule): struct.pack_into('<I', a, (512 + i) * 4, ord(c))
    want = bytearray([0xee]) * 2048; exp = []
    for i, w in enumerate(W):
        for c in rule: w = RULE[c](w)
        exp.append(w); want[i * 32:i * 32 + 32] = w.encode().ljust(32, b'\0'); struct.pack_into('<I', want, (256 + i) * 4, len(w))
    opt = subprocess.run([sys.executable, '$R/opt.py'], env=dict(os.environ, F=H + '/m00000_a0-optimized.cl'), capture_output=True, text=True).stdout.strip()
    with tempfile.TemporaryDirectory(dir='.') as d:
        K, err = fuzz.comp(dev, open('$R/rule.cl').read(), d, opt + ' -cl-std=CL2.0')
        if K is None: print(ver, dev, 'no build', err[-400:]); return
        k = K['k']; open(d + '/job', 'wb').write(fuzz.job([('k', k, bytes(want))], bytes(a))); p = subprocess.run(['./bin/clrun', '-p', fuzz.PLAT[dev], '-a', '-o', d + '/out', d + '/job'], capture_output=True, text=True); out = open(d + '/out', 'rb').read() if os.path.exists(d + '/out') else b''
    print('%s %s rule %s, %d lanes: %s' % (ver, dev, rule, k['simd'], (p.stdout + p.stderr).splitlines()[0][:110] if p.stdout + p.stderr else '?'))
    if out:
        bad = [(W[i], exp[i], out[i * 32:i * 32 + struct.unpack_from('<I', out, (256 + i) * 4)[0]].decode('latin1')) for i in range(32) if out[i * 32:i * 32 + 32] != want[i * 32:i * 32 + 32]]
        print('   wrong words: %d of 32' % len(bad))
        for w, e, o in bad[:int(os.environ.get('SHOW', 6))]: print('     %-22s want %-22s got %r' % (w, e, o))
if __name__ == '__main__':
    for v in sys.argv[1].split(','):
        for r in sys.argv[3].split(','): go(v, sys.argv[2], r)
