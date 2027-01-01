#!/usr/bin/env bash
# Checks both models with TLC in every setup. Needs Java 11+. Takes about two minutes.
# Downloads tla2tools.jar v1.8.0 once if TLA_JAR is not set.
set -u
cd "$(dirname "$0")"
export JAR="${TLA_JAR:-$HOME/.cache/tla2tools.jar}"
[ -f "$JAR" ] || { mkdir -p "$(dirname "$JAR")"; curl -sSL -o "$JAR" \
  https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar; }
check() {
  meta=$(mktemp -d)
  out=$(java -XX:+UseParallelGC -Xmx2g -cp "$JAR" tlc2.TLC -workers 1 -metadir "$meta" \
        -noGenerateSpecTE -config "$2.cfg" "$1" 2>&1)
  rm -rf "$meta"
  if grep -q 'No error has been found' <<<"$out"; then got=holds
  else got=$(sed -nE 's/^Error: (Invariant|Temporal property) (.*) (is|was) violated.*/\2/p' <<<"$out"); fi
  [ "$got" = "$3" ] && verdict=ok || verdict=UNEXPECTED
  printf '%-10s %-22s expected %-22s got %-22s %s\n' "$1" "$2" "$3" "${got:-nothing}" "$verdict"
}
export -f check
{ echo Judges Fixed_Fight_MoreLow holds;   echo Judges Fixed_Fight_MoreMin holds
  echo Judges Fixed_Fight holds;           echo Judges Fixed_Promise holds
  echo Judges Fixed_Soft holds
  echo Judges Today_Fight NoEndlessFight;  echo Judges OnlyFix1_Fight NoEndlessFight
  echo Judges Today_Promise HardPromiseHolds
  echo Judges OnlyFix3_Promise HardPromiseHolds
  echo Judges Today_Soft SoftPromiseHolds
  echo Verdicts Shared_Verdict HardPromiseHolds
  echo Verdicts Private_Verdict holds
  echo Verdicts Private_Siblings NeverTakesFromSibling; } | xargs -P 4 -L 1 bash -c 'check "$0" "$1" "$2"' | sort
