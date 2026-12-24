#!/bin/bash
# rol.sh: for each compiler and chip, what became of  rotate(x, 32 - y)  and rotate(-x, 7)
cd S/igcx; mkdir -p t/v
cat > t/v/a.cl <<'CL'
__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void rotr(global const uint *a, global uint *r) { uint i = get_local_id(0); r[i] = rotate(a[i], 32u - a[i + 32]); }
CL
cat > t/v/b.cl <<'CL'
__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void rotn(global const uint *a, global uint *r) { uint i = get_local_id(0); r[i] = rotate(-a[i], 7u); }
CL
for v in ${V:-u2404 deb240 suse fedora conda arch}; do for d in ${D:-tgllp dg2 mtl-u lnl bmg ptl}; do for k in a b; do
  o=t/v/$v-$d-$k; rm -rf $o; IGC_ShaderDumpEnable=1 IGC_DumpToCustomDir=$PWD/$o.dump IGC=$v ./ocl.sh $d t/v/$k.cl $o -options "-w" > $o.log 2>&1
  b=$(ls $o/*.bin 2>/dev/null | head -1); if [ -z "$b" ]; then r="no ($(tail -1 $o.log | cut -c1-40))"; else r=$(python3 - $b $d <<'PY'
import sys, zebin, subprocess, re
K = zebin.kernels(open(sys.argv[1], 'rb').read()); c = next(iter(K.values()))['code']; open('t/v/k.text', 'wb').write(c); R = 'arch/x/usr'
p = {'tgllp': '12p1', 'dg2': '12p71', 'skl': '9', 'icllp': '11', 'adlp': '12p1', 'adls': '12p1', 'rkl': '12p1', 'rpls': '12p1', 'pvc': '12p72', 'mtl': '12p71', 'mtl-u': '12p71', 'mtl-h': '12p71', 'arl-h': '12p71', 'lnl': '2', 'bmg': '2', 'ptl': '3'}[sys.argv[2]]
t = subprocess.run([R + '/lib/ld-linux-x86-64.so.2', '--library-path', R + '/lib', R + '/bin/iga64', '-p=' + p, '-d', 't/v/k.text'], capture_output=True, text=True).stdout
l = [re.sub(r' +', ' ', x.split('{')[0]).strip() for x in t.splitlines()]; i = [k for k, x in enumerate(l) if re.search(r'\bro[lr]\b', x)]
if not i: print('no rol'); sys.exit()
x = l[i[0]]; src = re.findall(r'(-?)(r\d+)\.\d+<\d;\d,\d>:ud', x); neg = '-' in x.split(')')[1]
subs = [y for y in l[:i[0]] if re.search(r'\b(add|mov|sub)\b.*-r\d', y)]
print(('ror ' if ' ror' in ' ' + x or x.startswith('ror') else 'rol ') + ('minus kept' if neg else 'separate minus' if subs else 'MINUS LOST' if not re.search(r'\bror\b', x) else 'right'))
PY
); fi; printf '%-7s %-6s %-14s %s\n' $v $d "$([ $k = a ] && echo 'rot(x,32-y)' || echo 'rot(-x,7)')" "$r"; done; done; done
