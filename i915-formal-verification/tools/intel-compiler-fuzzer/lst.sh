#!/bin/bash
# lst.sh VERSION DEVICE FILE.cl : machine code of a kernel
cd S/igcx; rm -rf t/ls; IGC=$1 ./ocl.sh $2 $3 t/ls -options "-w" > t/ls.log 2>&1; b=$(ls t/ls/*.bin 2>/dev/null | head -1); [ -z "$b" ] && { tail -2 t/ls.log; exit 1; }
python3 -c "
import zebin; open('t/ls.text','wb').write(next(iter(zebin.kernels(open('$b','rb').read()).values()))['code'])"
case $2 in skl) p=9;; icllp) p=11;; tgllp|adls|adlp|rkl) p=12p1;; dg2|mtl*|arl*) p=12p71;; pvc) p=12p72;; bmg|lnl) p=2;; ptl) p=3;; esac
arch/x/usr/lib/ld-linux-x86-64.so.2 --library-path arch/x/usr/lib arch/x/usr/bin/iga64 -p=$p -d t/ls.text 2>/dev/null | sed 's/ *\/\/.*//' | grep -v '^ *$\|illegal\|null<1>:ud *0x'
