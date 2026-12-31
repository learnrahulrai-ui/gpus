"""tornadovm-1339.py COMPILER DEVICE FILE.cl: runs the program in the chip model.
Needs fuzz.py of ../intel-compiler-fuzzer beside it."""
import os, struct, subprocess, sys, tempfile, fuzz
v, dev = sys.argv[1], sys.argv[2]; os.environ['IGC'] = v; src = open(sys.argv[3]).read(); r = []
def rr(x, n): x &= 0xffffffff; n %= 32; q = (x >> n | x << (32 - n)) & 0xffffffff if n else x; return q - (1 << 32) if q >> 31 else q
with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
    K, err = fuzz.comp(dev, src, d)
    if K is None: print(v, dev, 'no build', err[-200:]); sys.exit()
    for x, n in ((127, 6), (1, 1), (0x12345678, 9)):
        want = struct.pack('<2q', rr(-x, n), rr(-x, n)); data = struct.pack('<2q', x, n)
        out = fuzz.execute(dev, [('k', K['k'], want)], data, d, ('-a', '-o', d + '/out')); got = struct.unpack('<2q', open(d + '/out', 'rb').read()[:16])
        r.append('%s %s -> %s %s (right: %s)' % (x, n, *got, rr(-x, n)) + ('' if 'model 0' in out else ' MODEL PROBLEM ' + out[-120:]))
print('%-8s %s simd%d: ' % (v, dev, K['k']['simd']) + ' | '.join(r))
