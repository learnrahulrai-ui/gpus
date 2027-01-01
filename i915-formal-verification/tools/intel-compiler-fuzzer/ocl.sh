#!/bin/bash
# ocl.sh DEVICE FILE.cl OUTDIR [options]
# IGC=ppa (2.43.10, Ubuntu's Intel graphics archive, what users install)
# IGC=arch (2.44.5, LLVM 22, default) | conda (2.43.11, LLVM 16) | deb240 (Debian 2.40.14) | u2404 (Ubuntu 24.04, 1.0.15468) | suse (2.42.6) | fedora (2.43.10)
R=S/igcx; d=$1; f=$2; o=$3; shift 3; A=$R/arch/x/usr; V=${IGC:-arch}
case $V in
conda) export LD_LIBRARY_PATH=$R/deb/x/usr/lib/x86_64-linux-gnu:$R/mamba/envs/igc2/lib; exec timeout ${OCT:-60} $R/deb/x/usr/bin/ocloc-26.27.1 compile -file $f -device $d -out_dir $o "$@";;
ppa) export LD_LIBRARY_PATH=$R/ppa/x/usr/lib/x86_64-linux-gnu; exec timeout ${OCT:-60} $(ls $R/ppa/x/usr/bin/ocloc* | head -1) compile -file $f -device $d -out_dir $o "$@";;
u2404) B=$(ls $R/old/u2404/usr/bin/ocloc* | head -1); export LD_LIBRARY_PATH=$R/old/u2404/usr/lib/x86_64-linux-gnu; exec timeout ${OCT:-60} $B compile -file $f -device $d -out_dir $o "$@";;
mine) exec env MINE=untouched $R/mine.sh $d $f $o "$@";;
rotonly) exec env MINE=rotateonly $R/mine.sh $d $f $o "$@";;
fixed) exec env MINE=repaired $R/mine.sh $d $f $o "$@";;
deb240) P=$R/deb240/usr/lib/x86_64-linux-gnu:$A/lib;;
suse) P=$R/suse/usr/lib64:$A/lib;;
fedora) P=$R/fedora/usr/lib64:$A/lib;;
*) P=$A/lib;;
esac
exec timeout ${OCT:-60} $A/lib/ld-linux-x86-64.so.2 --library-path $P $A/bin/ocloc compile -file $f -device $d -out_dir $o "$@"
