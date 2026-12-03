"""Attach coordinates to the official list of reception points.

Input:
  data/source/open-almaty-2024.tsv  official list (ДЧС г. Алматы, 23.01.2024,
                                    published on open-almaty.kz 18.04.2024)
  data/osm/facilities.json          OSM schools/kindergartens/... (fetch_osm.py)

Method, in order of confidence:
  1. "osm"      – matched to an OSM object of the same kind and number
                  (e.g. "Школа-гимназия № 132" ↔ OSM school with № 132),
                  or by distinctive name for venues and universities.
  2. "address"  – geocoded by exact address via OSM Nominatim.
  3. "street"   – only the street / microdistrict was found: approximate.
  4. "none"     – not found; the point is listed but not drawn on the map.

Output: data/points.geojson, data/points.csv, data/points_report.md
Coordinates © OpenStreetMap contributors (ODbL 1.0).
"""
import csv
import json
import math
import pathlib
import re
import time
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "data" / "source" / "open-almaty-2024.tsv"
OSM = ROOT / "data" / "osm" / "facilities.json"
CACHE = ROOT / "data" / "osm" / "nominatim_cache.json"
USER_AGENT = "DaiynBol-open-data-script/0.1 (student DPG project)"
BBOX = (43.12, 76.70, 43.43, 77.12)  # s, w, n, e


# ---------- classification ----------

def kind_of(name: str) -> str:
    n = name.lower()
    if "ясли" in n or "детский сад" in n or re.search(r"\bсад\b", n):
        return "kindergarten"
    if "университет" in n or "академи" in n or "казну" in n or "казнму" in n or "казумоимя" in n:
        return "university"
    if "колледж" in n or "училище" in n:
        return "college"
    if "стадион" in n or "арена" in n or "спортивно" in n or "трк" in n:
        return "venue"
    if "школ" in n or "гимнази" in n or "лице" in n:
        return "school"
    return "other"


def number_of(text: str):
    m = re.search(r"№\s*(\d+)", text or "")
    if m:
        return int(m.group(1))
    return None


def osm_kind(tags: dict) -> str:
    a = tags.get("amenity", "")
    if a == "kindergarten":
        return "kindergarten"
    if a == "school":
        return "school"
    if a == "college":
        return "college"
    if a == "university":
        return "university"
    return "venue"


def osm_numbers(tags: dict):
    nums = set()
    for key in ("name", "name:ru", "name:kk", "official_name", "ref", "short_name", "alt_name"):
        v = tags.get(key, "")
        for m in re.finditer(r"№\s*(\d+)|(?:^|\s)(\d{1,3})(?:\s|$)", v):
            nums.add(int(m.group(1) or m.group(2)))
    return nums


def norm_street(addr: str) -> str:
    a = addr.lower()
    a = re.sub(r"(ул\.|пр\.|мкр\.|бульвар|пос\.|ул |пр-т|проспект|улица)", " ", a)
    a = re.sub(r"[^а-яёәіңғүұқөһa-z0-9\- ]", " ", a)
    return " ".join(a.split())


def street_token(addr: str) -> str:
    # first meaningful word of the street part, e.g. "туркебаева"
    first = addr.split(",")[0]
    if first.strip().lower().startswith("мкр") and "," in addr and "ул." in addr:
        first = addr.split(",")[1]
    words = [w for w in norm_street(first).split() if len(w) > 2 and not w.isdigit()]
    return words[0][:6] if words else ""


def dist_m(a, b) -> float:
    lat = math.radians((a[0] + b[0]) / 2)
    dx = (a[1] - b[1]) * 111320 * math.cos(lat)
    dy = (a[0] - b[0]) * 110540
    return math.hypot(dx, dy)


# ---------- OSM matching ----------

def load_osm():
    els = json.loads(OSM.read_text())["elements"]
    out = []
    for e in els:
        tags = e.get("tags", {})
        if "lat" in e:
            pos = (e["lat"], e["lon"])
        elif "center" in e:
            pos = (e["center"]["lat"], e["center"]["lon"])
        else:
            continue
        out.append({
            "osm": f"{e['type']}/{e['id']}",
            "kind": osm_kind(tags),
            "nums": osm_numbers(tags),
            "name": tags.get("name", ""),
            "street": (tags.get("addr:street", "") or "").lower(),
            "pos": pos,
        })
    return out


