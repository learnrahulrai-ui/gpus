#!/bin/sh
# Runs all models of this folder, about 20 seconds. Needs Java 11 or newer. TLA_JAR=path if tla2tools.jar is already there.
cd "$(dirname "$0")" || exit 2
J=${TLA_JAR:-./tla2tools.jar}; [ -f "$J" ] || curl -sSL -o "$J" https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar || exit 2
bad=0
one() { # model config expected
	d=$(mktemp -d); o=$(java -XX:+UseSerialGC -cp "$J" tlc2.TLC -metadir "$d" -workers 1 -config "$2.cfg" "$1.tla" 2>&1); rm -rf "$d"
	if echo "$o" | grep -q 'No error has been found'; then r=passes; else r=fails; fi
	[ $r = "$3" ] || bad=1; printf '%-28s %-7s expected: %s\n' "$2" $r "$3"
}
one Room Room_Before passes; one Room Room_Today fails; one Room Room_Repaired passes; one Room Room_RepairedOldPartner passes
one Count Count_Linux7.0 passes; one Count Count_Linux7.4 fails
[ $bad = 0 ] && echo "all as expected"; exit $bad
