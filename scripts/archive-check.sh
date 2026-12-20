#!/usr/bin/env bash
# Release archive without signing: proves that the iPhone, iPad and Apple Watch apps and all widgets build for real devices,
# then checks the things App Store Connect rejects most often.
set -uo pipefail
source "$(dirname "$0")/env.sh"
XC_PATHS[3]="$BUILD/DerivedData-archive"       # apart from the test builds
cd "$ROOT" && xcodegen generate --quiet || exit 1
A="$BUILD/MeltemiBirds.xcarchive"; LOG="$BUILD/logs/archive-check.log"; rm -rf "$A"
xcodebuild -scheme MeltemiBirds -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO "${XC_PATHS[@]}" \
  archive -archivePath "$A" > "$LOG" 2>&1 || { grep -E "error:" "$LOG" | sort -u; exit 1; }
grep -E "warning:|\*\* ARCHIVE" "$LOG" | sort -u
python3 - "$A/Products/Applications/MeltemiBirds.app" <<'P'
import pathlib, plistlib, sys
app = pathlib.Path(sys.argv[1]); bad = []
parts = [app, app/"PlugIns/MeltemiBirdsWidgets.appex", app/"Watch/MeltemiBirdsWatch.app", app/"Watch/MeltemiBirdsWatch.app/PlugIns/MeltemiBirdsWatchWidgets.appex"]
versions = set()
for p in parts:
    i = plistlib.loads((p/"Info.plist").read_bytes()); versions.add((i["CFBundleShortVersionString"], i["CFBundleVersion"]))
    print(f'{p.name}: {i["CFBundleIdentifier"]} "{i["CFBundleDisplayName"]}" {i["CFBundleShortVersionString"]} ({i["CFBundleVersion"]}), needs {i["MinimumOSVersion"]}, {len(list(p.glob("*.lproj")))} languages')
    if not (p/"PrivacyInfo.xcprivacy").exists(): bad.append(f"{p.name}: no privacy manifest")
    if i.get("ITSAppUsesNonExemptEncryption") is not False: bad.append(f"{p.name}: no export compliance answer")
    if p.suffix == ".app" and not i.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon"): bad.append(f"{p.name}: no icon")
if len(versions) > 1: bad.append(f"versions differ: {versions}")
print("\n".join(bad) or "Archive checks passed"); sys.exit(bool(bad))
P
