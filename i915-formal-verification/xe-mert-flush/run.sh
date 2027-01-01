#!/bin/sh
# Runs all models of this folder, few seconds. Needs Java 11 or newer. TLA_JAR=path if tla2tools.jar is already there.
cd "$(dirname "$0")" || exit 2
J=${TLA_JAR:-./tla2tools.jar}; [ -f "$J" ] || curl -sSL -o "$J" https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar || exit 2
bad=0
for c in Today_SetToZero:fails Today_Changed:fails Repaired_SetToZero:passes Repaired_Changed:passes; do
	d=$(mktemp -d); o=$(java -XX:+UseSerialGC -cp "$J" tlc2.TLC -metadir "$d" -workers 1 -config "${c%:*}.cfg" Mert.tla 2>&1); rm -rf "$d"
	if echo "$o" | grep -q 'No error has been found'; then r=passes; else r=fails; fi
	[ $r = "${c#*:}" ] || bad=1; printf '%-22s %-7s expected: %s\n' "${c%:*}" $r "${c#*:}"
done
[ $bad = 0 ] && echo "all as expected"; exit $bad
