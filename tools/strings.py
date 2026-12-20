#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Builds the string catalogues from tools/strings. Run scripts/build.sh first: the keys come from the compiler.
   <language>.txt has one text per line in the order of en.txt; shared.json has the texts shared with the other Meltemi apps; location.json is the location question.
   It fails when a text is missing, a placeholder, a number or a proper name differs, or the code and the files disagree."""
import json, pathlib, re, sys
R = pathlib.Path(__file__).parent.parent; sys.path.insert(0, str(R / "tools"))
from keys import keys
src = re.search(r"supported[^=]*= \[(.*?)\]", (R / "MeltemiCore/Sources/MeltemiCore/Languages.swift").read_text(), re.S)[1]
LANGS = re.findall(r'"([^"]+)"', src)
plain = lambda k: not re.sub(r"%(@|lld)|[\s.,·:%°]", "", k) or "${" in k or k in ("meltemiapps.co.uk", "Meltemi Birds")
spec = lambda s: re.findall(r"%(?:lld|@)", s)
marks = lambda s: sorted(re.findall(r"\d+(?:\.\d+)?|MET Norway|GPLv3|IP|GNU|CC BY(?:-SA)?|CSV|Meltemi Birds", re.sub(r"%(lld|@)", "", s)))
en = (R / "tools/strings/en.txt").read_text().rstrip("\n").split("\n"); shared = json.loads((R / "tools/strings/shared.json").read_text()); where = json.loads((R / "tools/strings/location.json").read_text())
found, bad, data = {k for k in keys() if not plain(k)}, [], {}; known = set(en) | set(shared)
bad += [f"in the code but not translated: {k!r}" for k in sorted(found - known)] + [f"translated but not in the code: {k!r}" for k in sorted(known - found)]
for l in LANGS:
    f = R / f"tools/strings/{l}.txt"
    if not f.exists(): bad.append(f"{l}: no file"); continue
    v = f.read_text().rstrip("\n").split("\n")
    if len(v) != len(en): bad.append(f"{l}: {len(v)} texts, expected {len(en)}")
    data[l] = dict(zip(en, v)) | {k: k if l == "en" else t.get(l, "") for k, t in shared.items()}
    for k, t in data[l].items():
        if not t.strip() or t != t.strip() or spec(t) != spec(k) or marks(t) != marks(k): bad.append(f"{l}: {k!r} -> {t!r}")
        elif l != "en" and t == k and len(k) > 25: bad.append(f"{l}: not translated: {k!r}")
    if not where.get(l) or "Meltemi Birds" not in where[l]: bad.append(f"{l}: no location question")
if not bad:
    unit = lambda v: {"stringUnit": {"state": "translated", "value": v}}
    def write(path, strings): (R / path).write_text(json.dumps({"sourceLanguage": "en", "strings": strings, "version": "1.0"}, ensure_ascii=False, indent=2) + "\n")
    strings = {k: {"extractionState": "manual", "localizations": {l: unit(data[l][k]) for l in LANGS}} for k in known}
    strings |= {k: {"shouldTranslate": False} for k in keys() if plain(k) and "${" not in k}
    write("Shared/Resources/Localizable.xcstrings", dict(sorted(strings.items())))
    write("App/InfoPlist.xcstrings", {"NSLocationWhenInUseUsageDescription": {"extractionState": "manual", "localizations": {l: unit(where[l]) for l in LANGS}}})
print(f"{len(known)} texts in {len(data)} of {len(LANGS)} languages, {len(bad)} problems"); print("\n".join(bad[:80])); sys.exit(bool(bad))
