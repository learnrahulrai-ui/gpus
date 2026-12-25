#!/bin/bash
# mine.sh DEVICE FILE.cl OUTDIR [options]: ocloc and front part of conda's 2.43.11 with my own build of Intel's compiler (MINE=untouched|repaired)
R=$I; d=$1; f=$2; o=$3; shift 3
export LD_LIBRARY_PATH=$INTEL/lib-${MINE:-repaired}:$R/deb/x/usr/lib/x86_64-linux-gnu:$R/mamba/envs/igc2/lib:/usr/lib/llvm-17/lib
exec timeout ${OCT:-60} $R/deb/x/usr/bin/ocloc-26.27.1 compile -file $f -device $d -out_dir $o "$@"
