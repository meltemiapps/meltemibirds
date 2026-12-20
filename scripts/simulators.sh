#!/usr/bin/env bash
# Creates this project's own simulators in build/, on the same disk as the source. Existing ones are kept.
set -euo pipefail
source "$(dirname "$0")/env.sh"; mkdir -p "$DEVICES"
newest() { xcrun simctl list runtimes | grep -oE "com.apple.CoreSimulator.SimRuntime.$1-[0-9-]+" | sort -V | tail -1; }
make() { sim list devices | grep -q "$1 (" || sim create "$1" "com.apple.CoreSimulator.SimDeviceType.$2" "$(newest "$3")"; }
type() { xcrun simctl list devicetypes | grep -oE "SimDeviceType\.$1" | sort -V | tail -1 | cut -d. -f2; }
make "Birds iPhone" "$(type 'iPhone-[0-9]+-Pro$' || true)" iOS 2>/dev/null || make "Birds iPhone" "$(xcrun simctl list devicetypes | grep -oE 'iPhone-[0-9]+-Pro\)' | tr -d ')' | sort -V | tail -1)" iOS
make "Birds iPad" "$(xcrun simctl list devicetypes | grep -oE 'iPad-Pro-13-inch[A-Za-z0-9-]+' | sort -V | tail -1)" iOS
make "Birds Watch" "$(xcrun simctl list devicetypes | grep -oE 'Apple-Watch-Ultra-[0-9]-49mm' | sort -V | tail -1)" watchOS
sim list devices | grep Birds
