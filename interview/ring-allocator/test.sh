#!/usr/bin/env bash
# Correct build must pass at every GPU speed; each planted bug must be caught.
set -u
cd "$(dirname "$0")"
OUT=${TMPDIR:-/tmp}/ring-test; mkdir -p "$OUT"
cc -O2 -g -Wall -Wextra -fsanitize=address,undefined ring.c -o "$OUT/ring" || exit 1
for speed in 1 2 4 16; do for seed in 1 2 3; do
  "$OUT/ring" 200000 $seed $speed | sed "s/^/speed $speed seed $seed: /" || { echo FAIL; exit 1; }
done; done
names=("" "no breadcrumb reservation" "never wait" "no wrap padding" "publish before close" "wait for newest")
for bug in 1 2 3 4 5; do
  cc -O2 -g -DBUG=$bug -fsanitize=address,undefined ring.c -o "$OUT/ring$bug" 2>/dev/null
  msg=$("$OUT/ring$bug" 200000 1 1 2>&1 | grep -m1 -o -E "Assertion .*failed|crosses|overwriting|still being built|no room|AddressSanitizer[^ ]* [a-z-]+" )
  echo "bug $bug (${names[$bug]}): ${msg:-NOT CAUGHT}"
done
