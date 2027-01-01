#!/usr/bin/env python3
"""oob.py FILE.visaasm [GRF bytes]: instructions of Intel's in-between code which touch bytes outside of their own variable"""
import re, sys
TS = {'b': 1, 'ub': 1, 'w': 2, 'uw': 2, 'hf': 2, 'bf': 2, 'd': 4, 'ud': 4, 'f': 4, 'q': 8, 'uq': 8, 'df': 8, 'uv': 4, 'v': 4, 'vf': 4}
def check(text, grf=64):
    D = {}
    for m in re.finditer(r'^\s*\.decl (V\d+)\s+v_type=G\s+type=(\w+)\s+num_elts=(\d+)(.*)$', text, re.M):
        a = re.search(r'alias=<(V\d+),\s*(\d+)>', m.group(4)); D[m.group(1)] = (TS.get(m.group(2), 4), int(m.group(3)), a and (a.group(1), int(a.group(2))))
    def root(v):
        o = 0
        while v in D and D[v][2]: v, k = D[v][2]; o += k
        return v, o
    bad = []
    for l in text.split('\n'):
        m = re.match(r'\s*(?:\([^)]*\)\s*)?([\w.]+)\s+\((M\w+),\s*(\d+)\)\s+(.*?)(?:///|$)', l)
        if not m or l.strip().startswith('.') or 'lsc_' in m.group(1): continue
        ex = int(m.group(3)); rest = m.group(4)
        for k, q in enumerate(re.finditer(r'(V\d+)\((\d+),(\d+)\)<([\d;,]+)>', rest)):
            v, r, c, reg = q.group(1), int(q.group(2)), int(q.group(3)), [int(z) for z in re.split('[;,]', q.group(4))]
            if v not in D: continue
            t = D[v][0]; rv, off = root(v)
            if rv not in D: continue
            size = D[rv][0] * D[rv][1]; st = off + r * grf + c * t
            if len(reg) == 1: last = (ex - 1) * reg[0]
            else: vs, w, h = reg; w = max(w, 1); rows = max(ex // w, 1); last = (rows - 1) * vs + (min(w, ex) - 1) * h
            end = st + last * t + t
            if end > size: bad.append(('WRITES' if k == 0 and len(reg) == 1 else 'reads', v, rv, size, st, end, l.strip().split('///')[0].strip()))
    return bad
if __name__ == '__main__':
    for f in sys.argv[1:]:
        for b in check(open(f).read()): print('%-6s %s (variable %s has %d bytes), touches bytes %d to %d:  %s' % (b[0], b[1], b[2], b[3], b[4], b[5], re.sub(' +', ' ', b[6])))
