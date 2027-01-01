#!/bin/bash
# 8 containers start at the same time. Does each promise of GPU memory arrive? On a real chip, about 1 minute:
#
#   sudo bash start-together.sh PROGRAM...
#
# When a container with GPU memory rules starts, NVIDIA's container software runs its program "nvidia-cdi-hook". This test
# runs such a program as a container runtime does: with the state of the container on its input. The "containers" are
# 8 groups with a sleeping process each. Nothing gets installed.
#
# PROGRAM: path of nvidia-cdi-hook, 1.20.1 or newer (package nvidia-container-toolkit-base). You can add a second one which
# is built with repair.patch:  go build -o hook-repaired ./cmd/nvidia-cdi-hook
#
# It calls libnvidia-ml.so of your driver, which writes the promise into the group and adds it up in the parent group.
# NVIDIA's page: "a leaf's dmem.min is only honored if every ancestor reserves at least as much."
CG=/sys/fs/cgroup; P=$CG/nvpods; DEV=${DEV:-/dev/nvidia0}; N=8; MB=64; TRIES=${TRIES:-20}
die() { echo "STOP: $*"; exit 2; }
[ "$(id -u)" = 0 ] || die "run it with sudo"
[ $# -gt 0 ] || die "give the path of nvidia-cdi-hook"
GPU=${GPU:-$(nvidia-smi --query-gpu=uuid --format=csv,noheader -i 0)}; [ -n "$GPU" ] || die "no GPU"
echo "chip and driver: $(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader -i 0), Linux $(uname -r)"
T=$(mktemp -d); had=$(grep -cw dmem $CG/cgroup.subtree_control)
clean() { kill $keep ${pid[@]} 2> /dev/null; wait 2> /dev/null; rmdir $P/* $P 2> /dev/null; [ "$had" = 0 ] && echo -dmem > $CG/cgroup.subtree_control 2> /dev/null; rm -rf "$T"; }
trap clean EXIT; trap 'exit 130' INT TERM
sleep 1200 < $DEV & keep=$!; sleep 1.5; R=$(awk '/^nvidia\//{print $1; exit}' $CG/dmem.capacity); [ -n "$R" ] || die "NVIDIA's memory is not in $CG/dmem.capacity"
echo +dmem > $CG/cgroup.subtree_control && mkdir $P && echo +dmem > $P/cgroup.subtree_control || die "could not make groups"
for i in $(seq $N); do
	mkdir $P/c$i $T/c$i; bash -c "echo \$\$ > $P/c$i/cgroup.procs; exec sleep 1200" & pid[$i]=$!
	echo '{"ociVersion":"1.0.2","root":{"path":"rootfs"},"process":{"cwd":"/","args":["sleep"],"env":["NVIDIA_GPU_MEMORY_REQUEST='$MB'","NVIDIA_GPU_MEMORY_LIMIT=1024"]}}' > $T/c$i/config.json
	echo '{"ociVersion":"1.0.2","id":"c'$i'","status":"creating","pid":'${pid[$i]}',"bundle":"'$T/c$i'"}' > $T/c$i/state.json
done; sleep 0.5
min() { awk -v r="$R" '$1==r{printf "%d", $2/1048576}' $1/dmem.min; }
zero() { for i in $(seq $N); do echo "$R 0" > $P/c$i/dmem.min; done; echo "$R 0" > $P/dmem.min; }
hook() { $1 apply-cuda-memory-limits --driver-root ${ROOT:-/} --gpu-id $GPU < $T/c$2/state.json >> $T/out 2>&1 || echo "$1 failed for c$2: $(tail -1 $T/out)" >> $T/err; }
round() { # PROGRAM together|one-by-one
	local bad=0 l= k i s p; for k in $(seq $TRIES); do zero; q=(); for i in $(seq $N); do if [ $2 = together ]; then hook $1 $i & q+=($!); else hook $1 $i; fi; done; [ $2 = together ] && wait ${q[@]}
	s=0; for i in $(seq $N); do s=$((s + $(min $P/c$i))); done; p=$(min $P); l="$l $p"; [ "$s" = "$p" ] && [ "$s" = $((N * MB)) ] || bad=$((bad + 1)); done
	printf '   %-11s parent is wrong in %2d of %d starts. MB in the parent:%s\n' "$2" $bad $TRIES "$l"; }
echo "$N containers with a promise of $MB MB each. Their parent must have $((N * MB)) MB"; echo
for h in "$@"; do echo "$h: $($h --version 2> /dev/null | head -1)"; round "$h" one-by-one; round "$h" together; done
[ -s $T/err ] && { echo; echo "errors:"; sort $T/err | uniq -c | head -5; }
