import os, struct, tempfile, fuzz
H='#pragma OPENCL EXTENSION cl_khr_subgroups : enable\n#pragma OPENCL EXTENSION cl_intel_subgroups : enable\n#pragma OPENCL EXTENSION cl_khr_subgroup_clustered_reduce : enable\n#pragma OPENCL EXTENSION cl_khr_integer_dot_product : enable\n__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(%d))) kernel void k(global const uint *a, global uint *r) { uint i = get_local_id(0); uint c = a[i + 256]; %s }\n'
SW='(v << 24) | ((v << 8) & 0xff0000u) | ((v >> 8) & 0xff00u) | (v >> 24)'
C={
 'byte swap':('bmg',16,'uint v = a[i]; if (c & 1) { v = '+SW+'; r[i + 64] = c; } r[i] = v;','I'),
 'lost minus':('bmg',16,'int v = a[i]; if (c & 1) { short q = (short)v; v = -q; r[i + 64] = 1 - q; } r[i] = v;','i'),
 'clustered xor 2, lane 1 asleep':('bmg',16,'uint v = a[i]; if (c & 1) v = sub_group_clustered_reduce_xor(v, 2u); r[i] = v;','I'),
 'red blue':('bmg',16,'uint v = a[i]; if (c & 1) { v = as_uint(as_uchar4(v).zyxw); r[i + 64] = 1; } r[i] = v;','I'),
 'halves':('bmg',16,'ulong v = ((global const ulong *)a)[i]; if (c & 1) { v = as_ulong(as_uint2(v).yx ^ (uint2)(0x0f0f0f0fu, c)); r[i + 128] = c; } ((global ulong *)r)[i] = v;','Q'),
 'refill':('bmg',16,'ulong v = ((global const ulong *)a)[i]; for (uint n = 0; n < (c & 3u); n++) v = (v << 32) | a[i + n + 128]; ((global ulong *)r)[i] = v;','Q'),
 'byte product':('dg2',16,'char x = ((global const char *)a)[i]; char y = x * 3; r[i] = (int)(y / 4);','i'),
 'dot':('dg2',16,'r[i] = dot_4x8packed_ss_int(a[i], (uint)((global const ushort *)(a + 64))[i]);','i'),
 'broadcast, 32 lanes':('bmg',32,'ulong v = ((global const ulong *)a)[i]; ((global ulong *)r)[i] = v ^ sub_group_broadcast(v, 0u);','Q'),
 'add_sat':('bmg',16,'long v = ((global const long *)a)[i]; ((global long *)r)[i] = add_sat(v, v);','q')}
A=[0]*1024
def setq(i,v): A[2*i]=v&0xffffffff; A[2*i+1]=(v>>32)&0xffffffff
import sys
for n,(dev,sg,body,f) in C.items():
    A=[0]*1024
    for i in range(32): A[256+i]=1
    if n=='byte swap': A[0]=0xAABBCCDD; A[1]=0x12345678
    elif n=='lost minus': A[0]=100; A[1]=7
    elif n.startswith('clus'): A[0]=5; A[1]=9; A[2]=3; A[3]=12; A[257]=0
    elif n=='red blue': A[0]=0xFF112233
    elif n=='halves': setq(0,0x1111111122222222)
    elif n=='refill': setq(0,0x1111111122222222); A[128]=0x33333333
    elif n=='byte product': A[0]=0x00000032|(0x64<<8)
    elif n=='dot': A[0]=0x00000201; A[64]=0x000003ff        # 1*(-1) + 2*3 = 5
    elif n.startswith('broad'): setq(0,5); setq(1,9); setq(16,100); setq(17,200)
    elif n=='add_sat': setq(0,-5&(1<<64)-1); setq(1,7)
    data=struct.pack('<1024I',*A); out=[]
    for ver in ('arch',):
        os.environ['IGC']=ver
        with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
            K,e=fuzz.comp(dev,H%(sg,body),d,'')
            if K is None: print(n,'no build',e[-200:]); continue
            fuzz.execute(dev,[('k',K['k'],b'\0'*2048)],data,d,('-a','-o',d+'/result.bin')); b=open(d+'/result.bin','rb').read(); z=struct.calcsize(f); v=struct.unpack('<%d%s'%(256//z,f),b[:256]); w=struct.unpack('<4i',b[256:272])
            h=(lambda q:hex(q)) if f in 'IQ' else str
            print('%-32s'%n, ver, dev, 'lane 0:',h(v[0]),'| lane 1:',h(v[1]),('| lane 16: '+h(v[16])+' 17: '+h(v[17])) if n.startswith('broad') else '', '| second output:' if n=='lost minus' else '', w[0] if n=='lost minus' else '')
print('right: swap 0xddccbbaa 0x78563412 ; minus -100 -99 ; clustered', 5, 9, '(lane 0 alone awake: 5, lane 1 keeps 9) ; redblue 0xff332211 ; halves', hex(((0x22222222^1)<<32)|(0x11111111^0x0f0f0f0f)), '; refill', hex((0x22222222<<32)|0x33333333), '; byte product (50*3=150 -> -106)/4 = -26, (100*3=300 -> 44)/4 = 11 ; dot', 1*-1+2*3, '; broadcast 0,', 5^9, 'lane 16', 100^5, '17', 200^5, '; add_sat -10 14')
