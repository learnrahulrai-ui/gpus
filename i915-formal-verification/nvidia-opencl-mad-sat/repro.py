import numpy as np, pyopencl as cl

dev = [d for p in cl.get_platforms() for d in p.get_devices() if 'NVIDIA' in d.vendor][0]
ctx = cl.Context([dev])
q = cl.CommandQueue(ctx)
prg = cl.Program(ctx, 'kernel void k(global long *v) { v[3] = mad_sat(v[0], v[1], v[2]); }').build()

v = np.array([-3, 3978567776448916538, 25, 0], np.int64)
buf = cl.Buffer(ctx, cl.mem_flags.READ_WRITE | cl.mem_flags.COPY_HOST_PTR, hostbuf=v)
prg.k(q, (1,), None, buf)
cl.enqueue_copy(q, v, buf)
print('result  ', v[3])
print('expected', -2**63)