NAMED = {  # distinctive words for points without a number
    "Центральный стадион": ["центральный стадион", "орталық стадион"],
    "Стадион «Динамо»": ["динамо"],
    "Алматы Арена": ["алматы арена", "almaty arena"],
    "Халык Арена": ["халык арена", "halyk arena", "халық арена"],
    "Нархоз": ["нархоз", "narxoz"],
    "аль-Фараби": ["аль-фараби", "әл-фараби", "al-farabi"],
    "Асфендиярова": ["асфендияров"],
    "Абылай хана": ["абылай хан"],
    "Жургенова": ["жургенов", "жүргенов"],
    "Даукеева": ["даукеев", "aues"],
    "Республиканская физико-математическая": ["физико-математическ", "рфмш"],
    "аграрный": ["аграрн"],
    "Назарбаев Интеллектуальная": ["назарбаев интеллектуал", "nazarbayev intellectual"],
    "Чайковского": ["чайковск"],
    "Селезнева": ["хореограф"],
    "Евразийский технологический": ["евразийский технологическ"],
    "академия спорта и туризма": ["спорта и туризма"],
    "гражданской авиации": ["гражданской авиации"],
    "немецкий драматический": ["немецкий"],
    "Египетский": ["египет"],
    "архитектурно-строительная": ["архитектурно-строительн"],
    "путей сообщения": ["путей сообщения"],
}


# Official ids where the automatic OSM match was checked and found wrong
# (e.g. a private kindergarten with the same number). Geocode them instead.
SKIP_OSM = {97, 115, 178, 373}


def match_osm(row, osm, used):
    if int(row["id"]) in SKIP_OSM:
        return None, "none"
    name, addr = row["name"], row["address"]
    k, num = kind_of(name), number_of(name)
    tok = street_token(addr)
    cands = []
    if num is not None and k in ("school", "kindergarten"):
        want = {"school": {"school"}, "kindergarten": {"kindergarten"}}[k]
        cands = [o for o in osm if o["kind"] in want and num in o["nums"]]
        # avoid private kindergartens "№ 5" etc. by checking street when we can
        with_street = [o for o in cands if tok and tok in o["street"]]
        if with_street:
            cands = with_street
        elif len(cands) > 1:
            return None, "ambiguous"
    else:
        for key, words in NAMED.items():
            if key.lower() in name.lower():
                cands = [o for o in osm if any(w in o["name"].lower() for w in words)]
                break
        if len(cands) > 1:
            with_street = [o for o in cands if tok and tok in o["street"]]
            cands = with_street or cands[:1]
    if len(cands) == 1 and cands[0]["osm"] not in used:
        return cands[0], "osm"
    return None, "none"


# ---------- Nominatim ----------

def nominatim(q: str, cache: dict):
    if q in cache:
        return cache[q]
    params = urllib.parse.urlencode({
        "q": q, "format": "jsonv2", "limit": 1, "countrycodes": "kz",
        "viewbox": f"{BBOX[1]},{BBOX[2]},{BBOX[3]},{BBOX[0]}", "bounded": 1,
        "accept-language": "ru",
    })
    req = urllib.request.Request("https://nominatim.openstreetmap.org/search?" + params,
                                 headers={"User-Agent": USER_AGENT})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                res = json.load(r)
            break
        except Exception:
            time.sleep(5 * (attempt + 1))
    else:
        res = []
    time.sleep(1.1)  # Nominatim usage policy: max 1 request per second
    hit = None
    if res:
        hit = {"lat": float(res[0]["lat"]), "lon": float(res[0]["lon"]),
               "type": res[0].get("addresstype") or res[0].get("type"),
               "display": res[0].get("display_name", "")}
    cache[q] = hit
    CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1))
    return hit


def reverse_district(pos, cache):
    key = f"rev:{pos[0]:.5f},{pos[1]:.5f}"
    if key not in cache:
        params = urllib.parse.urlencode({"lat": pos[0], "lon": pos[1], "format": "jsonv2",
                                         "zoom": 14, "accept-language": "ru"})
        req = urllib.request.Request("https://nominatim.openstreetmap.org/reverse?" + params,
                                     headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                cache[key] = json.load(r).get("display_name", "")
        except Exception:
            cache[key] = ""
        time.sleep(1.1)
        CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1))
    return cache[key]


def in_district(display: str, district: str) -> bool:
    return district[:5].lower() in (display or "").lower()


