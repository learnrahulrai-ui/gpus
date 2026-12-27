#!/bin/sh
# Re-run every config of UserptrSignal.tla. Usage: sh run.sh [TLA2TOOLS_JAR]
# Model/source only, not run on hardware. Source: Linux a79543c10b20.
JAR=${1:-/home/user/tools/tla2tools.jar}
cd "$(dirname "$0")"
for c in cfg/*.cfg; do
  n=$(basename "$c" .cfg)
  out=$(java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 1 -noGenerateSpecTE -metadir /tmp/12-userptr-retry-fence-states/$n -config "$c" UserptrSignal.tla 2>&1)
  res=$(echo "$out" | grep -E "No error has been found|Invariant .* is violated|Temporal properties? .* violated|Temporal property .* was violated|Deadlock reached|Error: TLC|Error:" | head -1)
  st=$(echo "$out" | grep -E "distinct states found" | tail -1 | sed 's/ states left on queue.//')
  echo "$n | $res | $st"
done
