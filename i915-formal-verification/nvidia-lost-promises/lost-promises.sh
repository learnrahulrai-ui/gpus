#!/bin/bash
# 8 groups get a promise of 64 MB at the same time, with NVIDIA's own tool. The tool adds them up in the parent group.
#   sudo bash lost-promises.sh [TRIES]
CG=/sys/fs/cgroup; C=$CG/nvsum; N=8; P=64; TRY=${1:-15}; [ "$(id -u)" = 0 ] || exit 2
had=$(grep -cw dmem $CG/cgroup.subtree_control); T=$(mktemp -d); trap 'kill $keep 2>/dev/null; wait 2>/dev/null; rmdir $C/*/ $C; [ $had = 0 ] && echo -dmem > $CG/cgroup.subtree_control; rm -rf $T' EXIT
sleep 300 < /dev/nvidia0 & keep=$!; sleep 1
echo +dmem > $CG/cgroup.subtree_control; mkdir $C; echo +dmem > $C/cgroup.subtree_control; for i in $(seq $N); do mkdir $C/$i; done
v() { awk '/^nvidia/{print $2/1048576}' $1/dmem.min; }; sum() { s=0; for i in $(seq $N); do s=$((s + $(v $C/$i))); done; echo $s; }
set1() { nvidia-smi memory-limits --namespace $C/$1 --soft-limit $2 -i 0 > $T/o$1 2>&1 || { echo "exit $?: $(tail -1 $T/o$1)" >> $T/err; }; }
zero() { for i in $(seq $N); do echo "nvidia/00000000:01:00.0/vidmem 0" > $C/$i/dmem.min; done; echo "nvidia/00000000:01:00.0/vidmem 0" > $C/dmem.min; }
echo "$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader), kernel $(uname -r), started in parallel, then one after the other"
for how in parallel serial; do bad=0; l=; for k in $(seq $TRY); do zero; for i in $(seq $N); do if [ $how = parallel ]; then set1 $i $P & q[$i]=$!; else set1 $i $P; fi; done; [ $how = parallel ] && wait ${q[@]}; s=$(sum); c=$(v $C); l="$l $s/$c"; [ $s = $c ] || bad=$((bad + 1)); done; echo "$how: parent wrong in $bad of $TRY tries. MB in all children / in the parent:$l"; done
[ -s $T/err ] && { echo "errors of the tool:"; sort $T/err | uniq -c; }
