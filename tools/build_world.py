#!/usr/bin/env python3
"""
build_world.py: buduje wszystkie obszary gry z OpenStreetMap ((c) autorzy OpenStreetMap, ODbL).

Obszary: powiat makowski (bez gminy Rozan) + 10 km wokol Makowa oraz kola o promieniu 10 km wokol
Pultuska, Przasnysza, Ciechanowa, Rozana, Ostroleki, Mlawy i Serocka. Do tego trasy autobusow miedzy wszystkimi parami miast.

Uzycie (robi to workflow .github/workflows/mapy.yml na wyciagu Geofabrik):
  python3 tools/build_world.py region makow makow.osm.pbf        jeden obszar (.osm.pbf albo Overpass .json)
  python3 tools/build_world.py routes trasy.osm.pbf               trasy (drogi, lasy, woda, zabudowa, miejscowosci)
  python3 tools/build_world.py bbox                               zakresy do `osmium extract`

Wynik: data/regions/<id>.bin (format opisany przy write_region), data/regions/<id>.webp, data/routes.json
Wymaga: numpy opencv-python-headless scipy pillow osmium
"""
import collections
import json
import math
import os
import struct
import sys
import types
import zlib

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import nazwy  # noqa: E402
import osm_to_grid as og  # noqa: E402

MPT = 4.32
BLK, CK, GM = 256, 32, 16
RADIUS = 10000.0
CITIES = {  # id: (nazwa, lat, lon, dopelniacz, miejscownik)
    "makow": ("Maków Mazowiecki", 52.8655, 21.0985, "Makowa", "Makowie"),
    "pultusk": ("Pułtusk", 52.7027, 21.0833, "Pułtuska", "Pułtusku"),
    "przasnysz": ("Przasnysz", 53.0190, 20.8807, "Przasnysza", "Przasnyszu"),
    "ciechanow": ("Ciechanów", 52.8814, 20.6197, "Ciechanowa", "Ciechanowie"),
    "rozan": ("Różan", 52.8883, 21.3920, "Różana", "Różanie"),
    "ostroleka": ("Ostrołęka", 53.0862, 21.5758, "Ostrołęki", "Ostrołęce"),
    "mlawa": ("Mława", 53.1128, 20.3841, "Mławy", "Mławie"),
    "serock": ("Serock", 52.5107, 21.0706, "Serocka", "Serocku"),
}
# etykiety Makowa ustalone recznie w pierwszej wersji gry (zlecenia odwoluja sie do tych nazw)
LABELS = {"makow": [["Rynek", 52.86505, 21.10277], ["Zalew", 52.86854, 21.10752], ["Park Sapera", 52.8626, 21.10553], ["Szpital", 52.86109, 21.08747], ["Cmentarz", 52.8538, 21.09113],
          ["Jarmark", 52.87079, 21.09203], ["Mleczarnia", 52.87475, 21.09107], ["Stadion", 52.86043, 21.1099], ["Liceum", 52.86625, 21.09872], ["Stacja wąskotorowa", 52.86594, 21.09146],
          ["Osiedle Ciechanowska", 52.8685, 21.09673], ["Osiedle Rzemiosła", 52.8706, 21.08406], ["Osiedle Pomowskie", 52.87036, 21.11292], ["Osiedle Polna", 52.85981, 21.09396],
          ["Osiedle Królów Polskich", 52.86233, 21.09801], ["Osiedle Grzanka", 52.85814, 21.11151]]}
KIND = ["primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service", "track", "footway", "rail"]
ALIAS = {"motorway": "primary", "trunk": "primary", "road": "living_street", "pedestrian": "living_street", "path": "footway", "steps": "footway", "cycleway": "footway"}
WIDTH = {"primary": 2.0, "secondary": 1.7, "tertiary": 1.5, "unclassified": 1.2, "residential": 1.3, "living_street": 1.2, "service": 0.85, "track": 0.7, "footway": 0.4, "rail": 0.62}


def bbox(cid):
    if cid == "makow":
        return 20.78, 52.62, 21.72, 53.20
    _, la, lo = CITIES[cid][:3]
    dy = (RADIUS + 700) / 111320; dx = dy / math.cos(math.radians(la))
    return lo - dx, la - dy, lo + dx, la + dy


# ------------------------------------------------------------------------------------------ wczytywanie
class Data:
    def __init__(self, path):
        self.points, self.admin = [], []
        ways, rels = {}, []
        if path.endswith(".json"):
            d = json.load(open(path, encoding="utf-8"))["elements"]
            nd = {e["id"]: (e["lon"], e["lat"]) for e in d if e["type"] == "node"}
            for e in d:
                if e["type"] == "node" and e.get("tags"):
                    self.points.append((e["tags"], e["lon"], e["lat"]))
                elif e["type"] == "way":
                    ways[e["id"]] = (e.get("tags", {}), [nd[n] for n in e["nodes"] if n in nd])
                elif e["type"] == "relation":
                    rels.append((e.get("tags", {}), e["id"], [(m.get("role", ""), m["ref"]) for m in e["members"] if m["type"] == "way"]))
        else:
            import osmium
            for o in osmium.FileProcessor(path).with_locations():
                if o.is_node():
                    if len(o.tags):
                        self.points.append((dict(o.tags), o.location.lon, o.location.lat))
                elif o.is_way():
                    ways[o.id] = (dict(o.tags), [(n.location.lon, n.location.lat) for n in o.nodes if n.location.valid()])
                else:
                    t = dict(o.tags)
                    if t.get("type") in ("multipolygon", "boundary"):
                        rels.append((t, o.id, [(m.role, m.ref) for m in o.members if m.type == "w"]))
        self.feats = og.features_from_osm(ways, [r for r in rels if r[0].get("type") == "multipolygon"])
        for t, i, m in rels:
            if t.get("boundary") == "administrative" and t.get("admin_level") in ("6", "7"):
                rings = og.join_rings([ways[w][1] for r, w in m if r != "inner" and w in ways and len(ways[w][1]) > 1])
                if rings:
                    self.admin.append((t, rings))
        print("wczytano", path, "obiekty", len(self.feats), "punkty", len(self.points), "granice", len(self.admin), flush=True)


