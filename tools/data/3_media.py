# SPDX-License-Identifier: GPL-3.0-or-later
"""Photos, sounds and video from Wikimedia Commons (free licences only, with their authors) and article openings from Wikipedia.
   Usage: 3_media.py credits|photos|texts|sounds|videos. Each step keeps what it already has, so it can be stopped and started."""
import html, io, re, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
from common import *
import groups
sp, wd, gb = load("species.json"), load("wikidata.json"), load("gbif.json")
EU = "AD AL AT BA BE BG BY CH CY CZ DE DK EE ES FI FR GB GR HR HU IE IS IT LI LT LU LV MC MD ME MK MT NL NO PL PT RO RS RU SE SI SK SM TR UA XK".split()
stories = {l.split("|")[0] for l in (ROOT / "tools/stories.txt").read_text().splitlines() if l}
spots = {b for l in (ROOT / "tools/hotspots.txt").read_text().splitlines() if l for b in l.split("|")[8].split(",")}
key = {g: s for s, o in wd.items() for g in o["gbif"]}
seen = {}
for c in EU:
    n, d = gb.get(c, {}).get("0", [0, {}])
    for k, v in d.items():
        if k in key and v >= max(20, n * 2e-6): seen[key[k]] = max(seen.get(key[k], 0), v)
europe = set(seen)
ids = {s["sci"]: i + 1 for i, s in enumerate(sp)}; todo = [s["sci"] for s in sp if s["sci"] in wd]
clean = lambda t: re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", t or ""))).strip()
FREE = re.compile(r"^(cc0|public domain|pd\b|cc by(-sa)? [\d.]+|cc-by(-sa)?-[\d.]+|no restrictions|attribution$)", re.I)
def credits():
    want = {}
    for s in todo:
        o = wd[s]
        for kind, l in (("photo", o["img"][:2]), ("sound", o["aud"][:2]), ("video", o["vid"][:2])):
            for f in l: want[f.replace("_", " ")] = kind
    try: out = load("credits.json")
    except FileNotFoundError: out = {}
    names = [n for n in want if n not in out]
    def ask(c):
        time.sleep(1.5); r = get("https://commons.wikimedia.org/w/api.php", {"action": "query", "format": "json", "titles": "|".join("File:" + n for n in c), "prop": "imageinfo", "iiprop": "url|size|mime|extmetadata", "iiurlwidth": 500, "iiextmetadatafilter": "Artist|LicenseShortName|Credit|Attribution"})
        return r.get("query", {}).get("pages", {}).values()
    with ThreadPoolExecutor(1) as ex:
        for pages in ex.map(ask, chunks(names, 50)):
            for p in pages:
                if "imageinfo" not in p: continue
                i = p["imageinfo"][0]; m = i.get("extmetadata", {}); lic = clean(m.get("LicenseShortName", {}).get("value"))
                if not FREE.match(lic): continue
                who = clean(m.get("Attribution", {}).get("value")) or clean(m.get("Artist", {}).get("value")) or clean(m.get("Credit", {}).get("value")) or "Unknown"
                out[p["title"][5:]] = {"kind": want.get(p["title"][5:]), "author": who[:160], "license": lic, "page": i["descriptionurl"], "thumb": i.get("thumburl"), "url": i["url"], "w": i.get("width", 0), "h": i.get("height", 0), "mime": i.get("mime")}
    save("credits.json", out); print(len(names), "files asked,", len(out), "free", flush=True)
def pick(s, kind):
    cr = load_credits()
    for f in wd[s][{"photo": "img", "sound": "aud", "video": "vid"}[kind]]:
        c = cr.get(f.replace("_", " "))
        if c: return c
_c = None
def load_credits():
    global _c
    if _c is None: _c = load("credits.json")
    return _c
def photos():
    out = D / "photos"; out.mkdir(exist_ok=True); first = sorted(todo, key=lambda s: (s not in stories, s not in spots, s not in europe, -wd[s]["n"]))
    def one(s):
        f = out / f"{ids[s]}.webp"; c = pick(s, "photo")
        if f.exists() or not c or not c["thumb"]: return 0
        big = s in stories; u = c["thumb"]
        if "/thumb/" not in u and c["w"] > 120 and "upload.wikimedia.org" in u:     # small photo: the largest standard thumbnail under its own width, as originals come slowly
            p = u.split("?")[0].split("/commons/")[1]; u = f"https://upload.wikimedia.org/wikipedia/commons/thumb/{p}/{max([b for b in (120, 250, 330) if b < c['w']])}px-{p.rsplit('/', 1)[1]}"
        if big and c["w"] > 960: u = re.sub(r"/(lossy-page1-|lossless-page1-|page1-)?500px-", r"/\g<1>960px-" if "page1" in u else "/960px-", u)
        try:
            time.sleep(.42)    # the picture servers allow about two a second
            im = Image.open(io.BytesIO(get(u, accept="image/*", raw=True))).convert("RGB"); w = 900 if big else 480 if s in europe or s in spots else 360
            if im.width > w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
            if im.height > w * 1.4: im = im.crop((0, round(im.height * .08), im.width, round(im.height * .08) + round(w * 1.3)))
            im.save(f, "WEBP", quality=68 if big else 56 if s in europe else 48, method=6); return 1
        except Exception as e: print("photo", s, e, flush=True); return 0
    n = 0
    # Ready-made thumbnails come quickly. Small photos have none, and the server gives out original files only slowly, so they come last.
    small = []; skip = set()
    for workers, part in ((1, [s for s in first if s not in skip]), (1, small)):
        with ThreadPoolExecutor(workers) as ex:
            for k, r in enumerate(ex.map(one, part)):
                n += r
                if k % 500 == 0: print("photos", k, "of", len(part), n, flush=True)
    print("photos done", n, flush=True)
