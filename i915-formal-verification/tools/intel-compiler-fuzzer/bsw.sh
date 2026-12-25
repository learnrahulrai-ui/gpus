#!/bin/bash
# bsw.sh: is a byte swap inside "if" done in place without a spare register?
cd S/igcx; for v in ${V:-u2404 deb240 ppa conda arch}; do for d in ${D:-skl icllp tgllp adlp mtl-u dg2 pvc lnl bmg ptl}; do dd=$d; [ $v = u2404 ] && [ $d = mtl-u ] && dd=mtl; for k in sw16 sw32; do
 l=$(./lst.sh $v $dd t/$k.cl 2>/dev/null); r=$(echo "$l" | python3 -c "
import re,sys
t=sys.stdin.read(); m=[(a,int(b),c,int(d)) for a,b,c,d in re.findall(r'mov \(\d+\|M\d+\)\s+(r\d+)\.(\d+)<\d>:ub\s+(r\d+)\.(\d+)<[\d;,]+>:ub', t)]
if not t.strip(): print('no build'); sys.exit()
bad=any(x[0]==x[2]==y[0]==y[2] and x[1]==y[3] and x[3]==y[1] for i,x in enumerate(m) for y in m[i+1:i+4])
print('IN PLACE, data lost' if bad else 'other registers' if m else 'no byte moves')"); printf '%-7s %-6s %-5s %s\n' $v $d $k "$r"; done; done; done
