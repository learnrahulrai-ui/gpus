#!/bin/sh
# Re-run every config; writes results.txt
cd "$(dirname "$0")"
J=/home/user/tools/tla2tools.jar
: > results.txt
echo "TLC run $(date -u +%F) tla2tools /home/user/tools" >> results.txt
for c in Source_Harm Source_Doc Alone_NoBoFree Alone_NoMerge Alone_UmdPassesAR Fix_MergeChecksFlags Abl_Fix_NoAutoreset Abl_Fix_NoRemapFlags Abl_Fix_NoMadvFlags Abl_Fix_NoFlagCheck; do
  echo "=== $c" >> results.txt
  java -XX:+UseParallelGC -cp $J tlc2.TLC -workers 2 -metadir /tmp/tlc-34-$c -config $c.cfg AutoresetMerge.tla > log-$c.txt 2>&1
  grep -E "Invariant .* is violated|No error has been found|distinct states found|Error:|depth of the complete" log-$c.txt >> results.txt
done
rm -f AutoresetMerge_TTrace_*
