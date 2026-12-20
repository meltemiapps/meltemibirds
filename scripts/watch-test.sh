#!/usr/bin/env bash
# Smoke test of the Apple Watch app: installs it on this project's watch simulator, opens every page in Greek and English,
# fails if the app stops, and keeps a picture of each page in build/shots/watch/. Run scripts/build.sh first.
set -uo pipefail
source "$(dirname "$0")/env.sh"
W="Birds Watch"; ID=uk.co.meltemiapps.meltemibirds.watchkitapp; OUT="$BUILD/shots/watch"; rm -rf "$OUT"; mkdir -p "$OUT"; S=0
sim bootstatus "$W" -b >/dev/null || exit 1
sim install "$W" "$BUILD/DerivedData/Build/Products/Debug-watchsimulator/MeltemiBirdsWatch.app" || exit 1
for l in en el; do for p in today light log journal; do
  PID=$(sim launch --terminate-running-process "$W" $ID -demo -page $p -AppleLanguages "($l)" | awk '{print $2}')
  sleep 8; sim io "$W" screenshot "$OUT/$l-$p.png" 2>/dev/null
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then echo "ok   $l $p"; else echo "FAIL $l $p"; S=1; fi
done; done
sim shutdown "$W"; exit $S
