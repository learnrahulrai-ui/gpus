import re,glob
D='S/t/rr/'; norm=lambda t: re.sub(r'\s+',' ',re.sub(r'\{[^}]*\}|//.*','',t)).strip()
pool=set()
for f in glob.glob(D+'*/*.asm')+glob.glob(D+'*/*.visaasm')+glob.glob('S/t/as1d/*.ll'):
    for l in open(f,errors='replace'): pool.add(norm(re.sub(r', !.*','',l)))
n=bad=0
for f in sorted(glob.glob('*-REPORT-FOR-INTEL.md')):
    if f.split('-REPORT')[0] in('ROTATE','LOST-LANE','PACKED-PAIR'): continue
    ins=False; lang=''
    for l in open(f):
        m=re.match(r'^```(\w*)\s*$',l)
        if m: ins=not ins; lang=m[1]; continue
        if not ins or lang in('c','cpp'): continue
        q=norm(re.sub(r'^\s*(vISA|final|afterUnification|optimized)\s+','',re.sub(r'<- .*','',l)))
        if not q or '...' in q: continue
        n+=1
        if q not in pool: bad+=1; print('NOT FOUND', f[:24], '|', q)
print(n,'quoted machine code lines,',n-bad,'found in real dumps,',bad,'not')
