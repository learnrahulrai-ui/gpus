#!/usr/bin/env python3
"""run.py DEVICE PART OF [FILTER]: real OpenCL programs through my build of Intel's compiler with "HIT" messages switched on.
Output: out/DEVICE-PART.txt, a line per file: project file | state | hits"""
import glob, os, re, subprocess, sys, time, shutil
D = '$R'; DEV, part, of = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); flt = sys.argv[4] if len(sys.argv) > 4 else ''; T0 = time.time(); LIM = float(os.environ.get('LIM', 1e9))
F = sorted(f for f in glob.glob(D + '/cl/**/*.cl', recursive=True) if flt in f)[part::of]; os.makedirs(D + '/out', exist_ok=True); log = D + '/out/%s-%d%s.txt' % (DEV, part, '-' + flt.replace('/', '_') if flt else ''); done = set(l.split(' | ')[0] for l in open(log)) if os.path.exists(log) else set()
def variants(f):
    d = os.path.dirname(f); I = '-I ' + d; p = f.split('/cl/')[1].split('/')[0]; b = os.path.basename(f)
    if p == 'hashcat':
        kern = 0 if '_a0' in b else 1 if '_a1' in b else 3 if '_a3' in b else 0; ex = 11 if re.search(r'_a[013]', b) else 10
        H = d if b.startswith('m') else d
        return ['-D KERNEL_STATIC -D INCLUDE_PATH=%s -D XM2S(x)=#x -D M2S(x)=XM2S(x) -D LOCAL_MEM_TYPE=1 -D VENDOR_ID=8 -D CUDA_ACCELCODE=0 ' % H + ' '.join('-D %s=0' % x for x in 'HAS_ADD HAS_ADDC HAS_SUB HAS_SUBC HAS_VADD HAS_VADDC HAS_VADD_CO HAS_VADDC_CO HAS_VSUB HAS_VSUBB HAS_VSUB_CO HAS_VSUBB_CO HAS_VPERM HAS_VADD3 HAS_VBFE HAS_BFE HAS_LOP3 HAS_MOV64 HAS_PRMT DGST_R0'.split()) + ' -D VECT_SIZE=1 -D DEVICE_TYPE=4 -D DGST_R1=3 -D DGST_R2=2 -D DGST_R3=1 -D DGST_ELEM=16 -D KERN_TYPE=0 -D ATTACK_EXEC=%d -D ATTACK_KERN=%d -D ATTACK_MODE=%d -D FIXED_LOCAL_SIZE=64 ' % (ex, kern, kern) + I]
    up = ' -I ' + os.path.dirname(d) + ' -I ' + os.path.dirname(os.path.dirname(d))
    if p == 'opencv':
        def base(cn, depth, T, T1, W, W1, F, F1):
            m = dict(cn=cn, depth=depth, T=T, T1=T1, srcT=T, dstT=T, srcT1=T1, dstT1=T1, WT=W, WT1=W1, workT=W, FT=F, ftype=F1, floatT=F, SRC_T=T, DST_T=T, srcT_C1=T1, dstT_C1=T1, scn=cn, dcn=cn, SCN=cn, DCN=cn, PIX_PER_WI_Y=1, BIDX=0, bidx=0, ROWS=8, COLS=8, LOCAL_SIZE=16, LSIZE0=16, LSIZE1=1, GRP_SIZEX=16, GRP_SIZEY=1, ksize=3, KSIZE=3, KERNEL_SIZE_X=3, KERNEL_SIZE_Y=3, radius=1, RADIUSX=1, RADIUSY=1, ANCHOR=1, ANCHOR_X=1, ANCHOR_Y=1, thresh=5, wdepth=4, kercn=cn, rowsPerWI=1, hdims=1, SHIFT=8, INTER_BITS=5, INTER_TAB_SIZE=32, convertToWT='convert_' + W, convertToDT='convert_' + T + ('_sat' if cn > 1 or depth < 5 else ''), convertToT='convert_' + T)
            return I + ' ' + ' '.join('-D %s=%s' % k for k in m.items()) + ' -D BORDER_REPLICATE -D HAVE_ROW -D OP_ADD -D UNARY_OP -D BINARY_OP -D INTER_LINEAR -D THRESH_BINARY -D CCORR -D RGB2BGR'
        return [base(4, 0, 'uchar4', 'uchar', 'int4', 'int', 'float4', 'float'), base(1, 3, 'short', 'short', 'int', 'int', 'float', 'float'), base(1, 0, 'uchar', 'uchar', 'int', 'int', 'float', 'float')]
    if p == 'arrayfire': return [I + ' -D T=%s -D Ti=%s -D To=%s -D Tk=%s -D Tv=%s -D CPLX=0 -D ZERO=0 -D dim=0 -D NDIMS=4 -D BATCH_SIZE=1 -D IS_CPLX=0 -D TYPE=%s -D SAMPLE_TYPE=float -D THREADS_PER_GROUP=64 -D THREADS_X=32 -D THREADS_Y=4 -D DIMX=32 -D GROUPS_PER_SET=32 -D binOp=ADD -D OP=ADD -D ADD_OP -D init=0 -D TWO=2' % ((t,) * 6) for t in ('int', 'short')]
    return [I + up, I + up + ' -cl-std=CL2.0 -D T=int -D TYPE=float -D WGS1=64 -D PRECISION=32']
w = D + '/tmp/%s-%d%s' % (DEV, part, flt.replace('/', '_')); L = open(log, 'a')
for f in F:
    n = f.split('/cl/')[1]
    if n in done: continue
    if time.time() - T0 > LIM: break
    st, hits = 'NOBUILD', {}
    for v in variants(f):
        shutil.rmtree(w, ignore_errors=True); os.makedirs(w)
        try: q = subprocess.run([D + '/mine.sh', DEV, f, w + '/o', '-options', '-w ' + v], capture_output=True, text=True, errors='replace', timeout=100, cwd=w)
        except subprocess.TimeoutExpired: st = 'TIMEOUT'; continue
        o = q.stdout + q.stderr
        for h in re.findall(r'^HIT ([\w-]+)(.*)$', o, re.M): hits[h[0]] = hits.get(h[0], 0) + 1
        if glob.glob(w + '/o/*.bin'): st = 'OK'; break
        e = re.search(r'error: [^\n]*', o); st = 'NOBUILD ' + (e.group(0)[:90] if e else 'rc %d' % q.returncode)
    L.write('%s | %s | %s\n' % (n, st, ' '.join('%s:%d' % k for k in sorted(hits.items())) or '-')); L.flush()
print('part', part, 'done', len(F), 'files, seconds %.0f' % (time.time() - T0))
