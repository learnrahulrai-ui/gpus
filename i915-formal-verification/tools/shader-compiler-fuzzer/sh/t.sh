#!/bin/bash
# t.sh name [runner options]: compile name.comp, run with old and new compiler of untouched Mesa, compare
S=S/; n=$1; shift; cd $S/mesa/sh
glslangValidator -V --target-env vulkan1.3 -o $n.spv $n.comp > $n.log 2>&1 || { cat $n.log; exit 1; }
timeout 20 $S/mesa/bin-stock/glsl -b "$@" $n.spv > $n.old 2>&1; timeout 20 $S/mesa/bin-stock/glsl "$@" $n.spv > $n.new 2>&1
if [ "$(tail -n +2 $n.old)" = "$(tail -n +2 $n.new)" ]; then echo "$n: same ($(head -1 $n.new))"; else echo "$n: DIFFERENT"; echo old; cat $n.old | head -5; echo new; cat $n.new | head -5; fi
