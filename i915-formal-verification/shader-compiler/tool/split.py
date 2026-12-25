# split.py <out dir> <prefix>: read INTEL_DEBUG=...,hex output, write one listing per shader
import sys,re,os
o,p=sys.argv[1:3]; os.makedirs(o,exist_ok=True); n=0; buf=[]
hexl=re.compile(rb'^[0-9a-f]{2} [0-9a-f]{2} [0-9a-f]{2} [0-9a-f]{2} '); end=re.compile(rb'^(?:(\S+) - )?(?:(\w+) )?SIMD(\d+) shader: ')
for l in sys.stdin.buffer:
    if hexl.match(l): buf.append(l); continue
    m=end.match(l)
    if m and buf:
        with open('%s/%s-%05d.asm'%(o,p,n),'wb') as f: f.write(b'; %s simd%s %s\n'%(m.group(2) or b'x',m.group(3),m.group(1) or p.encode())); f.writelines(buf)
        n+=1; buf=[]
print(p,n)
