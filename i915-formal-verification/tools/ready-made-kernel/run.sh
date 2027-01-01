#!/bin/bash
# Runs a program on a released Linux kernel without building one. Needs qemu-system-x86, busybox-static, zstd, dpkg, python3, curl.
#   ./run.sh VERSION "MODULE MODULE ..." PROGRAM [ARGUMENTS]
#   ./run.sh 6.18.71 "vsock vmw_vsock_virtio_transport_common vsock_loopback" ./my-static-program
# VERSION: a folder of https://kernel.ubuntu.com/mainline/ without its v. MODULES in the order in which they have to be loaded.
# PROGRAM: linked statically. SMP=2 MEM=1500 LIMIT=60 (seconds) can be changed from outside.
set -e
v=$1; mods=$2; prog=$3; shift 3; here=$(cd "$(dirname "$0")" && pwd); w=${WORK:-$here/work}/$v; mkdir -p "$w/deb" "$w/x"
if ! ls "$w"/x/boot/vmlinuz-* >/dev/null 2>&1; then
	u=https://kernel.ubuntu.com/mainline/v$v/amd64/
	for f in $(curl -s "$u" | grep -oE 'linux-(image-unsigned|modules)-[^"<>]*generic_[^"<>]*amd64\.deb' | sort -u); do curl -sS -o "$w/deb/$f" "$u$f" & done; wait
	for f in "$w"/deb/*.deb; do dpkg-deb -x "$f" "$w/x"; done; rm -f "$w"/deb/*.deb
fi
r=$(mktemp -d); mkdir -p "$r"/{bin,proc,sys,dev,mod,tmp}; cp "$(command -v busybox)" "$r/bin/busybox"; cp "$prog" "$r/bin/program"
for m in $mods; do zstd -dqf "$(find "$w/x" -name "$m.ko.zst" | head -1)" -o "$r/mod/$m.ko"; done
{ echo '#!/bin/busybox sh'; echo '/bin/busybox --install -s /bin; export PATH=/bin'; echo 'mount -t proc p /proc; mount -t sysfs s /sys; mount -t devtmpfs d /dev 2>/dev/null; ifconfig lo 127.0.0.1 up'
  for m in $mods; do echo "insmod /mod/$m.ko"; done; echo 'echo =====START'; echo "program $*; echo exit code \$?"; echo "dmesg | grep -iE 'warn|bug:|call trace|oops' | head -5; echo =====END; poweroff -f"; } > "$r/init"; chmod +x "$r/init"
python3 "$here/pack.py" "$r" "$w/root.gz"; rm -rf "$r"
timeout "${LIMIT:-60}" qemu-system-x86_64 -accel tcg,thread=multi -cpu max -smp "${SMP:-2}" -m "${MEM:-1500}" -kernel "$w"/x/boot/vmlinuz-* -initrd "$w/root.gz" \
	-append "console=ttyS0 quiet loglevel=3 mitigations=off panic=-1" -nographic -no-reboot -monitor none -nic none < /dev/null | tr -d '\r' | sed -n '/=====START/,/=====END/p'
