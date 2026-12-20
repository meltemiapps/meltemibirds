#!/usr/bin/env python3
"""Every text key the compiler found in the app, widget and watch code. Run scripts/build.sh first."""
import json, pathlib
R = pathlib.Path(__file__).parent.parent
def keys():
    out = set()
    for f in (R / "build/DerivedData/Build/Intermediates.noindex").rglob("MeltemiBirds.build/**/*.stringsdata"):
        if "Tests" in str(f): continue
        d = json.loads(f.read_text())
        src = pathlib.Path(d.get("source", ""))
        if not src.exists(): continue
        for table in d.get("tables", {}).values(): out |= {e["key"] for e in table}
    return out - {""}
if __name__ == "__main__": print("\n".join(sorted(keys())))
