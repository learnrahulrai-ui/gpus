#!/bin/bash
# hc.sh VERSION DEVICE FILE: machine code of all kernels of a hashcat file
S=$I; f=$R/cl/hashcat/OpenCL/$3; o=$R/tmp/hc-$1-$2-$3; rm -rf $o; mkdir -p $o; O=$(F=$f python3 $R/opt.py)
cd $S; IGC=$1 OCT=110 ./ocl.sh $2 $f $o/o -options "-w $O" > $o/log 2>&1; cd $S; python3 - $o $2 <<'PY'
import sys, glob, subprocess; sys.path.insert(0, '.'); import zebin
o, d = sys.argv[1:3]; b = glob.glob(o + '/o/*.bin'); P = {'skl': '9', 'icllp': '11', 'tgllp': '12p1', 'adlp': '12p1', 'dg2': '12p71', 'mtl-u': '12p71', 'pvc': '12p72', 'bmg': '2', 'ptl': '3'}[d]
if not b: print(open(o + '/log').read()[-300:]); sys.exit(1)
for n, k in zebin.kernels(open(b[0], 'rb').read()).items():
    open(o + '/c', 'wb').write(k['code']); t = subprocess.run(['arch/x/usr/lib/ld-linux-x86-64.so.2', '--library-path', 'arch/x/usr/lib', 'arch/x/usr/bin/iga64', '-p=' + P, '-d', o + '/c'], capture_output=True, text=True).stdout; open(o + '/' + n + '.asm', 'w').write(t); print(n, 'simd', k['simd'], len(t.splitlines()), 'lines, byte moves', t.count(':ub '))
PY
