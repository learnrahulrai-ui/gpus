"""inpl.py FILE.asm...: byte moves inside one register where a byte is read after it was overwritten by an earlier move of the same group"""
import re, sys
for f in sys.argv[1:]:
    L = open(f).read().splitlines(); hits = []; ow = {}
    for n, l in enumerate(L):
        m = re.search(r'mov \((\d+)\|(M\d+)\)\s+(r\d+)\.(\d+)<(4|2)>:u?b\s+(r\d+)\.(\d+)<\d+;1,0>:u?b', l)
        if m:
            x, mo, d, di, st, s, si = m.groups(); di, si = int(di), int(si)
            if d == s:
                k = ow.get((d, mo))
                if k and n - k[1] < 24 and si in k[0] and di != si: hits.append((n, l.strip()[:80], k[2]))
                if k and n - k[1] < 24: k[0].add(di); k[1] = n
                else: ow[d, mo] = [{di}, n, l.strip()[:80]]
            else:
                for q in list(ow):
                    if q[0] == d: del ow[q]                       # register gets something else: not the same group
        else:
            m = re.search(r'\)\s+(?:\([a-z]+\)f[\d.]+\s+)?(r\d+)\.', l)
            if m:
                for q in list(ow):
                    if q[0] == m.group(1): del ow[q]
    print(f.split('/')[-2], f.split('/')[-1], 'in place, data lost:', len(hits))
    for n, a, b in hits[:3]: print('   line', n, '|', b, '| then |', a)
