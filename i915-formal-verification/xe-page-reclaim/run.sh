#!/usr/bin/env bash
# Checks PageReclaim.tla with TLC in every setup. Needs Java 11+.
# Downloads tla2tools.jar v1.8.0 once if TLA_JAR is not set.
set -u
cd "$(dirname "$0")"
export JAR="${TLA_JAR:-$HOME/.cache/tla2tools.jar}"
[ -f "$JAR" ] || { mkdir -p "$(dirname "$JAR")"; curl -sSL -o "$JAR" \
  https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar; }
check() {
  meta=$(mktemp -d)
  out=$(java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 1 -metadir "$meta" \
        -noGenerateSpecTE -config "$1.cfg" PageReclaim 2>&1)
  rm -rf "$meta"
  if grep -q 'No error has been found' <<<"$out"; then got=holds
  elif grep -q '^Error: Invariant .* is violated' <<<"$out"; then got=broken
  else got="did not run"; fi
  [ "$got" = "$2" ] && verdict=ok || verdict=UNEXPECTED
  printf '%-22s expected %-7s got %-12s %s\n' "$1" "$2" "$got" "$verdict"
}
export -f check
{ echo DriverFreshAddress holds;      echo DriverNothingWaits holds
  echo DriverBelief broken;           echo DriverOverBuffer broken
  echo DriverOverPlaceholder broken;  echo DriverScratchPages broken
  echo DriverOwnMapping holds;        echo Fixed holds
  echo FixedScratchPages holds; } | xargs -P 4 -L 1 bash -c 'check "$0" "$1"' | sort
