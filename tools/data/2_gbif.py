# SPDX-License-Identifier: GPL-3.0-or-later
"""How often each species is recorded in each country, and per month, since 2000. Only CC0 and CC BY records are counted. It continues where it stopped."""
from concurrent.futures import ThreadPoolExecutor
from common import *
FIRST = "GR CY GB IE FR ES PT IT DE NL BE DK SE NO FI IS PL HU AT CH CZ RO BG HR ME SI MT EE LV LT TR AL AD BA BY LI LU MC MD MK RS RU SK SM UA XK IL US CA AU NZ ZA IN BR JP KE EG MA AR".split()
cs = [c["iso2"] for c in get("https://api.gbif.org/v1/enumeration/country") if c["iso2"] not in ("ZZ", "XZ", "AA")]; cs = FIRST + [c for c in cs if c not in FIRST]
try: out = load("gbif.json")
except FileNotFoundError: out = {}
def f(a):
    c, m = a; p = {"country": c, "classKey": 212, "limit": 0, "facet": "speciesKey", "facetLimit": 2500, "license": ["CC0_1_0", "CC_BY_4_0"], "year": "2000,2026", "occurrenceStatus": "PRESENT"}
    if m: p["month"] = m
    try: r = get("https://api.gbif.org/v1/occurrence/search", p)
    except RuntimeError: return c, m, 0, None
    return c, m, r["count"], {x["name"]: x["count"] for x in (r["facets"][0]["counts"] if r["facets"] else [])}
jobs = [(c, 0) for c in cs] + [(c, m) for c in FIRST for m in range(1, 13)]  # months only for the 64 countries in FIRST; elsewhere the app says nothing about the season
jobs = [(c, m) for c, m in jobs if str(m) not in out.get(c, {})]; k = 0
with ThreadPoolExecutor(2) as ex:
    for c, m, n, d in ex.map(f, jobs):
        if d is not None: out.setdefault(c, {})[str(m)] = [n, d]
        k += 1
        if k % 20 == 0: save("gbif.json", out); print(k, "of", len(jobs), c, m, flush=True)
save("gbif.json", out); print("done", len(out), "countries", flush=True)
