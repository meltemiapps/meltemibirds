# SPDX-License-Identifier: GPL-3.0-or-later
"""Puts everything from build/data into Data/*.db and the small JSON files of MeltemiCore."""
import re, shutil, sqlite3, unicodedata, zlib
from common import *
import groups
sp, wd, gb, fam = load("species.json"), load("wikidata.json"), load("gbif.json"), load("families.json")
def maybe(n, d):
    try: return load(n)
    except FileNotFoundError: return d
cr, tx = maybe("credits.json", {}), maybe("texts.json", {})
OUT = ROOT / "Data"; OUT.mkdir(exist_ok=True); CORE = ROOT / "MeltemiCore/Sources/MeltemiCore/Resources"; CORE.mkdir(exist_ok=True)
fold = lambda s: "".join(c for c in unicodedata.normalize("NFKD", s.replace("ł", "l").replace("ø", "o").replace("đ", "d")) if not unicodedata.combining(c)).lower().replace("ς", "σ")
IUCN = {"Q211005": "LC", "Q719675": "NT", "Q278113": "VU", "Q11394": "EN", "Q219127": "CR", "Q239509": "EW", "Q237350": "EX", "Q3245245": "DD"}
up = lambda s: s[:1].upper() + s[1:]
def db(n):
    (OUT / n).unlink(missing_ok=True); c = sqlite3.connect(OUT / n); c.execute("PRAGMA page_size=4096"); c.execute("PRAGMA journal_mode=OFF"); return c
ids = {s["sci"]: i + 1 for i, s in enumerate(sp)}; b = db("birds.db")
b.executescript("""CREATE TABLE species(id INTEGER PRIMARY KEY, sci TEXT, ord TEXT, family TEXT, grp TEXT, habitat TEXT, iucn TEXT, author TEXT, breeding TEXT, winter TEXT, fame INTEGER, media INTEGER);
CREATE TABLE name(id INTEGER, lang TEXT, name TEXT, fold TEXT, PRIMARY KEY(id, lang)) WITHOUT ROWID; CREATE TABLE family(family TEXT, lang TEXT, title TEXT, PRIMARY KEY(family, lang)) WITHOUT ROWID;
CREATE TABLE presence(country TEXT, id INTEGER, tier INTEGER, rank INTEGER, months INTEGER, PRIMARY KEY(country, id)) WITHOUT ROWID; CREATE TABLE credit(id INTEGER, kind TEXT, author TEXT, license TEXT, page TEXT);""")
stories = [l.split("|") for l in (ROOT / "tools/stories.txt").read_text().splitlines() if l]; own = {r[0]: r[1] for r in stories}
sciall = set(ids); names = {}
DI = {"Lj": "Љ", "LJ": "Љ", "Nj": "Њ", "NJ": "Њ", "Dž": "Џ", "DŽ": "Џ", "lj": "љ", "nj": "њ", "dž": "џ"}; LAT = "abcčćdđefghijklmnoprsštuvzžABCČĆDĐEFGHIJKLMNOPRSŠTUVZŽ"; CYR = "абцчћдђефгхијклмнопрсштувзжАБЦЧЋДЂЕФГХИЈКЛМНОПРСШТУВЗЖ"
def cyrillic(v):
    for a, b in DI.items(): v = v.replace(a, b)
    return v.translate(str.maketrans(LAT, CYR))
def tidy(l, v):
    """One plain name: the list puts alternatives after ; or / and optional words in brackets."""
    v = re.sub(r"^\([^)]*\)\s*(?=\S)", "", re.split(r"\s*[;/]\s*", v)[0]); v = re.sub(r"[()]", "", v) if l == "pl" else re.sub(r"\s*\([^)]*\)?$", "", v) or v
    if l in ("be", "uk"): v = v.translate(str.maketrans("iIcCpPoOeExXaA", "іІсСрРоОеЕхХаА"))     # Latin look-alikes in the sources
    return up(v)
