#!/bin/bash
# one.sh DEVICE SEED [clrun options]: a single kernel, keeps files in t/one
cd S/igcx; mkdir -p t/one; dev=$1; s=$2; shift 2
python3 - "$dev" "$s" "$@" <<'PY'
import sys, fuzz, gen, numpy as np
dev, s, *x = sys.argv[1:]; s = int(s); p = gen.program(s); data = np.random.RandomState(int(__import__('os').environ.get('BATCH', s))).bytes(4096); d = 't/one'
K, e = fuzz.comp(dev, gen.HEAD + p.cl('k%d' % s), d)
if K is None: print(e[-600:]); sys.exit()
k = K['k%d' % s]; open(d + '/k.text', 'wb').write(k['code']); print(fuzz.execute(dev, [('k%d' % s, k, p.expect(data))], data, d, x))
PY
