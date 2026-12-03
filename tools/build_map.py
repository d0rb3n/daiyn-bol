"""Build the compact offline map layers that ship inside the app.

Input:  data/osm/roads.json, rivers.json, pharmacies.json (fetch_osm.py)
Output: data/map_layers.json  — simplified polylines + pharmacy points.

Lines are simplified (Douglas–Peucker, ~12 m tolerance) so the iPhone draws
the whole city smoothly. Data © OpenStreetMap contributors, ODbL 1.0.
"""
import json
import math
import pathlib
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
OSM = ROOT / "data" / "osm"
LAT0 = 43.25
KX = 111320 * math.cos(math.radians(LAT0))
KY = 110540
TOLERANCE_M = 12.0


def to_xy(p):
    return (p[1] * KX, p[0] * KY)


def perp(p, a, b):
    (px, py), (ax, ay), (bx, by) = to_xy(p), to_xy(a), to_xy(b)
    dx, dy = bx - ax, by - ay
    if dx == dy == 0:
        return math.hypot(px - ax, py - ay)
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def simplify(pts, tol=TOLERANCE_M):
    if len(pts) < 3:
        return pts
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        i, j = stack.pop()
        best, idx = 0.0, None
        for k in range(i + 1, j):
            d = perp(pts[k], pts[i], pts[j])
            if d > best:
                best, idx = d, k
        if idx is not None and best > tol:
            keep[idx] = True
            stack += [(i, idx), (idx, j)]
    return [p for p, k in zip(pts, keep) if k]


RANK = {"motorway": 0, "trunk": 0, "primary": 1, "secondary": 2}


def lines(file, kind_fn):
    out = []
    for e in json.loads((OSM / file).read_text())["elements"]:
        geom = e.get("geometry")
        if not geom:
            continue
        pts = simplify([(round(g["lat"], 5), round(g["lon"], 5)) for g in geom])
        tags = e.get("tags", {})
        out.append({
            "k": kind_fn(tags),
            "n": tags.get("name:ru") or tags.get("name", ""),
            "nk": tags.get("name:kk", ""),
            "ne": tags.get("name:en", ""),
            "p": [[p[0], p[1]] for p in pts],
        })
    return out


def main():
    roads = lines("roads.json", lambda t: RANK.get(t.get("highway"), 2))
    rivers = lines("rivers.json", lambda t: 9)
    pharm = []
    for e in json.loads((OSM / "pharmacies.json").read_text())["elements"]:
        pos = (e.get("lat"), e.get("lon")) if "lat" in e else (e["center"]["lat"], e["center"]["lon"])
        t = e.get("tags", {})
        pharm.append({"lat": round(pos[0], 6), "lon": round(pos[1], 6),
                      "n": t.get("name", ""), "h": t.get("opening_hours", ""),
                      "a": " ".join(x for x in (t.get("addr:street", ""), t.get("addr:housenumber", "")) if x)})
    layers = {
        "meta": {"source": "© OpenStreetMap contributors, ODbL 1.0", "built": time.strftime("%Y-%m-%d")},
        "roads": roads, "rivers": rivers, "pharmacies": pharm,
    }
    path = ROOT / "data" / "map_layers.json"
    path.write_text(json.dumps(layers, ensure_ascii=False, separators=(",", ":")))
    n = sum(len(r["p"]) for r in roads + rivers)
    print(f"roads {len(roads)}, rivers {len(rivers)}, pharmacies {len(pharm)}, vertices {n}, "
          f"{path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
