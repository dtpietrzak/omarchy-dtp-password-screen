#!/usr/bin/env bash
# Service.qml, FingerprintModel.js and poster.sh are Omarchy's lock files,
# copied unchanged so unlocking stays exactly Omarchy's. This fails when the
# installed Omarchy has moved on, which is the cue to copy them again.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STOCK="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/lock"
drift=0
for file in Service.qml FingerprintModel.js poster.sh; do
  if ! cmp -s "$ROOT/$file" "$STOCK/$file"; then
    echo "upstream-drift: $file differs from $STOCK/$file" >&2
    drift=1
  fi
done
# The view must keep every property and signal the service sets on it.
for name in $(grep -oE '^\s+(property [a-z]+ [A-Za-z]+|signal [A-Za-z]+)' "$STOCK/LockView.qml" | awk '{print $NF}'); do
  grep -qE "(property [a-z]+ |signal )$name\b" "$ROOT/LockView.qml" || { echo "upstream-drift: LockView.qml lacks $name" >&2; drift=1; }
done
((drift == 0)) && echo "upstream-drift: ok"
exit $drift
