import sys, re, os
sys.argv = ['x', 'dg2', '0', '1', 'NOTHING']; src = open('$R/run.py').read(); src = src[src.index('def variants(f):'):src.index("w = D + '/tmp/")]; import glob; exec(src); print(variants(os.environ['F'])[0])