# Greek names that neither source has, for birds with a story.
GREEK = {"Apteryx mantelli": "Κίβι της Βόρειας Νήσου", "Diomedea exulans": "Περιπλανώμενο άλμπατρος", "Pavo cristatus": "Ινδικό παγώνι", "Ramphastos toco": "Τουκάν τόκο"}
REG = dict(NA="North America", MA="Middle America", SA="South America", LA="Latin America", AF="Africa", EU="Eurasia", OR="Oriental Region", AU="Australasia", AO="Atlantic Ocean", PO="Pacific Ocean", IO="Indian Ocean", TrO="Tropical Oceans", TO="Temperate Oceans", NO="Northern Oceans", SO="Southern Oceans", AN="Antarctica")
for s in sp:
    i, o = ids[s["sci"]], wd.get(s["sci"], {}); n = dict(s["names"])
    for l in LANGS:
        if l in n: continue
        for v in ((o.get("labels") or {}).get(l) or (o.get("labels") or {}).get("no" if l == "nb" else l), (o.get("common") or {}).get(l), (o.get("links") or {}).get(l)):
            if v and v not in sciall and v.lower() != s["sci"].lower() and v.split("(")[0].strip() != s["sci"]: n[l] = re.sub(r"\s*\([^)]*\)$", "", v); break
    if s["sci"] in GREEK: n["el"] = GREEK[s["sci"]]
    names[s["sci"]] = n = {l: tidy(l, v) for l, v in n.items() if l in LANGS}; latin = n.get("sr", "")
    if latin: n["sr"] = cyrillic(latin)
    b.executemany("INSERT INTO name VALUES(?,?,?,?)", [(i, l, v, fold(v) + (" " + fold(latin) if l == "sr" else "")) for l, v in n.items()])
    media = 0
    for bit, kind, prop, f in ((1, "photo", "img", D / f"photos/{i}.webp"), (2, "sound", "aud", D / f"Media/a{i}.m4a"), (4, "video", "vid", D / f"Media/v{i}.mp4")):
        c = next((cr[x.replace("_", " ")] for x in o.get(prop, []) if x.replace("_", " ") in cr), None)
        if c and f.exists(): media |= bit; b.execute("INSERT INTO credit VALUES(?,?,?,?,?)", (i, kind, c["author"], c["license"], c["page"]))
    st = "EX" if s.get("extinct") else next((IUCN[q] for q in o.get("iucn", []) if q in IUCN), None)
    b.execute("INSERT INTO species VALUES(?,?,?,?,?,?,?,?,?,?,?,?)", (i, s["sci"], s["order"], s["family"], groups.group(s["order"], s["family"]), own.get(s["sci"]) or groups.habitat(s["family"]), st, s.get("author"), s.get("range"), s.get("winter"), o.get("n", 0), media))
for f, en in fam.items():
    o = wd.get(f, {}); t = {l: v for l, v in (o.get("labels") or {}).items() if l in LANGS and v != f}; t["en"] = en
    for l, v in (o.get("links") or {}).items():
        if v != f: t.setdefault(l, re.sub(r"\s*\([^)]*\)$", "", v))
    b.executemany("INSERT INTO family VALUES(?,?,?)", [(f, l, up(v)) for l, v in t.items()])
key = {}
for s, o in wd.items():
    if s in ids:
        for g in o["gbif"]: key.setdefault(g, s)
pres = {}; used = 0
for c, m in gb.items():
    n, d = m["0"]; d2 = {}
    for k, v in d.items():
        if k in key: d2[key[k]] = d2.get(key[k], 0) + v
    top = sorted((s for s, v in d2.items() if v >= max(3, n * 1e-6)), key=lambda s: -d2[s])
    mon = []
    for x in range(1, 13):
        mn, md = m.get(str(x), [0, {}]); e = {}
        for k, v in md.items():
            if k in key: e[key[k]] = e.get(key[k], 0) + v
        mon.append((mn, e))
    for r, s in enumerate(top):
        share = d2[s] / max(n, 1); tier = 3 if share > 2e-3 else 2 if share > 5e-5 and d2[s] >= 10 else 1
        rate = [e.get(s, 0) / mn if mn > 50 else 0 for mn, e in mon] if all(str(x) in m for x in range(1, 13)) else [0] * 12
        hi = max(rate) or 1; lv = [3 if x >= .6 * hi and x else 2 if x >= .25 * hi and x else 1 if x >= .04 * hi and x else 0 for x in rate]
        pres.setdefault(s, {})[c] = "".join(map(str, lv)); b.execute("INSERT INTO presence VALUES(?,?,?,?,?)", (c, ids[s], tier, r, sum(v << (2 * k) for k, v in enumerate(lv)))); used += 1
