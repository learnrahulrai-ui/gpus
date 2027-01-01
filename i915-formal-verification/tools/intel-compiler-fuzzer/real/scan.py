#!/usr/bin/env python3
"""scan.py VERSION DEVICE PART OF : real kernels -> Intel's compiler -> machine code -> byte swaps done in place"""
import sys, os, re, glob, subprocess, shutil, time
sys.path.insert(0, '..'); import zebin
V, DEV, part, of = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); D = os.path.dirname(os.path.abspath(__file__)); R = D + '/../arch/x/usr'
P = {'tgllp': '12p1', 'adlp': '12p1', 'dg2': '12p71', 'bmg': '2', 'lnl': '2'}[DEV]; H = D + '/x/usr/share/hashcat/OpenCL'
def inplace(code, w):
    open(w, 'wb').write(code); t = subprocess.run([R + '/lib/ld-linux-x86-64.so.2', '--library-path', R + '/lib', R + '/bin/iga64', '-p=' + P, '-d', w], capture_output=True, text=True).stdout; hits = []; total = 0; live = {}
    for n, l in enumerate(t.splitlines()):
        m = re.search(r'mov \((\d+)\|M\d+\)\s+(r\d+)\.(\d+)<(\d)>:ub\s+(r\d+)\.(\d+)<\d+;1,0>:ub', l)
        if not m: continue
        x, d, di, st, s, si = m.groups(); di, si = int(di), int(si); total += 1
        k = (d, x)
        if d == s and (d, si, di, x) in live and n - live[(d, si, di, x)] < 40: hits.append((d, di, si, n))       # byte di was copied to si before, now si is copied back: old si lost
        if d == s: live[(d, di, si, x)] = n
        else: [live.pop(q) for q in list(live) if q[0] == d]
    return hits, total
files = sorted(glob.glob(H + '/m*.cl')) if len(sys.argv) < 6 else [H + '/' + f for f in open(sys.argv[5]).read().split()]
files = files[part::of]; ok = bad = 0; t0 = time.time(); log = open(D + '/out/%s-%s-%d.txt' % (V, DEV, part), 'a')
done = set(l.split()[0] for l in open(log.name)) if os.path.exists(log.name) else set()
for f in files:
    b = os.path.basename(f)
    if b in done: continue
    kern = 0 if '_a0' in b else 1 if '_a1' in b else 3 if '_a3' in b else 0; ex = 11 if re.search(r'_a[013]', b) else 10
    defs = 'KERNEL_STATIC INCLUDE_PATH=%s XM2S(x)=#x M2S(x)=XM2S(x) LOCAL_MEM_TYPE=1 VENDOR_ID=8 CUDA_ACCELCODE=0 HAS_ADD=0 HAS_ADDC=0 HAS_SUB=0 HAS_SUBC=0 HAS_VADD=0 HAS_VADDC=0 HAS_VADD_CO=0 HAS_VADDC_CO=0 HAS_VSUB=0 HAS_VSUBB=0 HAS_VSUB_CO=0 HAS_VSUBB_CO=0 HAS_VPERM=0 HAS_VADD3=0 HAS_VBFE=0 HAS_BFE=0 HAS_LOP3=0 HAS_MOV64=0 HAS_PRMT=0 VECT_SIZE=1 DEVICE_TYPE=4 DGST_R0=0 DGST_R1=3 DGST_R2=2 DGST_R3=1 DGST_ELEM=16 KERN_TYPE=0 ATTACK_EXEC=%d ATTACK_KERN=%d ATTACK_MODE=%d FIXED_LOCAL_SIZE=64' % (H, ex, kern, kern)
    w = D + '/pp/%s-%s-%d' % (V, DEV, part); shutil.rmtree(w, ignore_errors=True); os.makedirs(w); p = subprocess.run(['clang-18', '-E', '-P', '-x', 'cl', '-cl-std=CL2.0', '-cl-no-stdinc', '-Xclang', '-cl-ext=-cl_khr_fp64', '-I', H] + ['-D' + x for x in defs.split(' ')] + [f, '-o', w + '/k.cl'], capture_output=True, text=True)
    if p.returncode: log.write('%s PREPROCESS %s\n' % (b, p.stderr.strip().split('\n')[0][:120])); log.flush(); continue
    try: q = subprocess.run([D + '/../ocl.sh', DEV, w + '/k.cl', w + '/o', '-options', '-cl-std=CL2.0 -w'], capture_output=True, text=True, env=dict(os.environ, IGC=V, OCT='100'), timeout=120)
    except subprocess.TimeoutExpired: log.write('%s TIMEOUT\n' % b); log.flush(); continue
    bins = glob.glob(w + '/o/*.bin')
    if not bins: e = [x for x in (q.stdout + q.stderr).split('\n') if 'error' in x.lower()]; log.write('%s NOBUILD %s\n' % (b, (e or ['?'])[0][:160])); log.flush(); continue
    r = []; tot = 0
    for n, k in zebin.kernels(open(bins[0], 'rb').read()).items():
        h, t = inplace(k['code'], w + '/c'); tot += t
        if h: r.append('%s:%d' % (n, len(h)))
    log.write('%s OK bytemoves %d inplace %s\n' % (b, tot, ' '.join(r) or '-')); log.flush()
