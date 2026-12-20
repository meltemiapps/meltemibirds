#!/usr/bin/env bash
# Archives, signs and uploads to TestFlight. It never submits anything to App Review.
#   TEAM_ID=ABCDE12345 bash scripts/ship-testflight.sh
# The team is remembered in Config/Local.xcconfig, which git ignores. BUMP=1 raises the build number, which every later upload needs.
# With ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH set it signs in with that App Store Connect key, otherwise with the Apple ID in Xcode.
set -euo pipefail
source "$(dirname "$0")/env.sh"
unset CFFIXED_USER_HOME                         # signing needs the certificates and the Xcode account of the real home folder
XC_PATHS[3]="$BUILD/DerivedData-archive"        # apart from the test builds
cd "$ROOT"
[ "${TEAM_ID:-}" != ABCDE12345 ] || { echo "That is only an example. Use your own team."; exit 1; }
if [ -n "${TEAM_ID:-}" ]; then echo "DEVELOPMENT_TEAM = $TEAM_ID" > Config/Local.xcconfig; fi
grep -qE "DEVELOPMENT_TEAM = [A-Z0-9]{10}" Config/Local.xcconfig 2>/dev/null || { echo "Run it as: TEAM_ID=ABCDE12345 bash scripts/ship-testflight.sh"; exit 1; }
AUTH=(-allowProvisioningUpdates)
if [ -n "${ASC_KEY_ID:-}" ]; then
  [ -f "${ASC_KEY_PATH:-}" ] && [ -n "${ASC_ISSUER_ID:-}" ] || { echo "ASC_KEY_ID also needs ASC_ISSUER_ID and ASC_KEY_PATH"; exit 1; }
  AUTH+=(-authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" -authenticationKeyPath "$ASC_KEY_PATH")
fi
N=$(sed -nE 's/^CURRENT_PROJECT_VERSION = ([0-9]+)/\1/p' Config/App.xcconfig)
if [ "${BUMP:-0}" = 1 ]; then N=$((N + 1)); sed -i '' "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $N/" Config/App.xcconfig; fi
echo "Build $N"; xcodegen generate --quiet
A="$BUILD/archives/MeltemiBirds-$N.xcarchive"
xcodebuild archive "${XC_PATHS[@]}" -scheme MeltemiBirds -configuration Release -destination "generic/platform=iOS" -archivePath "$A" "${AUTH[@]}" \
  > "$BUILD/logs/archive.log" 2>&1 || { grep -E "error:" "$BUILD/logs/archive.log" | sort -u; exit 1; }
xcodebuild -exportArchive -archivePath "$A" -exportOptionsPlist ExportOptions.plist -exportPath "$BUILD/export" "${AUTH[@]}" 2>&1 \
  | tee "$BUILD/logs/export.log" | grep -E "error|EXPORT|Upload|Progress"
