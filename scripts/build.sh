#!/usr/bin/env bash
# Builds the iPhone and iPad app (with its widgets) and the Apple Watch app (with its complications) for the simulator.
set -uo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT" && xcodegen generate --quiet || exit 1
S=0
for t in "MeltemiBirds:iOS" "MeltemiBirdsWatch:watchOS"; do
  LOG="$BUILD/logs/build-${t%%:*}.log"
  xcodebuild build "${XC_PATHS[@]}" -scheme "${t%%:*}" -destination "generic/platform=${t##*:} Simulator" > "$LOG" 2>&1 || S=1
  echo "== ${t%%:*}"; grep -E "^[^ ]+: (error|warning):|^(error|warning):|\*\* " "$LOG" | sort -u | head -60
done
exit $S
