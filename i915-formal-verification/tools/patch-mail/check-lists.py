#!/usr/bin/env python3
"""check-lists.py: shows every mail about our patches on two public mailing lists (this month and last month).
It only reads public index pages. It sends nothing and needs no login.   Run:  python3 check-lists.py"""
import datetime, html, re, urllib.request
OURS = r'Wake a worker which is asleep|Wait for the deferred TLB invalidation|Re-arm TLB invalidation timeout|Signal TLB invalidation fences only after|Fix TLB invalidation signalling during GT reset|Return G2H credits when the CT|page reclaim list from entries|Fix PTE state tracking|Flush the TLB for everything that|Rebind zapped VMAs|Keep tile_invalidated when|split DRM_GPUVA_SPARSE|CPU address mirror in VMs with|skip the rebind of a VMA which has no|Respect protection if only the root|store the calculated protection|protection of the evictor|Fix the protection of cgroups|Bind prefetched SVM ranges under'
SEEN = {'intel-xe': {156213, 156214, 156581, 156584, 156587, 156625, 156653, 156665, 156676, 156749, 156309, 156310, 156313, 156314, 156315, 156316, 156349, 156889}, 'dri-devel': {629807, 629808, 629809, 629814, 629818, 630600, 630611, 630583, 630635, 630661, 630877, 631699}}
now = datetime.date.today().replace(day=1); months = [now, (now - datetime.timedelta(days=1)).replace(day=1)]; new = 0
for l in ('intel-xe', 'dri-devel'):
    for m in months:
        u = 'https://lists.freedesktop.org/archives/%s/%s/' % (l, m.strftime('%Y-%B'))
        try: s = urllib.request.urlopen(u + 'subject.html', timeout=60).read().decode('utf-8', 'replace')
        except Exception as e: print(l, m.strftime('%Y-%B'), 'not readable:', e); continue
        for q in re.finditer(r'<LI><A HREF="(\d+)\.html">(.*?)</A><A NAME="\d+">&nbsp;</A>\s*<I>(.*?)\s*</I>', s, re.S):
            t = html.unescape(re.sub(r'\s+', ' ', q.group(2))).strip()
            if re.search(OURS, t) and int(q.group(1)) not in SEEN[l]: new += 1; print('NEW  %s\n     %s\n     from: %s' % (u + q.group(1) + '.html', t, html.unescape(re.sub(r'\s+', ' ', q.group(3)))))
print('%d new mails since 2026-12-29. A person (not Patchwork, not sashiko-bot) wrote? Show it to the human first.' % new)
