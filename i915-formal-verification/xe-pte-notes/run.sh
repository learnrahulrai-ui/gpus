#!/usr/bin/env bash
# Checks PteNotes.tla with TLC in every setup. Needs Java 11+.
# Downloads tla2tools.jar v1.8.0 once if TLA_JAR is not set.
set -u
cd "$(dirname "$0")"
export JAR="${TLA_JAR:-$HOME/.cache/tla2tools.jar}"
[ -f "$JAR" ] || { mkdir -p "$(dirname "$JAR")"; curl -sSL -o "$JAR" \
  https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar; }
check() {
  meta=$(mktemp -d)
  out=$(java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 1 -metadir "$meta" \
        -noGenerateSpecTE -config "$1.cfg" PteNotes 2>&1)
  rm -rf "$meta"
  if grep -q 'No error has been found' <<<"$out"; then got=holds
  else got=$(sed -n 's/^Error: Invariant \(.*\) is violated.*/\1/p' <<<"$out"); fi
  [ "$got" = "$2" ] && verdict=ok || verdict=UNEXPECTED
  printf '%-20s expected %-18s got %-18s %s\n' "$1" "$2" "${got:-nothing}" "$verdict"
}
export -f check
{ echo FixedFaults holds;    echo FixedFaultsScratch holds
  echo FixedJobs holds;      echo FixedJobsScratch holds
  echo WithoutFlush HitsOnlyOwnMemory;   echo WithoutRebind JobFindsItsMemory
  echo WithoutMark EveryFaultIsSolved;   echo WithoutSparse NoWriteIsLost
  echo WithoutMirror NoWriteIsLost;      echo WithoutArray JobFindsItsMemory
  echo WithoutArrayScratch NoWriteIsLost; } | xargs -P 4 -L 1 bash -c 'check "$0" "$1"' | sort
