#!/bin/sh
# Re-runs every TLC config in this folder. Scratch copy in /tmp (TLC writes state dirs and traces).
# Usage: sh run.sh [cfg-name-pattern]
JAR=${JAR:-/home/user/tools/tla2tools.jar}
SRC=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d /tmp/tlc-XXXXXX); cp "$SRC"/*.tla "$SRC"/*.cfg "$W"/; cd "$W" || exit 1
for cfg in *${1:-}*.cfg; do
  mod=ParUfence
  out=$(java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 2 -deadlock -config "$cfg" "$mod.tla" 2>&1)
  printf '%s\n' "$out" > "$SRC/log-${cfg%.cfg}.txt"
  res=$(printf '%s\n' "$out" | grep -oE "Invariant [A-Za-z]+ is violated|Temporal properties were violated|Action property [A-Za-z]+ is violated|No error has been found|Error: .*" | head -1)
  st=$(printf '%s\n' "$out" | grep -oE "[0-9]+ states generated, [0-9]+ distinct" | tail -1)
  dp=$(printf '%s\n' "$out" | grep -oE "depth of the complete state graph search is [0-9]+" | grep -oE "[0-9]+$")
  printf '%-22s | %-40s | %s | depth=%s\n' "${cfg%.cfg}" "$res" "$st" "$dp"
done
