# SPDX-License-Identifier: GPL-3.0-or-later
"""IOC World Bird List (CC BY 3.0), Wikidata (CC0) and GBIF occurrence counts (only CC0 and CC BY records)."""
import openpyxl, sys; from concurrent.futures import ThreadPoolExecutor
from common import *
IOC = dict(en="English", ca="Catalan", hr="Croatian", cs="Czech", da="Danish", nl="Dutch", fi="Finnish", fr="French", de="German", it="Italian", lt="Lithuanian", nb="Norwegian", pl="Polish", pt="Portuguese (Portuguese)", ru="Russian", sr="Serbian", sk="Slovak", es="Spanish", sv="Swedish", tr="Turkish", uk="Ukrainian", be="Belarusian", bg="Bulgarian", et="Estonian", el="Greek", hu="Hungarian", **{"is": "Icelandic"}, lv="Latvian", mk="Macedonian", ro="Romanian", sl="Slovenian")
rows = openpyxl.load_workbook(D / "ioc_multi.xlsx", read_only=True)["List"].iter_rows(values_only=True); head = next(rows); print(head)
col = {l: head.index(h) for l, h in IOC.items() if h in head}; sp = []
for r in rows:
    if r[3]: sp.append({"sci": r[3].strip(), "order": r[1].title(), "family": r[2], "names": {l: str(r[i]).strip() for l, i in col.items() if r[i]}})
by = {s["sci"]: s for s in sp}; genus = None; fam = {}
for r in openpyxl.load_workbook(D / "ioc_master.xlsx", read_only=True)["Master"].iter_rows(min_row=5, values_only=True):
    if r[3]: fam[r[3].strip()] = (r[4] or "").strip()
    if r[5]: genus = r[5].strip()
    if r[6] and not r[7] and (s := by.get(f"{genus} {r[6].strip()}")): s.update(author=r[9], region=r[11], range=r[12], winter=r[13], extinct=bool(r[8]))
save("families.json", fam); print(len(sp), "species", len(fam), "families", sum("author" in s for s in sp), "with author")
# A few large questions to the query service instead of thousands of small ones. Birds are the items with an eBird ID; families are found by name.
# qlever.dev is the University of Freiburg's public mirror of Wikidata; the official service was too slow for lists this long.
PRE = "".join(f"PREFIX {p}: <{u}> " for p, u in {"wdt": "http://www.wikidata.org/prop/direct/", "wikibase": "http://wikiba.se/ontology#", "schema": "http://schema.org/", "rdfs": "http://www.w3.org/2000/01/rdf-schema#"}.items())
def ask(what, where="", tail=""):
    r = get("https://qlever.dev/api/wikidata", data={"query": PRE + f"SELECT ?s {what} WHERE {{ {{ ?s wdt:P3444 [] }} UNION {{ VALUES ?f {{ {FAM} }} ?s wdt:P225 ?f }} {where} }} {tail}"}, accept="application/sparql-results+json")["results"]["bindings"]
    print(what, where[:60], len(r), flush=True); time.sleep(1); return [(b["s"]["value"].rsplit("/", 1)[1], {k: v["value"] for k, v in b.items() if k != "s"}) for b in r]
FAM = " ".join(json.dumps(f) for f in fam); known = set(by) | set(fam)
items = {}
for q, v in ask("?n ?c", "?s wdt:P225 ?n; wikibase:sitelinks ?c."):
    items[q] = {"q": q, "name": v["n"], "n": int(v["c"]), "labels": {}, "links": {}, "gbif": [], "img": [], "aud": [], "vid": [], "iucn": [], "common": {}}
def fill(prop, k, f=lambda v: v):
    for q, v in ask("?v", f"?s wdt:{prop} ?v."):
        if q in items and f(v["v"]) not in items[q][k]: items[q][k].append(f(v["v"]))
from urllib.parse import unquote
last = lambda v: unquote(v.rsplit("/", 1)[-1])
fill("P846", "gbif"); fill("P18", "img", last); fill("P51", "aud", last); fill("P10", "vid", last); fill("P141", "iucn", last)
for l in LANGS:
    w = "no" if l == "nb" else l
    for q, v in ask("?v ?t", f'OPTIONAL {{ ?s rdfs:label ?v. FILTER(LANG(?v) = "{l}") }} OPTIONAL {{ ?a schema:about ?s; schema:isPartOf <https://{w}.wikipedia.org/>; schema:name ?t. }} FILTER(BOUND(?v) || BOUND(?t))'):
        if q in items:
            if "v" in v: items[q]["labels"][l] = v["v"]
            if "t" in v: items[q]["links"][l] = v["t"]
for q, v in ask("?v (LANG(?v) AS ?l)", "?s wdt:P1843 ?v."):
    if q in items: items[q]["common"].setdefault(v["l"], v["v"])
out = {}
for o in items.values():
    if o["name"] not in out or o["n"] > out[o["name"]]["n"]: out[o["name"]] = o
# The 2025 list renamed or split some birds. Those that Wikidata still has under an older scientific name are found by their English name.
key = lambda n: "".join(c for c in n.lower().replace("grey", "gray") if c.isalpha()); taken = {o["q"] for o in out.values() if o["name"] in known}; eng = {}
for o in items.values():
    if o["q"] not in taken:
        for n in (o["labels"].get("en"), o["links"].get("en"), o["common"].get("en")):
            if n: eng.setdefault(key(n), o)
out = {k: v for k, v in out.items() if k in known}; late = 0
for s in sp:
    if s["sci"] not in out and (o := eng.get(key(s["names"]["en"]))): out[s["sci"]] = o; late += 1
print(late, "found by their English name; still missing", sum(s["sci"] not in out for s in sp))
# Some birds have a second item under the new scientific name, without an eBird ID. Their pictures and articles are added by that name.
bare = [n for n in by if n not in out or not out[n]["img"]]; more = 0
for part in chunks(bare, 400):
    v = "VALUES ?n { " + " ".join(json.dumps(n) for n in part) + " } ?s wdt:P225 ?n."
    r = lambda what, w: get("https://qlever.dev/api/wikidata", data={"query": PRE + f"SELECT {what} WHERE {{ {v} {w} }}"}, accept="application/sparql-results+json")["results"]["bindings"]
    for prop, k in (("P18", "img"), ("P51", "aud"), ("P10", "vid"), ("P141", "iucn"), ("P846", "gbif")):
        for b in r("?s ?n ?v", f"?s wdt:{prop} ?v."):
            o = out.setdefault(b["n"]["value"], {"q": last(b["s"]["value"]), "name": b["n"]["value"], "n": 0, "labels": {}, "links": {}, "gbif": [], "img": [], "aud": [], "vid": [], "iucn": [], "common": {}}); x = last(b["v"]["value"])
            if x not in o[k]: o[k].append(x); more += k == "img"
    for b in r("?n ?t ?w", "?a schema:about ?s; schema:isPartOf ?w; schema:name ?t."):
        l = b["w"]["value"].split("//")[1].split(".")[0]; l = "nb" if l == "no" else l
        if "wikipedia" in b["w"]["value"] and l in LANGS and b["n"]["value"] in out: o = out[b["n"]["value"]]; o["n"] += l not in o["links"]; o["links"].setdefault(l, b["t"]["value"])
print(more, "photos found under a second item")
save("wikidata.json", out); save("species.json", sp); print(len(out), "matched;", sum(bool(o["img"]) for o in out.values()), "photos", sum(bool(o["vid"]) for o in out.values()), "videos", sum(bool(o["aud"]) for o in out.values()), "sounds")
