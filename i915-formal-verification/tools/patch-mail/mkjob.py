import subprocess, hashlib, base64, textwrap, os, sys, tarfile, io
S = 'S/final/'
T = open(S + 'job.tmpl').read()
def job(out, **k):
    d = k['dir']; files = sorted(os.listdir(d)); b = io.BytesIO()
    import gzip
    raw = io.BytesIO(); t = tarfile.open(fileobj=raw, mode='w')
    for f in files:
        i = tarfile.TarInfo(f); c = open(d + '/' + f, 'rb').read(); i.size = len(c); i.mtime = 1798070400; i.mode = 0o644; t.addfile(i, io.BytesIO(c))
    t.close(); z = gzip.compress(raw.getvalue(), 9, mtime=0); s = T
    k['SHA'] = hashlib.sha256(z).hexdigest(); k['SUMS'] = '\n'.join('    %s  %s' % (hashlib.sha256(open(d + '/' + f, 'rb').read()).hexdigest(), f) for f in files); k['PATCH'] = [f for f in files if f.endswith('.patch')][0]; k['TAG'] = k['folder'].upper()
    for a, v in k.items(): s = s.replace('@@%s@@' % a, v)
    assert '@@' not in s.replace('@@ ', ''), s[s.index('@@') - 40:s.index('@@') + 40]
    open(S + out, 'w').write(s + '\n'.join(textwrap.wrap(base64.b64encode(z).decode(), 76)) + '\n-----END %s BUNDLE-----\n' % k['TAG']); print(out, len(s.splitlines()), 'lines')
exec(open(S + 'jobs.def').read())
