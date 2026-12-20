# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared helpers for the data builder. Everything it downloads stays in build/data."""
import json, pathlib, time, urllib.error, urllib.parse, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[2]; D = ROOT / "build/data"
UA = "MeltemiBirdsDataBuilder/0.1 (open source, GPLv3)"
LANGS = "el en bg be bs ca cs cy da de es et fi fr ga hr hu is it lt lv mk mt nb nl pl pt ro ru sk sl sq sr sv tr uk".split()
def get(url, params=None, data=None, accept="application/json", tries=7, raw=False):
    if params: url += "?" + urllib.parse.urlencode(params, doseq=True)
    for n in range(tries):
        try:
            body = urllib.parse.urlencode(data).encode() if data else None
            with urllib.request.urlopen(urllib.request.Request(url, body, {"User-Agent": UA, "Accept": accept}), timeout=90) as r: b = r.read()
            return b if raw else json.loads(b)
        except urllib.error.HTTPError as e:
            print("HTTP", e.code, url[:60], flush=True)
            if e.code in (400, 404, 410): raise
            time.sleep(max(int(e.headers.get("Retry-After") or 0) if (e.headers.get("Retry-After") or "0").isdigit() else 0, min(60, 2 ** n)))
        except Exception as e: print(repr(e)[:90], url[:60], flush=True); time.sleep(min(60, 2 ** n))
    raise RuntimeError("gave up on " + url[:200])
def load(n): return json.loads((D / n).read_text())
def save(n, v): (D / n).write_text(json.dumps(v, ensure_ascii=False))
def chunks(l, n): return [l[i:i + n] for i in range(0, len(l), n)]
