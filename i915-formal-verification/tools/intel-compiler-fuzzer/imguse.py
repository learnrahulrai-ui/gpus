"""64-bit value out of a picture element (z = upper half, w = lower half): which uses of it read outside of what the read message returned?"""
import dump_seed, glob, oob, sys
from multiprocessing import Pool
U = {'plus a number': 'r[i] = v + 5;', 'plus own number': 'r[i] = v + a[i];', 'hash (times constant)': 'r[i] = v * 0x9E3779B97F4A7C15ul;', 'stored as it is': 'r[i] = v;', 'compare equal': 'r[i] = v == a[i];', 'bigger than': 'r[i] = v > a[i];', 'shift right by 12': 'r[i] = v >> 12;', 'count bits': 'r[i] = popcount(v);', 'index into a table': 'r[i] = a[v];', 'as a pointer': 'r[i] = *(global const ulong *)v;', 'as double': 'r[i] = (ulong)(as_double(v) * 2.0);', 'min with own number': 'r[i] = min(v, a[i]);', 'atomic max': 'atom_max(&r[i & 3], v);', 'xor own number': 'r[i] = v ^ a[i];', 'to float': 'r[i] = as_uint((float)v);', 'added over lanes': 'r[i] = sub_group_reduce_add(v);'}
SRC = '#pragma OPENCL EXTENSION cl_khr_int64_base_atomics : enable\n#pragma OPENCL EXTENSION cl_khr_int64_extended_atomics : enable\n#pragma OPENCL EXTENSION cl_khr_subgroups : enable\n__attribute__((intel_reqd_sub_group_size(%d)))\nkernel void k(read_only image2d_t im, global const ulong *a, global ulong *r) {\n   int i = get_global_id(0);\n   uint4 p = read_imageui(im, (int2)(i, 0));\n   ulong v = ((ulong)p.z << 32) | p.w;\n   %s\n}\n'
def one(x):
    n, v, d, sg = x; o = dump_seed.dump(0, v, d, SRC % (sg, U[n]), 'iu-%d%s%s%d' % (list(U).index(n), v, d, sg)); f = glob.glob(o + '/*.visaasm')
    if not f: return x, 'no build'
    b = [z for z in oob.check(open(f[0]).read()) if z[0] == 'reads']; return x, 'WRONG' if b else 'ok'
if __name__ == '__main__':
    V = sys.argv[1].split(','); D = sys.argv[2].split(',')
    with Pool(4) as p: R = dict(p.map(one, [(n, v, d, 16) for n in U for v in V for d in D], chunksize=1))
    print('%-24s' % '', ' '.join('%-10s' % (v + '/' + d) for v in V for d in D)); [print('%-24s' % n, ' '.join('%-10s' % R[n, v, d, 16] for v in V for d in D)) for n in U]
