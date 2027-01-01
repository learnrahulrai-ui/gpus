# Packs a folder as start-up file system for a kernel (cpio, newc format): pack.py FOLDER OUT.gz
import os, sys, gzip, stat
root, out = sys.argv[1:3]; o = gzip.open(out, 'wb', 1); ino = 0
def rec(name, mode, data=b''):
    global ino; ino += 1; n = name.encode() + b'\0'; h = b'070701' + b''.join(b'%08X' % x for x in (ino, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(n), 0)); o.write(h + n + b'\0' * (-(len(h) + len(n)) % 4) + data + b'\0' * (-len(data) % 4))
for d, ds, fs in os.walk(root):
    r = os.path.relpath(d, root); r = '' if r == '.' else r + '/'
    if r: rec(r[:-1], 0o40755)
    for f in fs:
        p = os.path.join(d, f); rec(r + f, 0o100755, open(p, 'rb').read())
rec('TRAILER!!!', 0); o.close()
