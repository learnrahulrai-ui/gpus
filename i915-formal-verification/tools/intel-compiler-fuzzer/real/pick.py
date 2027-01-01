import re, glob, collections, sys
# find  v = swap(v)  whose innermost block is an if / else
hits = collections.defaultdict(list)
for f in glob.glob('x/usr/share/hashcat/OpenCL/*.cl') + glob.glob('x/usr/share/darktable/kernels/*.cl') + glob.glob('x/usr/share/**/*.cl', recursive=True):
    st = []; prev = ''
    for n, l in enumerate(open(f, errors='replace'), 1):
        s = l.split('//')[0]
        m = re.search(r'\b([\w\[\]\.\->]+)\s*=\s*(?:hc_swap32(?:_S)?|byteswap\w*|bswap\w*|swap32\w*|SWAP\w*|swab\w*|as_uint\s*\(as_uchar4)\s*\(\s*([\w\[\]\.\->]+)\s*\)', s)
        if m and m.group(1) == m.group(2) and st and st[-1][0] in ('if', 'else'): hits[f].append((n, l.strip()[:80], st[-1][1]))
        for c in re.findall(r'\{|\}|\bif\s*\(.*\)|\belse\b|\bfor\s*\(|\bwhile\s*\(|\bdo\b|\bswitch\s*\(', s):
            if c == '{': k = prev if prev else ('else', '') if False else prev or ('block', ''); st.append(prev if prev else ('block', '')); prev = ''
            elif c == '}':
                if st: st.pop()
            else: k = re.match(r'\w+', c).group(0); prev = (k, c[:70])
        if s.strip().endswith(';'): prev = ''
seen = {}
for f, h in sorted(hits.items()): seen[f] = h
print(len(seen), 'files')
for f, h in list(seen.items())[:60]: print(f.split('/')[-1], len(h), '|', h[0][0], h[0][1], '| in', h[0][2])