# ------------------------------------------------------------------------------------------ obszar
POI = {("amenity", "school"): "school", ("amenity", "college"): "school", ("amenity", "university"): "school", ("amenity", "kindergarten"): "kinder", ("amenity", "hospital"): "hospital",
       ("building", "hospital"): "hospital", ("amenity", "clinic"): "clinic", ("amenity", "doctors"): "clinic", ("amenity", "place_of_worship"): "church", ("building", "church"): "church", ("shop", "supermarket"): "shop",
       ("shop", "mall"): "arcade", ("shop", "department_store"): "arcade", ("amenity", "marketplace"): "market", ("amenity", "pub"): "bar", ("amenity", "bar"): "bar",
       ("amenity", "restaurant"): "bar", ("amenity", "townhall"): "office", ("amenity", "post_office"): "office", ("amenity", "police"): "police", ("amenity", "fuel"): "fuel",
       ("amenity", "community_centre"): "culture", ("amenity", "cinema"): "culture", ("amenity", "theatre"): "culture", ("amenity", "bus_station"): "station", ("railway", "station"): "rail",
       ("leisure", "park"): "park", ("leisure", "playground"): "play", ("shop", "chemist"): "drug", ("shop", "cosmetics"): "drug", ("shop", "perfumery"): "drug", ("shop", "car_repair"): "garage",
       ("shop", "bicycle"): "bike", ("amenity", "fire_station"): "fire", ("tourism", "museum"): "culture", ("historic", "castle"): "castle"}
POI.update({("amenity", "courthouse"): "office", ("office", "government"): "office", ("amenity", "bicycle_parking"): "rack", ("amenity", "pharmacy"): "pharm", ("amenity", "atm"): "atm", ("amenity", "bank"): "atm",
            ("amenity", "charging_station"): "charge", ("amenity", "vending_machine"): "vend", ("shop", "alcohol"): "booze", ("shop", "car"): "komis", ("highway", "speed_camera"): "cam"})
# Sieci handlowe dostaja w grze zmyslone nazwy (scripts/shops.gd). Tu tylko rozpoznanie, ktory sklep z mapy jest ktorym.
CHAINS = (("zabka", "ropucha"), ("biedronka", "stonka"), ("dino", "zaury"), ("stokrotka", "zonkil"), ("lidl", "lidzia"), ("kaufland", "kupland"), ("netto", "brutto"), ("aldi", "baldi"), ("lewiatan", "kaszalot"),
          ("topaz", "szmaragd"), ("groszek", "fasolka"), ("delikatesy centrum", "peryferie"), ("carrefour", "kalafior"), ("intermarche", "intermarsz"), ("odido", "oddido"), ("spolem", "razem"), ("gs ", "gees"), ("abc", "xyz"),
          ("mila", "niemila"), ("polomarket", "polemarket"), ("eurocash", "xyz"), ("sklep polski", "razem"), ("chorten", "chochlik"), ("arhelan", "archelon"))


def chain(t):
    """Id zmyslonej sieci albo "sam" dla sklepu bez sieci; None, gdy to nie spozywczy."""
    if t.get("shop") not in ("supermarket", "convenience", "grocery", "general"):
        return None
    n = " ".join(t.get(k, "") for k in ("brand", "name", "operator")).lower().translate(str.maketrans("ąćęłńóśźżé", "acelnoszze")) + " "
    return next((v for k, v in CHAINS if k in n), "sam")