b.executescript("CREATE INDEX p ON presence(id); CREATE INDEX g ON species(grp); CREATE INDEX f ON species(family); CREATE INDEX c ON credit(id); ANALYZE;"); b.commit(); b.execute("VACUUM"); b.close()
t = db("texts.db"); t.execute("CREATE TABLE article(id INTEGER, lang TEXT, title TEXT, body BLOB, PRIMARY KEY(id, lang)) WITHOUT ROWID"); na = 0
for l, d in tx.items():
    for s, (title, body) in d.items():
        z = zlib.compressobj(9, zlib.DEFLATED, -15); t.execute("INSERT INTO article VALUES(?,?,?,?)", (ids[s], l, title, z.compress(body.encode()) + z.flush())); na += 1
t.commit(); t.execute("VACUUM"); t.close()
p = db("photos.db"); p.execute("CREATE TABLE photo(id INTEGER PRIMARY KEY, data BLOB)"); np = 0
for f in sorted((D / "photos").glob("*.webp")) if (D / "photos").exists() else []: p.execute("INSERT INTO photo VALUES(?,?)", (int(f.stem), f.read_bytes())); np += 1
p.commit(); p.execute("VACUUM"); p.close()
shutil.rmtree(OUT / "Media", ignore_errors=True); (OUT / "Media").mkdir()
for f in (D / "Media").glob("*") if (D / "Media").exists() else []: shutil.copy(f, OUT / "Media")
for f in CORE.glob("f*.webp"): f.unlink()
feat = []
for sci, hab, en, el in stories:
    i = ids[sci]; s = sp[i - 1]; f = D / f"photos/{i}.webp"
    if f.exists(): shutil.copy(f, CORE / f"f{i}.webp")
    else: print("no photo for", sci)
    feat.append({"id": i, "scientific": sci, "group": groups.group(s["order"], s["family"]), "habitat": hab, "names": names[sci], "story": {"en": en, "el": el}, "seen": pres.get(sci, {})})
j = lambda n, v: (CORE / n).write_text(json.dumps(v, ensure_ascii=False, separators=(",", ":")))
j("featured.json", feat); hs = []
for l in (ROOT / "tools/hotspots.txt").read_text().splitlines():
    if not l: continue
    k, c, la, lo, h, m, en, el, bs = l.split("|"); miss = [x for x in bs.split(",") if x not in ids]
    if miss: print("hotspot", k, "unknown", miss)
    hs.append({"id": k, "country": c, "name": {"en": en, "el": el}, "latitude": float(la), "longitude": float(lo), "habitat": h, "months": [int(x) for x in m.split(",")], "birds": [ids[x] for x in bs.split(",") if x in ids]})
j("hotspots.json", hs)
def thin(r, e):
    out = [r[0]]
    for q in r[1:-1]:
        if abs(q[0] - out[-1][0]) + abs(q[1] - out[-1][1]) >= e: out.append(q)
    return out + [r[-1]]
world = {}; codes = set(gb)
for f in json.loads((D / "ne50.geojson").read_text())["features"]:
    q = f["properties"]; c = q.get("ISO_A2_EH") or q["ISO_A2"]; c = {"-99": {"Kosovo": "XK", "N. Cyprus": "CY", "Somaliland": "SO"}.get(q["NAME"], "")}.get(c, c)
    if len(c) != 2: continue
    g = f["geometry"]; ps = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]; w = world.setdefault(c, {"id": c, "latitude": q["LABEL_Y"], "longitude": q["LABEL_X"], "rings": [], "big": 0})
    size = max(max(x[0] for x in r[0]) - min(x[0] for x in r[0]) for r in ps)
    for r in ps:
        t = thin(r[0], .12 if size < 25 else .3); wide = max(x[0] for x in t) - min(x[0] for x in t)
        if len(t) >= 4 and (wide > (.08 if size < 25 else .6) or wide >= size * .9): w["rings"].append([round(v * 100) for x in t for v in x])
        elif r is max(ps, key=lambda r: len(r[0])): w["rings"].append([round(v * 100) for x in r[0] for v in x])
    w.pop("big", None)
world.get("GR", {}).update(latitude=37.98, longitude=23.73)
j("world.json", sorted(world.values(), key=lambda w: w["id"]))
print(len(sp), "species", sum(len(n) for n in names.values()), "names", used, "presences", na, "articles", np, "photos", len(feat), "stories", len(hs), "places", len(world), "countries")
for l in LANGS: print(l, sum(l in n for n in names.values()), end="; ")
print()
for f in list(OUT.glob("*.db")) + list(CORE.glob("*.json")): print(f.name, round(f.stat().st_size / 1e6, 1), "MB")
