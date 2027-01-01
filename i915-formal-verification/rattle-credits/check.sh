#!/usr/bin/env bash
# Usage: ./check.sh /path/to/rattle-checkout/rattle
# Needs a built compiler there (build/rattle, from its ./bootstrap.sh).
# Builds this crate twice: with our fix (expect success), and with stop()
# written as xe wrote it (expect failure on the `settled` invariant).
set -u
RATTLE="$(cd "$1" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
for variant in fixed xe; do
  mkdir -p "$WORK/$variant" && cp -r "$HERE"/{src,specs,proofs,BUILD.bazel,.bazelversion} "$WORK/$variant/"
  sed "s|RATTLE_PATH|$RATTLE|" "$HERE/MODULE.bazel" > "$WORK/$variant/MODULE.bazel"
done
# xe's guc_ct_change_state(): clear the count, leave free credit as it is.
sed -i '/^        self.free = CAPACITY;$/d' "$WORK/xe/src/lib.rt"
! grep -q 'self.free = CAPACITY;' "$WORK/xe/src/lib.rt" || { echo "variant edit failed"; exit 2; }
for variant in fixed xe; do
  echo "== $variant"
  (cd "$WORK/$variant" && bazel build //:credits 2>&1 | grep -E '^error|goal|invariant|settled|INFO: Build completed|FAILED' | head -30)
done
