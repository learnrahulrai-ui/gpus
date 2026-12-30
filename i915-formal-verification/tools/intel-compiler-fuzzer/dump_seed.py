import sys, os; os.environ['SPACE'] = 'private'
import memz, subprocess, glob, shutil, oob
S = 'S/'   # work folder, ends with a slash
def dump(seed, ver, dev='bmg', src=None, tag=None):
    o = S + 't/dz-%s-%s' % (tag or seed, ver); shutil.rmtree(o, ignore_errors=True); os.makedirs(o); open(o + '/k.cl', 'w').write(src or memz.G(seed).cl('k%d' % seed))
    subprocess.run([S + 'ocl.sh', dev, o + '/k.cl', o + '/out', '-options', '-w -cl-std=CL3.0'], env=dict(os.environ, IGC=ver, IGC_ShaderDumpEnable='1', IGC_DumpToCustomDir=o), capture_output=True); return o
if __name__ == '__main__':
    for s in sys.argv[2].split(','):
        o = dump(int(s), sys.argv[1]); f = glob.glob(o + '/*.visaasm'); b = [x for q in f for x in oob.check(open(q).read())]; print(s, sys.argv[1], len(f), 'listing,', len(b), 'accesses outside of their variable'); [print('    ', x[0], x[1], 'in', x[2], 'size', x[3], 'bytes', x[4], '-', x[5], '|', ' '.join(x[6].split())[:110]) for x in b[:4]]
