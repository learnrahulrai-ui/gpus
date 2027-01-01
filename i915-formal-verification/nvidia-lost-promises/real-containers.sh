#!/bin/bash
# Real containers, 8 start at the same time. Does each one start, and does each promise of GPU memory arrive?
#
#   sudo bash real-containers.sh HOOK [REPAIRED-HOOK]
#
# HOOK: path of nvidia-cdi-hook, 1.20.1 or newer. REPAIRED-HOOK: a build with repair.patch. With both, the script alternates
# between them. 300 rounds take about 3 minutes; ROUNDS=50 is enough to see wrong sums.
# Needs: runc, a static busybox (package busybox-static), cgroup v2 with dmem, driver 615 or newer.
#
# Each container has NVIDIA_GPU_MEMORY_REQUEST=64 and the hook as a createRuntime hook, as in NVIDIA's container software. If a
# hook fails, runc doesn't start the container. Inside runs only "busybox sleep". No GPU program runs, no network, no Docker.
# It makes containers and groups below /sys/fs/cgroup/nvreal and files in a new folder in /tmp, and removes all of it.
CG=/sys/fs/cgroup; P=$CG/nvreal; DEV=${DEV:-/dev/nvidia0}; N=8; MB=64; ROUNDS=${ROUNDS:-300}; BLOCK=${BLOCK:-25}
die() { echo "STOP: $*"; exit 2; }
[ "$(id -u)" = 0 ] || die "run it with sudo"
[ $# -gt 0 ] || die "give the path of nvidia-cdi-hook"
RUNC=${RUNC:-$(command -v runc)}; BUSYBOX=${BUSYBOX:-$(command -v busybox)}; declare -A HOOK; NAMES=(original); HOOK[original]=$(realpath "${1:-missing}")
[ -n "$2" ] && { NAMES+=(repaired); HOOK[repaired]=$(realpath "$2"); }
for x in "${HOOK[@]}" "$RUNC" "$BUSYBOX"; do [ -x "$x" ] || die "a program is missing: ${x:-runc or busybox}"; done
GPU=${GPU:-$(nvidia-smi --query-gpu=uuid --format=csv,noheader -i 0)}; [ -n "$GPU" ] || die "no GPU"
echo "chip and driver: $(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader -i 0), Linux $(uname -r), $($RUNC --version | head -1)"
T=$(mktemp -d /tmp/nvreal.XXXXXX); before=" $(cat $CG/cgroup.subtree_control) "; r() { $RUNC --root $T/state "$@"; }
clean() { for i in $(seq $N); do r delete -f nvreal$i 2> /dev/null; done; kill $keep 2> /dev/null; wait 2> /dev/null; rmdir $P/* $P 2> /dev/null; for c in $(cat $CG/cgroup.subtree_control); do case "$before" in *" $c "*) ;; *) echo -$c > $CG/cgroup.subtree_control 2> /dev/null;; esac; done; rm -rf "$T"; }
trap clean EXIT; trap 'exit 130' INT TERM
sleep 3000 < $DEV & keep=$!; sleep 1.5; R=$(awk '/^nvidia\//{print $1; exit}' $CG/dmem.capacity); [ -n "$R" ] || die "NVIDIA's memory is not in $CG/dmem.capacity"
echo +dmem > $CG/cgroup.subtree_control && mkdir $P && echo +dmem > $P/cgroup.subtree_control || die "could not make groups"
mkdir -p $T/rootfs/bin $T/rootfs/proc $T/rootfs/dev $T/rootfs/sys; cp "$BUSYBOX" $T/rootfs/bin/busybox && chmod 755 $T/rootfs/bin/busybox
make() { # HOOK: writes 8 container descriptions with this hook
	local i; for i in $(seq $N); do mkdir -p $T/b$i; cat > $T/b$i/config.json <<-E
	{"ociVersion":"1.2.0","root":{"path":"$T/rootfs","readonly":true},"hostname":"c$i",
	 "process":{"user":{"uid":0,"gid":0},"cwd":"/","args":["/bin/busybox","sleep","600"],"env":["PATH=/bin","NVIDIA_GPU_MEMORY_REQUEST=$MB","NVIDIA_GPU_MEMORY_LIMIT=1024"]},
	 "mounts":[{"destination":"/proc","type":"proc","source":"proc"},{"destination":"/dev","type":"tmpfs","source":"tmpfs","options":["nosuid","strictatime","mode=755","size=65536k"]},{"destination":"/dev/pts","type":"devpts","source":"devpts","options":["nosuid","noexec","newinstance","ptmxmode=0666","mode=0620"]}],
	 "linux":{"cgroupsPath":"/nvreal/c$i","namespaces":[{"type":"pid"},{"type":"mount"},{"type":"ipc"},{"type":"uts"},{"type":"network"}]},
	 "hooks":{"createRuntime":[{"path":"$1","args":["nvidia-cdi-hook","apply-cuda-memory-limits","--driver-root","${ROOT:-/}","--gpu-id","$GPU"]}]}}
	E
	done; }
min() { awk -v r="$R" '$1==r{printf "%d", $2/1048576}' $1/dmem.min 2> /dev/null; }
start() { r run -d --bundle $T/b$1 nvreal$1 < /dev/null > $T/log$1 2>&1 && return; local m=$(grep -o 'error running createRuntime hook[^,]*' $T/log$1 | tail -1) n=$(grep -o 'failed to set memory limits.*' $T/log$1 | tail -1 | tr -d '\\' | sed 's/GPU-[0-9a-f-]*/GPU-.../; s/"n"*$//' | cut -c1-90); [ -n "$m" ] || m=$(grep -o 'msg=.*' $T/log$1 | tail -1 | cut -c1-300); echo "$2: runc: $m: $n" >> $T/err; echo x >> $T/fail; }
declare -A S F W D
block() { # NAME HOOK
	local k i s p up; make "$2"; for k in $(seq $BLOCK); do echo "$R 0" > $P/dmem.min; : > $T/fail; q=(); for i in $(seq $N); do start $i $1 & q+=($!); done; wait ${q[@]}
	s=0; up=0; for i in $(seq $N); do p=$(min $P/c$i); [ -n "$p" ] && up=$((up + 1)) && s=$((s + p)); done; p=$(min $P); S[$1]=$((S[$1] + N)); F[$1]=$((F[$1] + $(wc -l < $T/fail))); D[$1]=$((D[$1] + 1)); [ "$s" = "$p" ] || W[$1]=$((W[$1] + 1))
	q=(); for i in $(seq $N); do r delete -f nvreal$i 2> /dev/null & q+=($!); done; wait ${q[@]}; done; }
echo "$N containers start together, $ROUNDS times, each with a promise of $MB MB"; echo
for b in $(seq $((ROUNDS / BLOCK))); do l=; for n in ${NAMES[@]}; do block $n "${HOOK[$n]}"; l="$l  $n: ${F[$n]} did not start, ${W[$n]:-0} of ${D[$n]} sums wrong."; done; printf '   after %4d starts each:%s\n' ${S[original]} "$l"; done
[ -s $T/err ] && { echo; echo "messages of runc:"; sed 's/c[1-8]\b/cN/g; s/time=[^ ]* //g' $T/err | sort | uniq -c | sort -rn | head -6; }
echo; for n in ${NAMES[@]}; do echo "RESULT: $n: ${F[$n]} of ${S[$n]} containers did not start, ${W[$n]:-0} of ${D[$n]} sums in the parent wrong"; done
