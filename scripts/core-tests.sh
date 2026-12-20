#!/usr/bin/env bash
# Runs the MeltemiCore unit tests on the Mac itself, without a simulator.
set -uo pipefail
source "$(dirname "$0")/env.sh"
S="$BUILD/spm"; LOG="$BUILD/logs/core-tests.log"
swift test --package-path "$ROOT/MeltemiCore" --scratch-path "$S/build" --cache-path "$S/cache" --config-path "$S/config" --security-path "$S/security" > "$LOG" 2>&1; R=$?
grep -E "error:|warning:|Executed .* tests" "$LOG" | sort -u | head -60
exit $R
