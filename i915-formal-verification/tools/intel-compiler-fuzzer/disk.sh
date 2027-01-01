#!/bin/bash
# disk.sh DEVICE FILE.cl : compile and print machine code
cd S/igcx; rm -rf t/dk; ./ocl.sh $1 $2 t/dk -options "-cl-std=CL3.0 -w" 2>&1 | grep -i 'error' ; python3 - <<'PY'
import zebin,glob
K=zebin.kernels(open(glob.glob('t/dk/*.bin')[0],'rb').read()); k=next(iter(K.values())); open('t/dk/k.text','wb').write(k['code'])
PY
R=$PWD/arch/x/usr; $R/lib/ld-linux-x86-64.so.2 --library-path $R/lib $R/bin/iga64 -p=2 -d t/dk/k.text 2>/dev/null | sed '/^L[0-9]*:$/{N;/0xF651FB50/Q}'
