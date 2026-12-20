#!/usr/bin/env bash
# Privacy and licence checks on the source. The app tests repeat them on the finished bundle. Every build runs it with "source", which leaves out the translations.
set -uo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT"; BAD=0
SRC=(App Shared SharedApp Widgets WidgetsShared Watch WatchWidgets Tests UITests MeltemiCore/Sources MeltemiCore/Tests)
say() { if [ -z "$2" ]; then echo "ok   $1"; else echo "FAIL $1"; echo "$2" | sed 's/^/     /'; BAD=1; fi; }
say "LICENSE is GPLv3" "$(grep -q 'Version 3, 29 June 2007' LICENSE || echo 'wrong or missing text')"
say "every Swift file has an SPDX header" "$(find "${SRC[@]}" -name '*.swift' -exec grep -L 'SPDX-License-Identifier: GPL-3.0-or-later' {} +)"
say "no tracking, analytics or advertising kits" "$(grep -rnEi 'firebase|google-?analytics|mobileads|crashlytics|fbsdk|appsflyer|mixpanel|amplitude|segment-?analytics|posthog|sentrysdk|flurry|adjustsdk|branchsdk|onesignal|AppTrackingTransparency|ATTrackingManager|AdSupport|ASIdentifierManager|AdServices|MetricKit' "${SRC[@]}" project.yml MeltemiCore/Package.swift --include='*.swift' --include='*.yml' | grep -v 'PrivacyAudit.swift')"
say "no third-party packages" "$(grep -nE 'url: *"?https?://|\.package\(url' project.yml MeltemiCore/Package.swift)"
say "networking only in Weather.swift" "$(grep -rnE 'URLSession|NWConnection|URLRequest|CFSocket|WKWebView' "${SRC[@]}" --include='*.swift' | grep -vE 'Sources/MeltemiCore/Weather.swift|MeltemiCoreTests')"
# The User-Agent line is a name, not an address the app visits.
say "the forecast talks to api.met.no only" "$(grep -oE 'host *= *"[^"]+"' MeltemiCore/Sources/MeltemiCore/Weather.swift | grep -v '"api.met.no"'; grep -q 'host = "api.met.no"' MeltemiCore/Sources/MeltemiCore/Weather.swift || echo 'host not found')"
say "privacy manifest declares nothing collected" "$(python3 - <<'P'
import plistlib
p = plistlib.load(open("Shared/Resources/PrivacyInfo.xcprivacy", "rb"))
if p.get("NSPrivacyTracking") is not False or p.get("NSPrivacyTrackingDomains") or p.get("NSPrivacyCollectedDataTypes"): print("tracking or collected data declared")
P
)"
say "the location text is present" "$(for k in NSLocationWhenInUseUsageDescription; do grep -q "$k" project.yml || echo "$k is missing"; done)"
[ "${1:-}" = source ] || say "texts are complete in every language" "$(python3 tools/strings.py | grep -v ' 0 problems$' | grep .)"
exit $BAD
