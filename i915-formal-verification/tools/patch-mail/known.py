#!/usr/bin/env python3
"""known.py REGEX [MONTHS]: did somebody already write about this? Run it before you call a find new, and again on the day you send.
Prints every different mail title on intel-xe and dri-devel which matches, with author and link (this month and MONTHS-1 before, default 3).
Titles only: open what comes close and read it. Reads public index pages, sends nothing. Example: known.py 'prefetch|range.?lock'"""
import datetime, html, re, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
P = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 3; m = datetime.date.today().replace(day=1); M = []
for _ in range(N): M.append(m); m = (m - datetime.timedelta(days=1)).replace(day=1)
def get(a):
    u = 'https://lists.freedesktop.org/archives/%s/%s/' % (a[0], a[1].strftime('%Y-%B'))
    try: s = urllib.request.urlopen(u + 'subject.html', timeout=60).read().decode('utf-8', 'replace')
    except Exception as e: return u, None, e
    c = lambda x: html.unescape(re.sub(r'\s+', ' ', x)).strip()
    return u, [(int(n), c(t), c(w)) for n, t, w in re.findall(r'<LI><A HREF="(\d+)\.html">(.*?)</A><A NAME="\d+">&nbsp;</A>\s*<I>(.*?)\s*</I>', s, re.S)], ''
with ThreadPoolExecutor(3) as ex: R = list(ex.map(get, [(l, m) for l in ('intel-xe', 'dri-devel') for m in M]))
seen = set(); bad = 0
for u, L, e in R:
    if L is None: bad += 1; print('NOT READ', u, e); continue
    print('%s: %d mails' % (u, len(L)))
    for n, t, w in sorted(L):
        k = re.sub(r'^(\[[^\]]*\]|Re:|RE:|\s)*', '', t)
        if k not in seen and re.search(P, t, re.I) and not re.search(r'CI\.|Patchwork|LGCI|sashiko', t + w): seen.add(k); print('  %s | %s\n      %s%d.html' % (w, t, u, n))
print('%d titles.%s' % (len(seen), ' SOME PAGES WERE NOT READ: "nothing found" means nothing.' if bad else ''))