def clean_addr(addr: str) -> str:
    a = addr.replace("пр.", "проспект").replace("ул.", "улица").replace("мкр.", "микрорайон")
    a = a.replace("бульвар", "бульвар")
    a = re.sub(r"\s+", " ", a)
    return a


EXACT = ("building", "house", "place", "amenity", "school", "kindergarten", "college", "university")


def geocode(row, cache):
    addr, dist = row["address"], row["district"]
    ok = lambda h: h and in_district(h["display"], dist)
    # a) the facility itself by name (OSM object not caught by matching)
    num = number_of(row["name"])
    if num is not None:
        label = {"school": "школа", "kindergarten": "детский сад"}.get(kind_of(row["name"]))
        if label:
            h = nominatim(f"{label} № {num}, {dist} район, Алматы", cache)
            if ok(h) and h["type"] in EXACT:
                return h, "address"
    # b) exact address
    full = nominatim(f"{clean_addr(addr)}, {dist} район, Алматы", cache) or \
        nominatim(f"{clean_addr(addr)}, Алматы", cache)
    if ok(full) and full["type"] in EXACT:
        return full, "address"
    # c) street / microdistrict only (drop house number) -> approximate
    street = re.sub(r",?\s*[\d/]+[а-яА-Яa-zA-Z]?\s*$", "", addr).strip(" ,")
    part = nominatim(f"{clean_addr(street)}, {dist} район, Алматы", cache)
    if ok(part):
        return part, "street"
    if ok(full):
        return full, "street"
    return None, "none"


# ---------- main ----------

def main():
    rows = list(csv.DictReader(SRC.open(encoding="utf-8"), delimiter="\t"))
    osm = load_osm()
    cache = json.loads(CACHE.read_text()) if CACHE.exists() else {}
    used, results = set(), []
    for row in rows:
        hit, method = match_osm(row, osm, used)
        pos, osm_id = None, ""
        if hit and not in_district(reverse_district(hit["pos"], cache), row["district"]):
            print(f"    district mismatch for OSM {hit['osm']} -> geocoding")
            hit = None
        if hit:
            used.add(hit["osm"])
            pos, osm_id = hit["pos"], hit["osm"]
        else:
            g, method = geocode(row, cache)
            if g:
                pos = (g["lat"], g["lon"])
        results.append({**row, "kind": kind_of(row["name"]), "method": method,
                        "lat": round(pos[0], 6) if pos else None,
                        "lon": round(pos[1], 6) if pos else None, "osm_id": osm_id})
        print(f"{row['id']:>3} {method:<8} {row['name'][:50]}")

    feats = [{
        "type": "Feature",
        "geometry": {"type": "Point", "coordinates": [r["lon"], r["lat"]]} if r["lat"] else None,
        "properties": {k: r[k] for k in ("id", "district", "name", "address", "kind", "method", "osm_id")},
    } for r in results]
    meta = {
        "source": "Перечень пунктов приема пострадавшего населения, ДЧС г. Алматы (23.01.2024), open-almaty.kz (опубл. 18.04.2024)",
        "coordinates": "© OpenStreetMap contributors, ODbL 1.0",
        "built": time.strftime("%Y-%m-%d"),
    }
    (ROOT / "data" / "points.geojson").write_text(json.dumps(
        {"type": "FeatureCollection", "metadata": meta, "features": feats}, ensure_ascii=False, indent=1))
    with (ROOT / "data" / "points.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["id", "district", "name", "address", "kind", "lat", "lon", "method", "osm_id"])
        w.writeheader()
        for r in results:
            w.writerow({k: r[k] for k in w.fieldnames})

    counts = {}
    for r in results:
        counts[r["method"]] = counts.get(r["method"], 0) + 1
    lines = ["# Качество координат", "", f"Всего точек: {len(results)}", ""]
    for m, label in [("osm", "найдено как объект OSM (точно)"), ("address", "по точному адресу"),
                     ("street", "только улица/микрорайон (приблизительно)"), ("none", "не найдено")]:
        lines.append(f"- {label}: {counts.get(m, 0)}")
    lines += ["", "## Требуют ручной проверки", ""]
    for r in results:
        if r["method"] in ("street", "none"):
            lines.append(f"- №{r['id']} {r['name']} — {r['address']} ({r['method']})")
    (ROOT / "data" / "points_report.md").write_text("\n".join(lines) + "\n")
    print(counts)


if __name__ == "__main__":
    main()
