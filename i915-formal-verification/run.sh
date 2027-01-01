#!/usr/bin/env bash
# Runs every TLC check in this directory. Needs Java 11+.
# Downloads tla2tools.jar v1.8.0 once if TLA_JAR is not set.
set -u
cd "$(dirname "$0")/power-well"
JAR="${TLA_JAR:-$HOME/.cache/tla2tools.jar}"
[ -f "$JAR" ] || { mkdir -p "$(dirname "$JAR")"; curl -sSL -o "$JAR" \
  https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar; }
META=$(mktemp -d)
tlc() { java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers auto \
        -metadir "$META" -noGenerateSpecTE "$@" 2>&1 | grep -v JAVA_TOOL; }
echo "== 1. PowerWell (original proposal)            expect: no error";  tlc PowerWell | grep -E 'No error|Error|distinct states'
echo "== 2. PowerDomains (correct async put)         expect: no error";  tlc PowerDomains | grep -E 'No error|Error|distinct states'
echo "== 3. PowerDomains BUGGY=TRUE                  expect: SafeAccess violated"
tlc -config PowerDomainsBuggy.cfg PowerDomains | sed -n '/Error/,$p'
echo "== 4. PowerDomains refines PowerWell?          expect: violated (see README)"
tlc -config PowerDomainsRefines.cfg PowerDomains | sed -n '/Error/,$p'
cd ../xe-g2h-credits
for c in Invariants Hang BugLarge; do echo "== xe G2H credits, $c (bug)          expect: violated"; tlc -config $c.cfg G2HCredits | grep -E "^Error: [A-Z]|No error"; done
for c in Fixed FixedLarge; do echo "== xe G2H credits, $c (fix)          expect: no error"; tlc -config $c.cfg G2HCredits | grep -E "^Error: [A-Z]|No error"; done
cd ../xe-rediscovered
for c in L0Fences L0Errors L1Errors L1Live; do echo "== xe pending_disable, $c (historic bug)   expect: violated"; tlc -config $c.cfg PendingDisable | grep -E "^Error: [A-Z]|No error"; done
for c in L1Fences L2 L2Large; do echo "== xe pending_disable, $c (fixed code)     expect: no error"; tlc -config $c.cfg PendingDisable | grep -E "^Error: [A-Z]|No error"; done
rm -rf "$META"
