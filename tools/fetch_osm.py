"""Download open map data for Almaty from OpenStreetMap (Overpass API).

Data © OpenStreetMap contributors, licensed under ODbL 1.0.
Output goes to data/osm/*.json (raw Overpass responses).

Usage:  python3 tools/fetch_osm.py
"""
import json
import pathlib
import time
import urllib.parse
import urllib.request

OUT = pathlib.Path(__file__).resolve().parent.parent / "data" / "osm"
OUT.mkdir(parents=True, exist_ok=True)

# Almaty city bounding box: south, west, north, east
BBOX = "43.12,76.70,43.43,77.12"
ENDPOINT = "https://overpass-api.de/api/interpreter"
USER_AGENT = "DaiynBol-open-data-script/0.1 (student DPG project)"

QUERIES = {
    # Schools, kindergartens, colleges, universities + big venues — used to
    # match the official list of reception points by name/number.
    "facilities": f"""
        [out:json][timeout:180];
        (
          nwr["amenity"~"^(school|kindergarten|college|university)$"]({BBOX});
          nwr["leisure"~"^(stadium|sports_centre)$"]["name"]({BBOX});
          nwr["amenity"~"^(theatre|arts_centre|community_centre)$"]["name"]({BBOX});
        );
        out center tags;
    """,
    # Major streets for the offline scheme map.
    "roads": f"""
        [out:json][timeout:180];
        way["highway"~"^(motorway|trunk|primary|secondary)$"]({BBOX});
        out geom tags;
    """,
    # Rivers.
    "rivers": f"""
        [out:json][timeout:180];
        way["waterway"="river"]({BBOX});
        out geom tags;
    """,
    # Pharmacies (reference layer, NOT official reception points).
    "pharmacies": f"""
        [out:json][timeout:180];
        nwr["amenity"="pharmacy"]({BBOX});
        out center tags;
    """,
    # City district boundaries (admin_level 9 in Almaty).
    "districts": f"""
        [out:json][timeout:180];
        area["name:en"="Almaty"]["admin_level"="4"]->.a;
        rel(area.a)["boundary"="administrative"]["admin_level"="9"];
        out tags center;
    """,
}


MIRRORS = [ENDPOINT, "https://overpass.private.coffee/api/interpreter",
           "https://maps.mail.ru/osm/tools/overpass/api/interpreter"]


def run(name: str, query: str) -> None:
    if (OUT / f"{name}.json").exists():
        print(f"{name}: cached")
        return
    data = urllib.parse.urlencode({"data": query}).encode()
    last_error = None
    for attempt in range(10):
        url = MIRRORS[attempt % len(MIRRORS)]
        try:
            req = urllib.request.Request(url, data=data, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=240) as resp:
                body = json.load(resp)
            break
        except Exception as e:  # busy server -> try a mirror
            last_error = e
            print(f"{name}: {url} failed ({e}), retrying")
            time.sleep(min(30 * 2 ** (attempt // len(MIRRORS)), 300))
    else:
        raise SystemExit(f"{name}: all attempts failed: {last_error}")
    (OUT / f"{name}.json").write_text(json.dumps(body, ensure_ascii=False))
    print(f"{name}: {len(body.get('elements', []))} elements")


if __name__ == "__main__":
    for name, q in QUERIES.items():
        run(name, q)
        time.sleep(5)  # be polite to the public Overpass server
