#!/usr/bin/env bash
# Checks the model with TLC in every setup. Needs Java 11+. Takes about half a minute.
# Downloads tla2tools.jar v1.8.0 once if TLA_JAR is not set.
set -u
cd "$(dirname "$0")"
export JAR="${TLA_JAR:-$HOME/.cache/tla2tools.jar}"
[ -f "$JAR" ] || { mkdir -p "$(dirname "$JAR")"; curl -sSL -o "$JAR" \
  https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar; }
export OUT=$(mktemp -d)
check() {
  out=$(java -XX:+UseParallelGC -Xmx2g -cp "$JAR" tlc2.TLC -workers 1 -metadir "$OUT/$1.states" \
        -noGenerateSpecTE -config "$1.cfg" SvmBind.tla 2>&1)
  if grep -q 'No error has been found' <<<"$out"; then got=holds
  else got=$(sed -nE 's/^Error: Invariant (.*) is violated.*/\1/p' <<<"$out"); fi
  [ "$got" = "$2" ] && verdict=ok || verdict=UNEXPECTED
  states=$(sed -nE 's/.*, ([0-9]+) distinct states found.*/\1/p' <<<"$out" | tail -1)
  { printf '%-18s expected %-16s got %-16s %6s states  %s\n' "$1" "$2" "${got:-nothing}" "$states" "$verdict"
    # the path which TLC found, one step after the other
    [ "$got" = holds ] || sed -nE 's/^State [0-9]+: <([A-Za-z]+)(\("([a-z0-9]+)"\))?.*/\3 \1/p' <<<"$out" |
      sed -E '/^ Initial/d; s/^ LinuxTakesPageBack/Linux: takes page back/; s/^([a-z0-9]+) (.*)/\1: \2/' |
      paste -sd';' | sed 's/;/; /g; s/^/    /'; } > "$OUT/$1.txt"
}
export -f check
while read -r name want; do echo "$name $want"; done <<'LIST' | xargs -P 4 -L 1 bash -c 'check "$0" "$1"'
FaultsOnly holds
PrefetchAlone holds
FaultAndPrefetch NoStalePage
RepairKeepRange holds
RepairAskSame holds
FaultsNoSeqCheck NoStalePage
FaultsNoQuestion NoStalePage
FaultsWrongMark NoStalePage
FaultsDropLock NoStalePage
Reaches NeverBindsAgain
LIST
for c in FaultsOnly PrefetchAlone FaultAndPrefetch RepairKeepRange RepairAskSame \
         FaultsNoSeqCheck FaultsNoQuestion FaultsWrongMark FaultsDropLock Reaches; do cat "$OUT/$c.txt"; done
rm -r "$OUT"
