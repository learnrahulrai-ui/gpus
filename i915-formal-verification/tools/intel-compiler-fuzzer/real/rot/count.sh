#!/bin/bash
# count.sh VERSION DEVICE PERIOD : whole XMRig program -> machine code -> rotates by a register amount
cd S/igcx; w=real/rot/gen/o-$1-$2-$3; rm -rf $w; IGC=$1 OCT=110 ./ocl.sh $2 real/rot/gen/k-$3.cl $w -options "-cl-std=CL2.0 -w" > $w.log 2>&1; b=$(ls $w/*.bin 2>/dev/null | head -1); [ -z "$b" ] && { echo "$1 $2 $3 no build: $(grep -i error $w.log | head -1 | cut -c1-120)"; exit; }
python3 -c "
import zebin; open('$w.text','wb').write(next(iter(zebin.kernels(open('$b','rb').read()).values()))['code'])"
case $2 in adlp|tgllp) p=12p1;; dg2) p=12p71;; bmg|lnl) p=2;; esac
arch/x/usr/lib/ld-linux-x86-64.so.2 --library-path arch/x/usr/lib arch/x/usr/bin/iga64 -p=$p -d $w.text > $w.asm 2>/dev/null
L=$(grep -cE '\brol +\([0-9]+\|M[0-9]+\).*:ud +r[0-9.]+<[0-9;,]+>:ud +r[0-9.]+<[0-9;,]+>:ud' $w.asm); R=$(grep -cE '\bror +\([0-9]+\|M[0-9]+\).*:ud +r[0-9.]+<[0-9;,]+>:ud +r[0-9.]+<[0-9;,]+>:ud' $w.asm); S=$(grep -cE '\badd .* -r[0-9]+.*32|\bmov .* -r[0-9]' $w.asm)
printf 'period %s  %-7s %-5s source asks: right %s, left %s | machine code: right %s, left %s | separate minus: %s | lines %s\n' $3 $1 $2 $(grep -cE 'ROTR32\(mix\[[0-9]+\], mix\[[0-9]+\] % 32\)' real/rot/gen/src-$3.cl) $(grep -cE 'ROTL32\(mix\[[0-9]+\], mix\[[0-9]+\] % 32\)' real/rot/gen/src-$3.cl) $R $L $S $(grep -c '' $w.asm)