def texts():
    try: out = load("texts.json")
    except FileNotFoundError: out = {}
    # Wikipedia answers about ten requests a minute from a program without an account, so the choice is limited: in English and Greek the birds of Europe,
    # of the stories and places and the 2,500 best known; in the other languages the stories, the places and the 200 most recorded birds of Europe.
    base = stories | spots; wanted = {True: base | europe | set(sorted(todo, key=lambda s: -wd[s]["n"])[:2500]), False: base | set(sorted(europe, key=lambda s: -seen[s])[:200])}
    for l in LANGS:
        if l in out: continue
        pool = [s for s in todo if l in wd[s]["links"] and s in wanted[l == "en" or l == "el"]]
        back = {}; got = {}
        for s in pool: back.setdefault(wd[s]["links"][l], s)
        def ask(c): time.sleep(6); return get(f"https://{'no' if l == 'nb' else l}.wikipedia.org/w/api.php", {"action": "query", "format": "json", "prop": "extracts", "exintro": 1, "explaintext": 1, "exlimit": 20, "titles": "|".join(c)}, tries=14).get("query", {}).get("pages", {}).values()
        with ThreadPoolExecutor(1) as ex:
            for pages in ex.map(ask, chunks(list(back), 20)):
                for p in pages:
                    t = re.sub(r"\s*\n\s*", "\n", p.get("extract", "")).strip(); t = re.sub(r"\s*\(\s*[;,]?\s*\)", "", re.sub(r"[ \t]+", " ", t))
                    if len(t) > 750:
                        cut = t[:750]; k = max(cut.rfind(". "), cut.rfind(".\n")); t = cut[:k + 1] if k > 200 else cut.rsplit(" ", 1)[0] + " …"
                    if len(t) > 60 and p["title"] in back: got[back[p["title"]]] = [p["title"], t]
        out[l] = got; save("texts.json", out); print("texts", l, len(pool), len(got), flush=True)
def run(*a): return subprocess.run(a, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
def playback(u):
    """The copy Wikimedia keeps for its own players. Original sound files are given out only every few minutes."""
    u = u.split("?")[0]; return u.replace("/commons/", "/commons/transcoded/") + "/" + u.rsplit("/", 1)[1] + (".ogg" if u.lower().endswith(".mp3") else ".mp3")
def sounds():
    out = D / "Media"; out.mkdir(exist_ok=True); n = 0
    for s in sorted(todo, key=lambda s: (s not in stories, s not in spots, -seen.get(s, 0))):
        c = pick(s, "sound")
        if not c or not (s in europe or s in stories or s in spots): continue
        f = out / f"a{ids[s]}.m4a"
        if f.exists(): n += 1; continue
        raw = D / "tmp.audio"
        try: time.sleep(2); raw.write_bytes(get(playback(c["url"]), accept="*/*", raw=True))
        except Exception as e: print("sound", s, e); continue
        r = run("ffmpeg", "-y", "-i", str(raw), "-vn", "-t", "14", "-ac", "1", "-ar", "32000", "-af", "loudnorm=I=-18:TP=-2,afade=t=out:st=13:d=1", "-c:a", "aac", "-b:a", "48k", "-map_metadata", "-1", str(f))
        if r.returncode: print("sound", s, r.stderr[-200:]); f.unlink(missing_ok=True)
        else: n += 1
    print("sounds done", n, flush=True)
def videos():
    out = D / "Media"; out.mkdir(exist_ok=True); n = 0
    pool = [s for s in todo if wd[s]["vid"] and pick(s, "video") and (s in europe or s in stories or s in spots)]; pool.sort(key=lambda s: (s not in stories, s not in spots, -seen.get(s, 0)))
    for s in pool[:40]:
        f = out / f"v{ids[s]}.mp4"; c = pick(s, "video")
        if f.exists(): n += 1; continue
        name = urllib.parse.unquote(c["page"].split("File:")[1])
        r = get("https://commons.wikimedia.org/w/api.php", {"action": "query", "format": "json", "titles": "File:" + name, "prop": "videoinfo", "viprop": "derivatives"}); d = [x for p in r["query"]["pages"].values() for v in p.get("videoinfo", []) for x in v.get("derivatives", [])]
        d = [x for x in d if 300 <= x.get("height", 0) <= 720 and "webm" in x.get("type", "")]; u = min(d, key=lambda x: abs(x["height"] - 480))["src"] if d else c["url"]
        raw = D / "tmp.video"
        try: time.sleep(3); raw.write_bytes(get(u, accept="*/*", raw=True))
        except Exception as e: print("video", s, e); continue
        r = run("ffmpeg", "-y", "-i", str(raw), "-t", "16", "-vf", "scale='min(640,iw)':-2,fps=25,format=yuv420p", "-c:v", "libx264", "-crf", "28", "-preset", "slow", "-c:a", "aac", "-b:a", "48k", "-ac", "1", "-movflags", "+faststart", "-map_metadata", "-1", str(f))
        if r.returncode: print("video", s, r.stderr[-200:]); f.unlink(missing_ok=True)
        else: n += 1
    print("videos done", n, flush=True)
if __name__ == "__main__":
    print(len(todo), "species,", len(europe), "in Europe; missing stories:", [s for s in stories | spots if s not in ids], flush=True)
    for a in sys.argv[1:]: globals()[a]()
