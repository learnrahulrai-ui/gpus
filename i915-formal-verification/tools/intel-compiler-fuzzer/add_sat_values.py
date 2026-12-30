import os, struct, tempfile, fuzz, glob, re, subprocess
S='__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))\nkernel void k(global const %s *a, global %s *r) { uint i = get_local_id(0); r[i] = add_sat(a[i], %s); }\n'
V=[-5,7,0,1,-1,1000,-1000,1<<40,-(1<<40),(1<<62)-1,1<<62,(1<<63)-1,-(1<<62),-(1<<62)-1,-(1<<63),3]
sat=lambda x,b:max(-(1<<b-1),min((1<<b-1)-1,x))
for ty,b in (('long',64),('int',32),('short',16)):
    for e in ('a[i]','a[i + 32]'):
        for ver in ('arch','ppa','conda','deb240'):
            os.environ['IGC']=ver; W=[sat(v,b) for v in V]; f={64:'q',32:'i',16:'h'}[b]; Y=W if e=='a[i]' else W[3:]+W[:3]
            data=struct.pack('<32%s'%f,*(W*2))+struct.pack('<32%s'%f,*(Y*2)); data+=b'\0'*(4096-len(data))
            with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
                K,err=fuzz.comp('bmg',S%(ty,ty,e),d,'')
                fuzz.execute('bmg',[('k',K['k'],b'\0'*2048)],data,d,('-a','-o',d+'/result.bin')); o=struct.unpack('<16%s'%f,open(d+'/result.bin','rb').read()[:16*b//8])
            R=[sat(x+y,b) for x,y in zip(W,Y)]; bad=[(x,g,w) for x,g,w in zip(W,o,R) if g!=w]
            print('%-6s %-10s %-7s wrong %2d of 16'%(ty,e,ver,len(bad)), '; '.join('add_sat(%d) gives %d, right %d'%q for q in bad[:3]))
