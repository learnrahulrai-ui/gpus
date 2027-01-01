#!/bin/bash
# wkbg.sh <dir> <paths> : walk all listings, no time limit, 2 workers, result in <dir>/sum.txt
S=S/; D=$1; rm -f $D/wb.*; ls $D/*.asm | xargs -P2 -n 40 sh -c 'timeout 60 '$S'/mesa/bin-stock/walk -n '$2' "$@" > '$D'/wb.$$ 2>/dev/null' x
grep -h '^shaders' $D/wb.* | sed 's/,//g' | awk '{o+=$3; b+=$7; n+=$10} END {print "shaders without finding",o,"| with missing waits",b,"| not understood",n}' > $D/sum.txt
grep -h ' simd[0-9]*: ' $D/wb.* | sed 's/.*simd[0-9]*: //; s/ on .*//' | sort | uniq -c | sort -rn >> $D/sum.txt
