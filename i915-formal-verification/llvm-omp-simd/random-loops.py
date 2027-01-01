# random "omp simd" loops. Each round of a loop uses only its own row of each array, so each loop is correct
import random,sys
seed=int(sys.argv[1]); nf=int(sys.argv[2]); R=random.Random(seed); N=256
o=['#include <stdio.h>','#include <string.h>',f'enum {{ N = {N} }};','#define S __attribute__((noinline))','#define O __attribute__((noinline, optnone))']
calls=[]
for k in range(nf):
    T=R.choice(['unsigned char','unsigned short','unsigned','unsigned']); K=R.choice([2,2,3,4]); L=R.choice([K,R.choice([2,3,4])])
    body=['unsigned t = i * 3u, u = y[i];']
    def val():
        r=R.random()
        if r<.3: return f'(t + {R.randrange(1,99)})'
        if r<.5: return f'(u ^ {R.randrange(1,99)}u)'
        if r<.75: return f'(p[i][{R.randrange(K)}] + {R.randrange(1,9)})'
        if r<.85: return f'(q[i][{R.randrange(L)}] * 3u)'
        return f'{R.randrange(1,250)}'
    n=R.randrange(3,8); var=R.randrange(1,n)
    for s in range(n):
        r=R.random()
        if s==var or r<.12: body.append(f'p[i][{R.choice("xz")}[i] % {K}] = {val()};')
        elif r<.55: body.append(f'p[i][{R.randrange(K)}] = {val()};')
        elif r<.65: body.append(f't = p[i][{R.randrange(K)}];')
        elif r<.72: body.append(f'u += p[i][x[i] % {K}];')
        elif r<.9: body.append(f'q[i][{R.randrange(L)}] = {val()};')
        else: body.append(f'w[i] = {val()};')
    body.append('w[i] += t ^ u;')
    sig=f'({T} (*p)[{K}], {T} (*q)[{L}], unsigned *w, const unsigned *x, const unsigned *y, const unsigned *z)'
    for pre,name,prag in (('S','f','\t#pragma omp simd'),('O','g','')):
        o+= [f'{pre} void {name}{k}{sig}','{',prag,'\tfor (int i = 0; i < N; i++) {']+['\t\t'+b for b in body]+['\t}','}']
    calls.append(f'''	{{ static {T} p[2][N][{K}], q[2][N][{L}]; static unsigned w[2][N]; fill(p[0], sizeof(p[0])); memcpy(p[1], p[0], sizeof(p[0])); fill(q[0], sizeof(q[0])); memcpy(q[1], q[0], sizeof(q[0]));
	  f{k}(p[0], q[0], w[0], x, y, z); g{k}(p[1], q[1], w[1], x, y, z); int b = !!memcmp(p[0], p[1], sizeof(p[0])) | !!memcmp(q[0], q[1], sizeof(q[0])) | !!memcmp(w[0], w[1], sizeof(w[0])); bad += b; if (b && list) printf("f{k} "); }}''')
o+=['static unsigned r = 1; static void fill(void *v, size_t n) { unsigned char *c = v; while (n--) *c++ = (r = r * 1103515245u + 12345u) >> 16; }','int main(int list, char **v) {','	static unsigned x[N], y[N], z[N]; int bad = 0; list--; fill(x, sizeof(x)); fill(y, sizeof(y)); fill(z, sizeof(z));']+calls+[f'	printf("%d of {nf} loops wrong\\n", bad); return 0; }}']
print('\n'.join(o))
