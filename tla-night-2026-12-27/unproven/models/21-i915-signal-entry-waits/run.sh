#!/bin/sh
# Re-run every config of I915SignalAwait.tla. Usage: sh run.sh [TLA2TOOLS_JAR]
# Model/source only, not run on hardware. Source: Linux a79543c10b20.
JAR=${1:-/home/user/tools/tla2tools.jar}
cd "$(dirname "$0")"
for c in cfg/*.cfg; do
  n=$(basename "$c" .cfg)
  out=$(java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 1 -noGenerateSpecTE -metadir /tmp/21-i915-signal-entry-waits-states/$n -config "$c" I915SignalAwait.tla 2>&1)
  res=$(echo "$out" | grep -E "No error has been found|Invariant .* is violated|Deadlock reached|Error:" | head -1)
  st=$(echo "$out" | grep -E "distinct states found" | tail -1 | sed 's/ states left on queue.//')
  dp=$(echo "$out" | grep -oE "depth of the complete state graph search is [0-9]+" | grep -oE "[0-9]+$")
  echo "$n | $res | $st | depth $dp"
done
