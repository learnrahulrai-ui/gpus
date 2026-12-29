"""ovmmad.py: OpenVINO's own include/mmad.cl, unchanged, 8-bit matrix product of 16 lanes, against numpy"""
import os, sys, tempfile, numpy as np, fuzz
from multiprocessing import Pool
F = 'OPENVINO/src/plugins/intel_gpu/src/kernel_selector/cl_kernels/include/mmad.cl'
def one(a):
    v, dev, sa, sb, pre = a; os.environ['IGC'] = v; data = np.random.RandomState(3).bytes(4096); w = np.frombuffer(data, dtype='<i4')
    ty = lambda s: 'int' if s else 'uint'; by = lambda x, s: x.astype('<i4').view('i1' if s else 'u1').reshape(x.shape + (4,)).astype(np.int64)
    A = w[:512].reshape(16, 32); Bm = w[512:].reshape(16, 32); Ab, Bb = by(A.copy(), sa), by(Bm.copy(), sb); R = np.zeros((16, 32), np.int64)
    for n in range(16):
        for l in range(32): R[n, l] = sum((Ab[n, l // 16 * 16 + k] * Bb[k, l]).sum() for k in range(16))
    src = '#pragma OPENCL EXTENSION cl_khr_subgroups : enable\n#pragma OPENCL EXTENSION cl_intel_subgroups : enable\n' + pre + '#define FUNC(x) x\n#define FUNC_CALL(x) x\n' + open(F).read() + '''
__attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(16)))
kernel void k(global const int *a, global int *r) { uint i = get_local_id(0); %s16 A; %s16 B; for (uint n = 0; n < 16; n++) { A[n] = a[32 * n + i]; B[n] = a[512 + 32 * n + i]; }
   int16 R = mmad16x16(A, B, (int16)0); for (uint n = 0; n < 16; n++) r[32 * n + i] = R[n]; }\n''' % (ty(sa), ty(sb))
    with tempfile.TemporaryDirectory(dir=fuzz.D) as d:
        K, err = fuzz.comp(dev, src, d, ''); 
        if K is None: return a[:4], 'no build ' + err[-120:]
        o = fuzz.execute(dev, [('k', K['k'], R.astype('<i4').tobytes())], data, d, ('-a',)); return a[:4], o.split('\n')[0][:150]
if __name__ == '__main__':
    CTL = '#define sub_group_broadcast(x, n) sub_group_broadcast(x, (n) + (uint)get_global_offset(0))\n' if os.environ.get('CONTROL') else ''; CTL = '#define sub_group_broadcast(x, n) intel_sub_group_shuffle(x, (uint)(n))\n' if os.environ.get('SHUF') else CTL
    J = [(v, d, sa, sb, CTL) for v in sys.argv[1].split(',') for d in sys.argv[2].split(',') for sa in (1, 0) for sb in (1, 0)]
    with Pool(4) as p:
        for a, r in p.imap(one, J): print(a[0], a[1], 'A', 'signed  ' if a[2] else 'unsigned', 'B', 'signed  ' if a[3] else 'unsigned', '|', r)
