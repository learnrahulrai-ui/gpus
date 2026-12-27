#!/bin/sh
# Hostile-review ablation of fix (2026-12-27): fix with ve tasklet rerun removed, fix with ve hint refresh removed.
J=${1:-/home/user/tools/tla2tools.jar}; cd "$(dirname "$0")"
for m in VirtBumpFixNoRerun VirtBumpFixNoHint; do
  r=$(java -cp "$J" tlc2.TLC -workers 1 -noGenerateSpecTE -metadir /tmp/hr10-$m -config VB_UnprivFix.cfg $m.tla 2>&1 | grep -E "No error has been found|is violated|distinct states found" | tr '\n' ' ')
  echo "$m | $r"
done