def region(cid, path):
    name, c_lat, c_lon = CITIES[cid][:3]
    D = Data(path)
    for t, lo, la in D.points:                       # dokladny srodek: wezel miasta w OSM
        if t.get("place") in ("town", "city") and t.get("name") == name and cid != "makow":
            c_lat, c_lon = la, lo
    c0 = og.to_metres([[c_lon, c_lat]], c_lon, c_lat)[0]

    def P(ll):
        m = og.to_metres(ll, c_lon, c_lat)
        return np.stack([m[:, 0] / MPT, -m[:, 1] / MPT], 1)
    R = RADIUS / MPT
    pow_, gm = [], []
    for t, rings in D.admin:
        (pow_ if t["admin_level"] == "6" else gm).append((t.get("name", ""), [P(r) for r in rings]))
    x0 = y0 = -R - 6; x1 = y1 = R + 6
    keep = []
    if cid == "makow" and pow_:
        mk = [q for q in pow_ if "makowski" in q[0]][:1]
        for _, rs in mk:
            for r in rs:
                x0, y0 = min(x0, r[:, 0].min() - 6), min(y0, r[:, 1].min() - 6); x1, y1 = max(x1, r[:, 0].max() + 6), max(y1, r[:, 1].max() + 6)
                keep.append(r)
    W = int(math.ceil((x1 - x0) / BLK) * BLK); H = int(math.ceil((y1 - y0) / BLK) * BLK)
    O = np.array([round(-x0 + (W - (x1 - x0)) / 2), round(-y0 + (H - (y1 - y0)) / 2)], float)
    T = lambda ll: P(ll) + O                         # noqa: E731
    CX, CY = O
    print(cid, "siatka", W, H, "srodek", CX, CY, flush=True)
    ip = lambda p: np.round((p - 0.5) * 16).astype(np.int32)  # noqa: E731

    inside = np.zeros((H, W), np.uint8)
    cv2.circle(inside, (int(CX), int(CY)), int(R), 1, -1)
    for r in keep:
        cv2.fillPoly(inside, [ip(r + O)], 1, cv2.LINE_8, 4)
    if cid == "makow":                               # Rozan to osobne miasto: dojazd tylko autobusem
        for n, rs in gm:
            if n.replace("gmina ", "") == "Różan":
                for r in rs:
                    cv2.fillPoly(inside, [ip(r + O)], 0, cv2.LINE_8, 4)

    # --------------------------------------------------------------- budynki
    bl, cov = [], np.zeros((H, W), np.uint8)
    for f in D.feats:
        if f.kind == "poly" and f.tags.get("building", "no") not in ("no", "roof", "greenhouse"):
            ring = T(f.rings[0]); c = ring.mean(0)
            if len(ring) >= 4 and 4 <= c[0] < W - 4 and 4 <= c[1] < H - 4 and inside[int(c[1]), int(c[0])]:
                bl.append((f, ring))
    for f, ring in bl:
        a, b = np.floor(ring.min(0)).astype(int) - 1, np.ceil(ring.max(0)).astype(int) + 2
        a = np.maximum(a, 0); b = np.minimum(b, [W, H])
        if (b - a).max() > 200 or (b - a).min() < 1:
            continue
        m = np.zeros(((b[1] - a[1]) * 4, (b[0] - a[0]) * 4), np.uint8)
        cv2.fillPoly(m, [np.round((ring - a) * 64).astype(np.int32)], 255, cv2.LINE_8, 4)
        s = cov[a[1]:b[1], a[0]:b[0]]
        np.maximum(s, m.reshape(b[1] - a[1], 4, b[0] - a[0], 4).mean((1, 3)).astype(np.uint8), out=s)

    # --------------------------------------------------------------- podloze
    und = np.full((H, W), 4, np.uint8); known = np.zeros((H, W), bool)
    small = cv2.resize(cov, (W // 4, H // 4), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    dens = cv2.resize(cv2.blur(small, (11, 11)), (W, H), interpolation=cv2.INTER_LINEAR)
    near = cv2.dilate((cov > 60).astype(np.uint8), np.ones((15, 15))) > 0
    ar = []
    for f in D.feats:
        if f.kind != "poly" or "building" in f.tags:
            continue
        g = og.ground_rule(f.tags)
        if g is None:
            t = f.tags
            if t.get("amenity") in ("parking", "marketplace", "bus_station", "fuel") or t.get("place") == "square" or t.get("landuse") == "religious" or t.get("highway") == "pedestrian":
                g = (1, 36)
            elif t.get("amenity") in ("school", "kindergarten", "hospital", "college", "university"):
                g = (5, 24)
        if g:
            ar.append((g[1], g[0], f))
    for _p, c, f in sorted(ar, key=lambda a: a[0]):
        ps = [ip(T(r)) for r in f.rings]
        a = np.maximum(ps[0].min(0) // 16 - 1, 0); b = np.minimum(ps[0].max(0) // 16 + 3, [W, H])
        if (b <= a).any():
            continue
        m = np.zeros((b[1] - a[1], b[0] - a[0]), np.uint8)
        cv2.fillPoly(m, [ps[0] - a * 16], 1, cv2.LINE_8, 4)
        for h in ps[1:]:
            cv2.fillPoly(m, [h - a * 16], 0, cv2.LINE_8, 4)
        und[a[1]:b[1], a[0]:b[0]][m > 0] = c
        known[a[1]:b[1], a[0]:b[0]][m > 0] = True
    und[~known & (dens > 0.10)] = 1
    und[~known & (dens <= 0.10) & near] = 5
    und[(und == 2) & (dens > 0.19)] = 1
    for f in D.feats:
        if f.kind == "line" and f.tags.get("waterway") in og.WATER_LINES and f.tags.get("tunnel") not in ("yes", "culvert"):
            cv2.polylines(und, [ip(T(f.rings[0]))], False, 7, max(1, int(round(og.WATER_LINES[f.tags["waterway"]] * 1.1))), cv2.LINE_8, 4)

    # --------------------------------------------------------------- drogi
    nid, nodes, ways, names = {}, [], [], {"": 0}
    for f in D.feats:
        t = f.tags; hw = t.get("highway")
        if f.kind != "line" or t.get("tunnel") in ("yes", "building_passage") or t.get("indoor") == "yes" or t.get("area") == "yes":
            continue
        if hw is None and t.get("railway") == "rail" and t.get("service") is None:
            k = 9
        elif hw is None:
            continue
        else:
            b = hw.replace("_link", ""); b = ALIAS.get(b, b)
            if b not in KIND or t.get("footway") in ("sidewalk", "crossing") or t.get("access") in ("no",):
                continue
            k = KIND.index(b)
            if k == 6 and t.get("service") in ("parking_aisle", "drive-through"):
                continue
        ms = int(t["maxspeed"]) if t.get("maxspeed", "").isdigit() else 0          # ograniczenie z mapy, 0 = brak danych
        wd = WIDTH[KIND[k]] * (0.72 if "_link" in (hw or "") else 1.0)
        one = t.get("oneway") in ("yes", "1") and k <= 6
        if one and k <= 2:
            wd *= 0.72
        nm = t.get("name", "")
        if not nm and t.get("ref") and k <= 2:
            nm = ("S" if False else "DK" if k == 0 and not t["ref"].startswith("S") else "DW" if k == 1 else "") + t["ref"].split(";")[0]
        p = T(f.rings[0]); q0 = np.clip(p.astype(int), 0, [W - 1, H - 1])
        ok = (inside[q0[:, 1], q0[:, 0]] > 0) & (p[:, 0] > 3) & (p[:, 1] > 3) & (p[:, 0] < W - 3) & (p[:, 1] < H - 3)
        idx = []
        for i in range(len(p) + 1):
            if i < len(p) and ok[i]:
                key = (round(p[i, 0], 2), round(p[i, 1], 2))
                if key not in nid:
                    nid[key] = len(nodes); nodes.append(key)
                if not idx or idx[-1] != nid[key]:
                    idx.append(nid[key])
            else:
                if len(idx) > 1:
                    ways.append([k, wd, one, nm, idx, ms])
                idx = []
    drive = lambda w: w[0] <= 6                      # noqa: E731
    cnt = collections.Counter()
    for w in ways:
        for i, n in enumerate(w[4]):
            cnt[n] += 1 if 0 < i < len(w[4]) - 1 else 2
    N0 = np.array(nodes)
    for w in ways:                                   # uproszczenie z zachowaniem skrzyzowan
        idx = w[4]; keepi = [0]
        for i in range(1, len(idx)):
            if cnt[idx[i]] > 1 or i == len(idx) - 1:
                a = keepi[-1]
                if i - a > 1:
                    seg = N0[idx[a:i + 1]]; ap = cv2.approxPolyDP(seg.astype(np.float32).reshape(-1, 1, 2), 0.12 if w[0] < 7 else 0.3, False).reshape(-1, 2)
                    for q in ap[1:-1]:
                        keepi.append(a + int(np.hypot(*(seg - q).T).argmin()))
                keepi.append(i)
        w[4] = [idx[i] for i in sorted(set(keepi))]
    par = list(range(len(nodes)))

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]; a = par[a]
        return a
    for w in ways:
        if drive(w):
            for a, z in zip(w[4], w[4][1:]):
                par[find(a)] = find(z)
    comp = collections.Counter(find(w[4][0]) for w in ways if drive(w))
    big = comp.most_common(1)[0][0]
    ways = [w[:5] + [drive(w) and find(w[4][0]) == big, w[5]] for w in ways if len(w[4]) > 1]
    # przenumerowanie wezlow
    used = sorted({n for w in ways for n in w[4]}); re_ = {n: i for i, n in enumerate(used)}
    ND = N0[used].astype(np.float32)
    for w in ways:
        w[4] = [re_[n] for n in w[4]]; w[3] = names.setdefault(w[3], len(names))
    km = sum(np.hypot(*np.diff(ND[w[4]], axis=0).T).sum() for w in ways if w[5]) * MPT / 1000
    road = np.zeros((H, W), np.uint8)
    for want, ks in ((8, (3, 4, 5, 6)), (10, (1, 2)), (9, (0,))):
        for w in ways:
            if w[5] and w[0] in ks:
                cv2.polylines(road, [ip(ND[w[4]])], False, want, max(1, int(round(w[1] + 0.4))), cv2.LINE_8, 4)
    reg = und.copy()
    dense = dens > 0.055
    rm = road > 0
    und[rm & (und != 7) & (dense | np.isin(und, (1, 2, 3)))] = 1
    und[rm & (und != 7) & ~dense & np.isin(und, (4, 5, 6, 11))] = 5
    cls = und.copy(); cls[rm] = road[rm]
    cls[(cov >= 128) & ~rm & (und != 7)] = 12
    cov[rm] = np.minimum(cov[rm], 90)
    out = inside == 0
    cls[out] = 13; und[out] = 13; cov[out] = 0
    pk = (cls << 4) | und

    blds = og.make_buildings(bl, reg, types.SimpleNamespace(min_area=1.0))
    tags = {}
    for f, ring in bl:
        c = ring[:-1].mean(0); tags[(round(c[0]), round(c[1]))] = f.tags
    for q in blds:
        p = np.array(q["p"]).reshape(-1, 2).mean(0); t = tags.get((round(p[0]), round(p[1])), {})
        if t.get("building") in ("church", "chapel", "cathedral") or t.get("amenity") == "place_of_worship":
            if "q" in q or len(q["p"]) > 8:
                q["t"] = 6; q["n"] = 3
    print("budynki", len(blds), "drogi", len(ways), "wezly", len(ND), "km %.0f" % km, flush=True)

    # --------------------------------------------------------------- miejscowosci, punkty, rekwizyty
    G = np.zeros((H // GM, W // GM), np.uint8); gnames = [""]
    pn = lambda s: s.replace("powiat ", "").strip()  # noqa: E731
    PW = [(n, [(r + O) / GM for r in rs]) for n, rs in pow_]
    for n, rs in gm:
        m = np.zeros_like(G)
        for r in rs:
            cv2.fillPoly(m, [np.round((r + O) / GM * 16 - 8).astype(np.int32)], 1, cv2.LINE_8, 4)
        if m.sum() < 3:
            continue
        ys, xs = np.nonzero(m); cxy = (float(np.median(xs)), float(np.median(ys))); pw = ""
        j = len(xs) // 2; pt = (float(xs[j]), float(ys[j]))
        for q, rs2 in PW:
            if any(cv2.pointPolygonTest(r.astype(np.float32).reshape(-1, 1, 2), pt, False) >= 0 for r in rs2):
                pw = pn(q)
        gnames.append([n.replace("gmina ", ""), pw]); G[m > 0] = len(gnames) - 1
    inn = lambda q: 3 < q[0] < W - 3 and 3 < q[1] < H - 3 and inside[int(q[1]), int(q[0])]  # noqa: E731
    places, labels, stops, stn = [], [], [], None
    lamps, trees, cross = [], [], []
    raw = []
    for t, lo, la in D.points:
        q = T([[lo, la]])[0]
        if not inn(q):
            continue
        q = [round(float(q[0]), 1), round(float(q[1]), 1)]
        pl = t.get("place")
        if pl in ("city", "town", "village", "hamlet") and t.get("name"):
            places.append([t["name"], *q, pl, int(G[int(q[1]) // GM, int(q[0]) // GM])])
        elif pl in ("suburb", "quarter", "neighbourhood") and t.get("name") and cid != "makow":
            labels.append([t["name"], *q])
        h = t.get("highway")
        if h == "street_lamp":
            lamps.append(q)
        elif h == "crossing":
            cross.append(q)
        elif h == "bus_stop":
            stops.append(q)
        elif t.get("natural") == "tree":
            trees.append(q)
        for (a, b), k in POI.items():
            if t.get(a) == b:
                raw.append([k, *q, 4.0] + ([t.get("name", "")] if k == "office" else [])); break
        if chain(t):
            raw.append(["disc", *q, 4.0, chain(t)])
        if "shop" in t:
            raw.append(["_s", *q, 3.0])
    pitch = []
    for f in D.feats:
        if f.kind != "poly":
            continue
        t = f.tags; p = None
        if t.get("leisure") == "pitch" and "soccer" in t.get("sport", "soccer") or t.get("leisure") in ("stadium", "sports_centre") and t.get("sport") == "soccer" and "building" not in t:
            p = T(f.rings[0]); (cx, cy), (w_, h_), a = cv2.minAreaRect(p.astype(np.float32))
            if w_ < h_:
                w_, h_, a = h_, w_, a + 90
            if inn((cx, cy)) and 13 < w_ < 30 and 8 < h_ < 21:
                pitch.append(["pitch", round(cx, 1), round(cy, 1), round(w_, 1), round(h_, 1), round(math.radians(a), 3)])
        hit = [k for (a, b), k in POI.items() if t.get(a) == b]
        if hit or "shop" in t:
            p = T(f.rings[0]); c = p.mean(0); r = float(math.sqrt(max(1, cv2.contourArea(p.astype(np.float32))) / math.pi))
            if inn(c):
                c = [round(float(c[0]), 1), round(float(c[1]), 1)]
                for k in hit[:1]:
                    raw.append([k, *c, round(r, 1)] + ([t.get("name", "")] if k == "office" else []))
                if chain(t):
                    raw.append(["disc", *c, round(r, 1), chain(t)])
                if "shop" in t:
                    raw.append(["_s", *c, 3.0])
    S = np.array([r[1:3] for r in raw if r[0] == "_s"]).reshape(-1, 2); left = np.ones(len(S), bool)
    for _ in range(12):                               # pasaze: skupiska sklepow
        if left.sum() < 5:
            break
        L = S[left]; n = [(np.hypot(*(L - q).T) < 24).sum() for q in L]; i = int(np.argmax(n))
        if n[i] < 5:
            break
        g = np.hypot(*(S - L[i]).T) < 24; c = S[g & left].mean(0); raw.append(["arcade", round(float(c[0]), 1), round(float(c[1]), 1), 12.0]); left &= ~g
    poi = []
    for r in sorted((r for r in raw if r[0] != "_s"), key=lambda r: -r[3]):
        if all(q[0] != r[0] or math.hypot(q[1] - r[1], q[2] - r[2]) > (14 if r[0] not in ("bar", "clinic") else 25) for q in poi):
            poi.append(r)
    pitch.sort(key=lambda q: -q[3] * q[4]); poi += pitch[:40]
    st = [r for r in poi if r[0] == "station"] or [["station", *q, 3.0] for q in sorted(stops, key=lambda q: math.hypot(q[0] - CX, q[1] - CY))[:1]] or [["station", CX, CY, 3.0]]
    stn = min(st, key=lambda r: math.hypot(r[1] - CX, r[2] - CY))[1:3]
    for n, la, lo in LABELS.get(cid, []):
        q = T([[lo, la]])[0]; labels.append([n, round(float(q[0]), 1), round(float(q[1]), 1)])
    if cid != "makow":
        labels.insert(0, ["Centrum", round(float(CX), 1), round(float(CY), 1)])
    meta = dict(id=cid, name=name, gen=CITIES[cid][3], loc=CITIES[cid][4], w=W, h=H, mpt=MPT, blk=BLK, ck=CK, gm=GM, center=[float(CX), float(CY)], radius=round(R, 1), ov=3 if W > 6000 else 2,
                gminas=gnames, places=places, labels=labels, poi=poi, stops=stops, station=stn, km=round(km), nb=len(blds), names=[k for k, _ in sorted(names.items(), key=lambda q: q[1])])
    write_region(cid, meta, pk, cov, blds, ND, ways, G, lamps, trees, cross)
    overview(cid, meta, cls, und, ND, ways, G, inside)


def write_region(cid, meta, pk, cov, blds, ND, ways, G, lamps, trees, cross):
    """Plik: 'SZR2', u32 dlugosc naglowka, naglowek JSON, dane. Naglowek["sec"]: nazwa -> [offset, dlugosc zlib, dlugosc surowa].
    Bloki terenu 256 x 256 kafli (sekcja blk: i32 [offset, zlib, surowa] na blok, wiersz po wierszu; 0 = pusty, poza mapa):
      65536 B klasa<<4|podloze, 65536 B pokrycie budynkami, 64 x u16 liczba budynkow w chunkach 32 x 32, budynki, u16 n + n x (i16 x, i16 y) x 3 (latarnie, drzewa, przejscia); wspolrzedne lokalne x 100.
    Budynek: u8 punkty, u8 typ | dach << 3 | (q ? 32 : 0), u8 kondygnacje, u8 sciana | dach_kolor << 4, [i16 x, i16 y, u16 hw, u16 hh, i16 kat x 10000] gdy q, inaczej punkty i16."""
    H, W = pk.shape; bw, bh = W // BLK, H // BLK; body = bytearray(); sec = {}

    def put(b):
        z = zlib.compress(bytes(b), 9); o = len(body); body.extend(z); return [o, len(z), len(b)]
    per = collections.defaultdict(lambda: collections.defaultdict(list)); prop = [collections.defaultdict(list) for _ in range(3)]
    for q in blds:
        p = np.array(q["p"]).reshape(-1, 2); c = p.mean(0); bx, by = int(c[0]) // BLK, int(c[1]) // BLK
        lx, ly = c[0] - bx * BLK, c[1] - by * BLK; o = np.array([bx * BLK, by * BLK]); e = lambda v: int(max(-32700, min(32700, round(v * 100))))  # noqa: E731
        a = struct.pack("<BBBB", min(len(p), 255) if "q" not in q else 4, q["t"] | q["r"] << 3 | (32 if "q" in q else 0), q["n"], q["w"] | q["c"] << 4)
        if "q" in q:
            g = q["q"]; an = (g[4] + math.pi) % (2 * math.pi) - math.pi; a += struct.pack("<hhHHh", e(g[0] - o[0]), e(g[1] - o[1]), int(g[2] * 100), int(g[3] * 100), int(an * 10000))
        else:
            for x, y in p[:255] - o:
                a += struct.pack("<hh", e(x), e(y))
        per[(bx, by)][int(ly) // CK * 8 + int(lx) // CK].append(a)
    for i, l in enumerate((lamps, trees, cross)):
        for x, y in l:
            prop[i][(int(x) // BLK, int(y) // BLK)].append(struct.pack("<hh", int((x % BLK) * 100), int((y % BLK) * 100)))
    idx = np.zeros((bw * bh, 3), np.int32)
    for by in range(bh):
        for bx in range(bw):
            a = pk[by * BLK:(by + 1) * BLK, bx * BLK:(bx + 1) * BLK]
            if (a == 0xDD).all():
                continue
            cb = per.get((bx, by), {}); r = a.tobytes() + cov[by * BLK:(by + 1) * BLK, bx * BLK:(bx + 1) * BLK].tobytes() + struct.pack("<64H", *[len(cb.get(i, [])) for i in range(64)])
            r += b"".join(b"".join(cb.get(i, [])) for i in range(64))
            for pr in prop:
                l = pr.get((bx, by), []); r += struct.pack("<H", len(l)) + b"".join(l)
            idx[by * bw + bx] = put(r)
    sec["blk"] = put(idx.tobytes())
    # drogi: kawalki po <= 12 kafli posortowane po chunkach, zeby gra niczego nie liczyla przy wczytywaniu
    cw, ch = W // CK, H // CK; pf, pi, dc, deg = [], [], {}, np.zeros(len(ND), np.uint8); adj = collections.defaultdict(list)
    for wi, (k, wd, one, nm, ii, dr, _ms) in enumerate(ways):
        cum = 0.0
        for n, m in zip(ii, ii[1:]):
            a, b = ND[n].astype(float), ND[m].astype(float); L = math.dist(a, b); c = max(1, math.ceil(L / 12))
            for j in range(c):
                p, q = a + (b - a) * j / c, a + (b - a) * (j + 1) / c; mid = (p + q) / 2
                pi.append((int(mid[1]) // CK * cw + int(mid[0]) // CK, wi, n, m)); pf.append((*p, *q, cum + L * j / c))
            cum += L
            if dr:
                deg[n] = min(255, deg[n] + 1); deg[m] = min(255, deg[m] + 1); adj[n].append((m, wi, 1)); adj[m].append((n, wi, 0 if one else 1))
        for n in ii:
            dc[(n, k, round(wd, 2))] = wi
    pi = np.array(pi, np.int32); pf = np.array(pf, np.float32); od = np.argsort(pi[:, 0], kind="stable"); pi, pf = pi[od], pf[od]
    sec["pf"] = put(pf.tobytes()); sec["pi"] = put(pi[:, 1:].tobytes()); sec["ps"] = put(np.searchsorted(pi[:, 0], np.arange(cw * ch + 1)).astype(np.int32).tobytes())
    d = np.array([(int(ND[n][1]) // CK * cw + int(ND[n][0]) // CK, n, wi) for (n, k, w_), wi in dc.items()], np.int32); d = d[np.argsort(d[:, 0], kind="stable")]
    sec["di"] = put(d[:, 1:].tobytes()); sec["ds"] = put(np.searchsorted(d[:, 0], np.arange(cw * ch + 1)).astype(np.int32).tobytes())
    st, al = [0], []
    for n in range(len(ND)):
        al += adj.get(n, []); st.append(len(al))
    sec["as"] = put(np.array(st, np.int32).tobytes()); sec["al"] = put(np.array(al, np.int32).reshape(-1, 3).tobytes()); sec["nd"] = put(ND.astype(np.float32).tobytes()); sec["dg"] = put(deg.tobytes())
    sec["wk"] = put(bytes(w[0] for w in ways)); sec["ww"] = put(bytes(int(round(w[1] * 100)) for w in ways)); sec["wf"] = put(bytes((1 if w[5] else 0) | (2 if w[2] else 0) for w in ways)); sec["wn"] = put(np.array([w[3] for w in ways], np.int32).tobytes())
    sec["wv"] = put(bytes(min(200, w[6]) for w in ways))
    sec["gm"] = put(G.tobytes())
    meta["sec"] = sec; nazwy.rename(meta); hd = json.dumps(meta, ensure_ascii=False, separators=(",", ":")).encode()
    out = os.path.join(REPO, "data/regions"); os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, cid + ".bin"), "wb") as fh:
        fh.write(b"SZR2" + struct.pack("<I", len(hd)) + hd + body)
    print(cid, "plik %.2f MB" % ((len(hd) + len(body)) / 1e6), "poi", dict(collections.Counter(q[0] for q in meta["poi"])), "gminy", [g[0] for g in meta["gminas"][1:]], "miejscowosci", len(meta["places"]), flush=True)


def overview(cid, meta, cls, und, ND, ways, G, inside):
    ov = meta["ov"]; H, W = cls.shape; pal = np.zeros((16, 3), np.uint8)
    for k, c in {1: "3c3f45", 2: "43474a", 3: "4a4652", 4: "2f3a2c", 5: "35492f", 6: "1f3a26", 7: "2a5d78", 8: "5a5c60", 9: "5a5c60", 10: "5a5c60", 11: "3b4a40", 12: "8d8779", 13: "0d0f12"}.items():
        pal[k] = [int(c[i:i + 2], 16) for i in (4, 2, 0)]
    img = np.zeros((H // ov, W // ov, 3), np.uint8)
    for y in range(0, H // ov, 512):                  # pasami, zeby nie trzymac calosci RGB w pamieci
        s = np.where(cls[y * ov:(y + 512) * ov] == 12, 12, und[y * ov:(y + 512) * ov]); s = s[: s.shape[0] // ov * ov, : W // ov * ov]
        a = cv2.resize(pal[s], (W // ov, s.shape[0] // ov), interpolation=cv2.INTER_AREA); img[y:y + a.shape[0]] = a
    g = cv2.resize(G, (W // ov, H // ov), interpolation=cv2.INTER_NEAREST); e = (cv2.morphologyEx(g, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8)) > 0) & (img.sum(2) > 60)
    img[e] = (150, 90, 170)
    for k, col, th in ((9, (90, 90, 100), 1), (6, (118, 112, 110), 1), (4, (158, 152, 150), 1), (5, (158, 152, 150), 1), (3, (148, 142, 140), 1), (2, (180, 208, 214), 2), (1, (120, 214, 240), 2), (0, (80, 160, 246), 3)):
        for w in ways:
            if w[0] == k and (w[5] or k == 9):
                cv2.polylines(img, [np.round(ND[w[4]] / ov * 16).astype(np.int32)], False, col, th, cv2.LINE_AA, 4)
    cv2.imwrite(os.path.join(REPO, "data/regions", cid + ".webp"), img, [cv2.IMWRITE_WEBP_QUALITY, 88])


# ------------------------------------------------------------------------------------------ trasy autobusow
def routes(path):
    from scipy.sparse import csr_matrix
    from scipy.sparse.csgraph import dijkstra
    D = Data(path); LA, LO = 52.85, 21.0; M = lambda ll: og.to_metres(ll, LO, LA) * [1, -1]  # noqa: E731
    X0, Y0, CELL, SW, SH = -62000, -62000, 50, 2500, 2400; land = np.zeros((SH, SW), np.uint8); nid, ND, E, ref = {}, [], [], {}
    SP = {"motorway": 28, "trunk": 25, "primary": 22, "secondary": 18, "tertiary": 12, "unclassified": 7, "residential": 6}
    for f in D.feats:
        t = f.tags
        if f.kind == "poly":
            v = 1 if t.get("landuse") == "forest" or t.get("natural") == "wood" else 2 if t.get("landuse") == "residential" else 3 if t.get("natural") == "water" else 0
            if v:
                cv2.fillPoly(land, [np.round((M(f.rings[0]) - [X0, Y0]) / CELL).astype(np.int32)], v)
        elif t.get("highway", "").replace("_link", "") in SP:
            sp = SP[t["highway"].replace("_link", "")]; q = f.rings[0]; ii = []
            for lo, la in q:
                k = (round(lo, 7), round(la, 7))
                if k not in nid:
                    nid[k] = len(ND); ND.append(k)
                ii.append(nid[k])
            for a, b in zip(ii, ii[1:]):
                E.append((a, b, sp, t.get("oneway") in ("yes", "1") or t.get("junction") == "roundabout")); ref[(a, b)] = ref[(b, a)] = t.get("ref", "").split(";")[0] + ("" if t.get("ref") else "")
    P = M(np.array(ND)); a, b, s = (np.array([e[i] for e in E]) for i in range(3)); L = np.hypot(*(P[a] - P[b]).T); r = np.array([e[3] for e in E])
    I = np.concatenate([a, b[~r]]); J = np.concatenate([b, a[~r]]); V = np.concatenate([L / s, (L / s)[~r]]) + 1e-6
    A = csr_matrix((V, (I, J)), (len(P), len(P))); ids = list(CITIES); major = np.zeros(len(P), bool); major[np.concatenate([a[s >= 12], b[s >= 12]])] = True
    ct = []
    for c in ids:
        q = M([[CITIES[c][2], CITIES[c][1]]])[0]; d = np.hypot(*(P - q).T); d[~major] = 1e12; ct.append(int(d.argmin()))
    dist, pred = dijkstra(A, indices=ct, return_predecessors=True); pl = [(t["name"], M([[lo, la]])[0]) for t, lo, la in D.points if t.get("place") in ("village", "town", "city") and "name" in t]
    out = {}
    for i, x in enumerate(ids):
        for j, y in enumerate(ids):
            if j <= i or not np.isfinite(dist[i, ct[j]]):
                continue
            n, seq = ct[j], []
            while n != ct[i] and n >= 0:
                seq.append(n); n = pred[i, n]
            seq = [ct[i]] + seq[::-1]; p = P[seq]; cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); sp = cv2.approxPolyDP(p.astype(np.float32).reshape(-1, 1, 2), 14, False).reshape(-1, 2)
            step = np.arange(0, cum[-1], 100); q = np.stack([np.interp(step, cum, p[:, k]) for k in (0, 1)], 1); d = np.gradient(q, axis=0); d /= np.hypot(*d.T)[:, None] + 1e-9; nn = np.stack([-d[:, 1], d[:, 0]], 1); side = []
            for sg in (-1, 1):
                z = ((q + nn * sg * 75 - [X0, Y0]) / CELL).astype(int); side.append("".join(str(land[min(max(v, 0), SH - 1), min(max(u, 0), SW - 1)]) for u, v in z))
            vil = []
            for nm, c in pl:
                dd = np.hypot(*(q - c).T); k = int(dd.argmin())
                if dd[k] < 700 and 900 < step[k] < cum[-1] - 900:
                    vil.append([nm, int(step[k])])
            refs, last = [], None
            for k, (u, v) in enumerate(zip(seq, seq[1:])):
                rr = ref.get((u, v), "")
                if rr and rr != last:
                    refs.append([rr, int(cum[k])]); last = rr
            out[x + "-" + y] = dict(km=round(cum[-1] / 1000, 1), p=[int(v) for z in sp for v in z], l=side[0], r=side[1], v=sorted(vil, key=lambda q: q[1]), ref=refs); print(x, y, round(cum[-1] / 1000, 1), len(sp), [q[0] for q in refs][:6])
    for q in out.values():
        q["v"] = [[nazwy.place(v[0])] + v[1:] for v in q["v"]]
    json.dump(out, open(os.path.join(REPO, "data/routes.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    if sys.argv[1] == "bbox":
        for c in CITIES:
            print(c, ",".join("%.5f" % v for v in bbox(c)))
    elif sys.argv[1] == "region":
        region(sys.argv[2], sys.argv[3])
    else:
        routes(sys.argv[2])
