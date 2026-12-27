#!/bin/sh
# Runs every *.cfg in this folder against the one .tla module here.
# Usage: sh run.sh [pattern]. Model/source only, not run on hardware.
# Output: one line per cfg (result | states generated, distinct | depth); full logs in logs/.
H=$(cd "$(dirname "$0")" && pwd)
J=${TLA_JAR:-/home/user/tools/tla2tools.jar}
W=${TLC_WORK:-/tmp/tlc-$(basename "$H")}
M=$(basename "$(ls "$H"/*.tla | head -1)" .tla)
mkdir -p "$W" "$H/logs"; cp "$H"/*.tla "$H"/*.cfg "$W"/
for c in "$W"/*${1:-}*.cfg; do
  n=$(basename "$c" .cfg)
  (cd "$W" && java -XX:+UseParallelGC -cp "$J" tlc2.TLC -workers 2 -deadlock -cleanup \
     -metadir "$W/meta_$n" -config "$n.cfg" "$M.tla") > "$H/logs/$n.log" 2>&1
  r=$(grep -m1 -oE "Invariant [A-Za-z]+ is violated|Temporal properties were violated|No error has been found|Error: .*" "$H/logs/$n.log")
  p=$(grep -A1 "Temporal properties were violated" "$H/logs/$n.log" | grep -oE "Property [A-Za-z]+" | head -1)
  s=$(grep -oE "[0-9]+ states generated, [0-9]+ distinct" "$H/logs/$n.log" | tail -1)
  d=$(grep -oE "depth of the complete state graph search is [0-9]+" "$H/logs/$n.log" | grep -oE "[0-9]+$")
  printf '%-34s %-40s | %s | depth=%s\n' "$n" "$r $p" "$s" "$d"
done
