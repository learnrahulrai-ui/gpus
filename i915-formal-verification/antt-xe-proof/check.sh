#!/usr/bin/env bash
# Usage: ./check.sh /path/to/rattle-checkout
# Needs AnTT built in that checkout (rattle/bootstrap.sh builds it first, as
# rattle/build/cargo/release/antt), or ANTT=/path/to/antt.
set -eu
ROOT="$(cd "$1" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
ANTT="${ANTT:-$ROOT/rattle/build/cargo/release/antt}"
WORK="$(mktemp -d)"
cp "$HERE/Lib.antt" "$WORK/"
printf '{"name": "scratch", "src": ".", "mounts": {"std": "%s", "native": "%s"}, "native-extensions": ["nat"]}\n' \
  "$ROOT/antt/lib" "$ROOT/antt/lib/native" > "$WORK/antt-project.json"
cd "$WORK" && "$ANTT" check --no-cache Lib.antt
