# foz.py <file.foz> <out dir>: unpack a Fossilize database (SPIR-V modules, pipeline descriptions as JSON)
import sys, struct, zlib, os, json
def words(b):
    out=[]; v=0; s=0
    for c in b:
        v|=(c&0x7f)<<s
        if c&0x80: s+=7
        else: out.append(v&0xffffffff); v=0; s=0
    return out
f=open(sys.argv[1],'rb').read(); o=sys.argv[2]; os.makedirs(o,exist_ok=True)
assert f[:12]==b'\x81FOSSILIZEDB', f[:16]
p=16; n={}
while p+56<=len(f):
    name=f[p:p+40].decode(); size,fmt,crc,raw=struct.unpack('<4I',f[p+40:p+56]); d=f[p+56:p+56+size]; p+=56+size
    if len(d)<size: break
    if fmt==2: d=zlib.decompress(d)
    tag=int(name[:24],16); h=name[24:]; n[tag]=n.get(tag,0)+1
    if tag==4:
        i=d.index(b'\0'); j=json.loads(d[:i]); m=j['shaderModules']; k=list(m)[0]; q=m[k]
        w=words(d[i+1+q['varintOffset']:i+1+q['varintOffset']+q['varintSize']]) if 'varintOffset' in q else None
        assert w and w[0]==0x07230203 and len(w)*4==q['codeSize'],(q,len(w))
        open(o+'/'+h+'.spv','wb').write(struct.pack('<%dI'%len(w),*w))
    else:
        open(o+'/%d_%s.json'%(tag,h),'wb').write(d.rstrip(b'\0'))
print(os.path.basename(sys.argv[1]),{ {0:'app',1:'sampler',2:'set layout',3:'pipeline layout',4:'module',5:'render pass',6:'graphics',7:'compute',9:'raytracing'}.get(k,k):v for k,v in sorted(n.items())})
