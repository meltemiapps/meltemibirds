#!/usr/bin/env bash
# Copies the screenshots kept by the last UI test run, such as: shots.sh "Birds iPad"
set -euo pipefail
source "$(dirname "$0")/env.sh"
T="$(echo "${1:-Birds iPhone}" | tr ' ' '-')"; OUT="$BUILD/shots/$T"; rm -rf "$OUT"; mkdir -p "$OUT"
xcrun xcresulttool export attachments --path "$BUILD/results/$T.xcresult" --output-path "$OUT/raw" >/dev/null
python3 - "$OUT" <<'P'
import json, pathlib, shutil, sys
o = pathlib.Path(sys.argv[1])
for t in json.loads((o/"raw/manifest.json").read_text()):
    for a in t["attachments"]:
        f = o/"raw"/a["exportedFileName"]
        if f.suffix in (".png", ".jpg", ".heic"): shutil.copy(f, o/(a["suggestedHumanReadableName"].split("_")[0] + f.suffix))
P
rm -rf "$OUT/raw"; ls "$OUT"
