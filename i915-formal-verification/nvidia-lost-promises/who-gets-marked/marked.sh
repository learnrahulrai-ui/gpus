#!/bin/sh
# Is a container told that it is over its promise, although it is not? Run as root in a virtual computer with Linux 7.4:
#   make -C /lib/modules/$(uname -r)/build M=$PWD modules && insmod likenv.ko && sh marked.sh
# likenv.ko asks Linux the same question as NVIDIA's open driver 620.85.02 (memacctTryChargeOs() in memacct.c).
exec 9< /proc/likenv; C=/sys/fs/cgroup; echo +dmem > $C/cgroup.subtree_control; mkdir $C/p; echo +dmem > $C/p/cgroup.subtree_control; R="nvidia/00000000:01:00.0/vidmem"
for g in good asker greedy; do mkdir $C/p/$g; done
set_() { echo "$R $(($2 * 1048576))" > $C/p/$1/dmem.min; }
use() { # GROUP MB: a process in this group takes MB of GPU memory, as in NVIDIA's driver, and keeps it until it is killed
	( echo $(sh -c 'echo $PPID') > $C/p/$1/cgroup.procs; exec 3<> /proc/likenv; echo $2 >&3; echo "      $1 promise $(awk -v r=$R '$1==r{print $2/1048576}' $C/p/$1/dmem.min) MB, takes $2 MB: driver says $(cat <&3)"; exec sleep 100 ) & pids="$pids $!"; sleep 1; }
for sum in 1500 600 500 100; do pids=; set_ good 900; set_ asker 500; set_ greedy 100; echo "$R $((sum * 1048576))" > $C/p/dmem.min
	echo "   parent has $sum MB$([ $sum = 1500 ] && echo ' (right)' || echo ' (a promise got lost)')"; use good 700; use asker 80; use greedy 2200; kill $pids; wait $pids 2>/dev/null; done
rmdir $C/p/* $C/p
