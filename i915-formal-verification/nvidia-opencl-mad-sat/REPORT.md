# OpenCL: mad_sat() with long doesn't always saturate

mad_sat(a, b, c) with long arguments can return a wrong value, often with the wrong sign, if a * b + c doesn't fit into 64 bits. There is no warning, and -cl-opt-disable doesn't change it.

mad_sat(-3L, 3978567776448916538L, 25L) returns 6511040744362802027. Expected is LONG_MIN, -9223372036854775808.

**To reproduce:**

```python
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
```

**How often:** With 4096 random inputs, 2698 results don't fit into a long, and 122 of them are wrong. ulong, int, uint and short are right.

**Analysis:** It looks as if only the upper 64 bits of the 128 bit sum are checked, for > 0 and < -1. If they are 0 or -1, the sign of the lower 64 bits has to match, and this isn't checked. A model with this rule predicts exactly the same number, 122 of 4096.

**Tested on:** a Turing chip, driver 620.85.02 and 580.196.11, Ubuntu 26.04.1.

Found with randomly generated programs. An AI assistant (Claude Code) helped to find it and to write this report.
