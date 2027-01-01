# writes matrix.ptx: how a number is loaded  x  which piece of it is used. Right answers: see right() in run.py
LOAD = {'u8': 'ld.SPACE.u8 %r1,[%rd1];', 's8': 'ld.SPACE.s8 %r1,[%rd1];', 'u16': 'ld.SPACE.u16 %r1,[%rd1];', 's16': 'ld.SPACE.s16 %r1,[%rd1];', 'u32': 'ld.SPACE.u32 %r1,[%rd1];'}
USE = {'upper half': 'mov.b32 {%rs8,%rs9},%r1; cvt.u32.u16 %r9,%rs9;', 'lower half': 'mov.b32 {%rs8,%rs9},%r1; cvt.u32.u16 %r9,%rs8;', 'upper half, signed': 'mov.b32 {%rs8,%rs9},%r1; cvt.s32.s16 %r9,%rs9;',
 'upper half != 0': 'mov.b32 {%rs8,%rs9},%r1; setp.ne.s16 %p1,%rs9,0; selp.u32 %r9,1,0,%p1;', 'byte 2 of upper half': 'mov.b32 {%rs8,%rs9},%r1; and.b16 %rs7,%rs9,255; cvt.u32.u16 %r9,%rs7;', 'byte 3 of upper half': 'mov.b32 {%rs8,%rs9},%r1; shr.u16 %rs7,%rs9,8; cvt.u32.u16 %r9,%rs7;',
 'byte 1 of lower half': 'mov.b32 {%rs8,%rs9},%r1; shr.u16 %rs7,%rs8,8; cvt.u32.u16 %r9,%rs7;', 'bfe 16,16': 'bfe.u32 %r9,%r1,16,16;', 'bfe 16,8': 'bfe.u32 %r9,%r1,16,8;', 'bfe 24,8': 'bfe.u32 %r9,%r1,24,8;', 'bfe 8,8': 'bfe.u32 %r9,%r1,8,8;', 'bfe 8,16': 'bfe.u32 %r9,%r1,8,16;', 'bfe 12,8': 'bfe.u32 %r9,%r1,12,8;',
 'shr 16': 'shr.u32 %r9,%r1,16;', 'shr 24': 'shr.u32 %r9,%r1,24;', 'shr 16, u8': 'shr.u32 %r8,%r1,16; and.b32 %r9,%r8,255;', 'shr 8, u8': 'shr.u32 %r8,%r1,8; and.b32 %r9,%r8,255;', 'shr 16, cvt u16': 'shr.u32 %r8,%r1,16; cvt.u16.u32 %rs7,%r8; cvt.u32.u16 %r9,%rs7;', 'sar 16': 'shr.s32 %r9,%r1,16;',
 'sum of halves': 'mov.b32 {%rs8,%rs9},%r1; cvt.u32.u16 %r7,%rs8; cvt.u32.u16 %r8,%rs9; add.s32 %r9,%r7,%r8;', 'halves swapped': 'mov.b32 {%rs8,%rs9},%r1; mov.b32 %r9,{%rs9,%rs8};', 'prmt upper': 'prmt.b32 %r9,%r1,0,0x4432;', 'bytes reversed': 'prmt.b32 %r9,%r1,0,0x0123;'}
LOAD64 = {t: LOAD[t].replace('%r1', '%rd5') for t in LOAD}; LOAD64['u64'] = 'ld.SPACE.u64 %rd5,[%rd1];'
USE64 = {'64: upper 32': 'mov.b64 {%r8,%r9},%rd5;', '64: lower 32': 'mov.b64 {%r9,%r8},%rd5;', '64: shr 32': 'shr.u64 %rd6,%rd5,32; cvt.u32.u64 %r9,%rd6;', '64: piece 1 of 4': 'mov.b64 {%r8,%r7},%rd5; mov.b32 {%rs8,%rs9},%r8; cvt.u32.u16 %r9,%rs9;', '64: piece 2 of 4': 'mov.b64 {%r8,%r7},%rd5; mov.b32 {%rs8,%rs9},%r7; cvt.u32.u16 %r9,%rs8;', '64: piece 3 of 4': 'mov.b64 {%r8,%r7},%rd5; mov.b32 {%rs8,%rs9},%r7; cvt.u32.u16 %r9,%rs9;'}
H = '.reg .b16 %rs<10>; .reg .b32 %r<12>; .reg .b64 %rd<12>; .reg .pred %p<4>; ld.param.u64 %rd1,[p]; ld.param.u64 %rd2,[o]; mov.u32 %r10,%tid.x; mul.wide.u32 %rd3,%r10,8; add.s64 %rd1,%rd1,%rd3; mul.wide.u32 %rd4,%r10,4; add.s64 %rd2,%rd2,%rd4;'
o = ['.version 7.0', '.target sm_75', '.address_size 64', '.shared .align 8 .b8 sh[2048];']; names = []
def add(title, body): names.append(title); o.append('.visible .entry m%d(.param .u64 p, .param .u64 o) { %s %s st.global.u32 [%%rd2],%%r9; ret; }' % (len(names) - 1, H, body))
SH = 'ld.global.u64 %rd7,[%rd1]; mov.u64 %rd8,sh; add.s64 %rd1,%rd8,%rd3; st.shared.b64 [%rd1],%rd7; '
for sp in ('global', 'shared'):
    for L, U in ((LOAD, USE), (LOAD64, USE64)):
        for t, l in L.items():
            for u, c in U.items(): add('%s|%s|%s' % (sp, t, u), (SH if sp == 'shared' else '') + l.replace('SPACE', sp) + ' ' + c)
# 16 or 32 bits, decided at run time by the top bit of the cell
for a, b in (('u32', 'u16'), ('u32', 'u8'), ('u16', 'u8')):
    for u, c in USE.items(): add('global|%s or %s|%s' % (a, b, u), 'ld.global.u32 %%r11,[%%rd1+4]; setp.lt.s32 %%p3,%%r11,0; @%%p3 bra N; ld.global.%s %%r1,[%%rd1]; bra.uni J; N: ld.global.%s %%r1,[%%rd1]; J: %s' % (a, b, c))
open('matrix.ptx', 'w').write('\n'.join(o) + '\n'); open('matrix.txt', 'w').write('\n'.join(names) + '\n'); print(len(names), 'kernels')
