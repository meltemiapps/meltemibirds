#!/usr/bin/env bash
# App Store screenshots in Greek and English with a tidy status bar, in build/store/<device>/
set -euo pipefail
source "$(dirname "$0")/env.sh"
for n in "Birds iPhone" "Birds iPad"; do
  T="$(echo "$n" | tr ' ' '-')"
  sim bootstatus "$n" -b >/dev/null
  sim status_bar "$n" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularMode active --cellularBars 4
  bash "$ROOT/scripts/test.sh" "$n" -only-testing:MeltemiBirdsUITests/FlowTests/testSampleContentInGreekAndEnglish
  bash "$ROOT/scripts/shots.sh" "$n" >/dev/null
  rm -rf "$BUILD/store/$T"; mkdir -p "$BUILD/store/$T"; cp "$BUILD/shots/$T"/{el,en}-*.png "$BUILD/store/$T/"
done
