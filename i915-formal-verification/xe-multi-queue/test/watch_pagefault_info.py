#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Catch it on real hardware, no patch and no rebuild.

Reads xe's own debugfs file pagefault_info again and again, and reports how
long a page fault sat in queue while some worker was servicing nothing.
Only reads. Needs root, debugfs, and programs that make GPU page faults.

    sudo ./watch_pagefault_info.py [seconds] [file]
"""
import glob, re, sys, time

seconds = float(sys.argv[1]) if len(sys.argv) > 1 else 30.0
files = sys.argv[2:3] or glob.glob('/sys/kernel/debug/dri/*/pagefault_info')
if not files:
    sys.exit('no pagefault_info found: is debugfs mounted, is GPU driven by xe, are you root?')
path = files[0]

looks = 0
since = None                    # when current stall was first seen
worst, worst_text, stalls = 0.0, '', 0
start = time.monotonic()
while (now := time.monotonic()) - start < seconds:
    with open(path) as f:
        text = f.read()
    looks += 1
    queued = int(re.search(r'queue queued count: (\d+)', text)[1])
    working = len(re.findall(r'work\[\d+\] cache valid', text))
    free = len(re.findall(r'work\[\d+\] cache invalid', text))
    if queued and working and free:
        if since is None:
            since, stalls = now, stalls + 1
        if now - since > worst:
            worst = now - since
            worst_text = f'{queued} fault(s) queued, {working} worker(s) servicing, {free} worker(s) free'
    else:
        since = None

print(f'{path}: {looks} looks, one every {1e6 * seconds / max(looks, 1):.0f} us')
if worst:
    print(f'longest time a fault waited beside a free worker: {1000 * worst:.1f} ms ({worst_text}), seen {stalls} time(s)')
else:
    print('never saw a fault wait beside a free worker')
# A woken worker needs microseconds to take a fault, so milliseconds mean nobody was woken
sys.exit(1 if worst > 0.005 else 0)
