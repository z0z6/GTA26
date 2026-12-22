#!/usr/bin/env python3
"""
osm_to_grid.py: buduje data_src/makow_grid.png i data_src/buildings.json z eksportu OpenStreetMap
(zamiast klasyfikowania kolorow ze zrzutow ekranu, jak robily to stare skrypty w tools/).

Wejscie (jedno z):
  * .osm / .xml  - eksport z openstreetmap.org (Eksportuj) albo wynik Overpass w XML,
  * .json        - wynik Overpass API (format JSON; zadziala zarowno `out geom`, jak i `out body; >; out skel;`),
  * .geojson     - eksport z Overpass Turbo (Export -> GeoJSON).

Dane dla Makowa Mazowieckiego (przyklad zapytania Overpass Turbo, obejmuje ok. 5 x 5 km):
  [out:xml][timeout:120];
  ( nwr["building"](52.835,21.045,52.890,21.155);
    nwr["highway"](52.835,21.045,52.890,21.155);
    nwr["landuse"](52.835,21.045,52.890,21.155);
    nwr["natural"](52.835,21.045,52.890,21.155);
    nwr["leisure"](52.835,21.045,52.890,21.155);
    nwr["waterway"](52.835,21.045,52.890,21.155);
    nwr["amenity"="grave_yard"](52.835,21.045,52.890,21.155); );
  (._;>;); out body;

Uzycie:
  python3 tools/osm_to_grid.py dane.osm --out-dir out_osm            # sam dopasuje do obecnej siatki
  python3 tools/osm_to_grid.py dane.osm --anchor 52.8633,21.0999,534,442   # recznie: punkt (lat,lon) -> kafel (x,y)
  python3 tools/osm_to_grid.py dane.osm --install                    # od razu wgraj do data_src/ (z kopia .bak)

Skala i uklad zostaja takie jak w grze: 1 kafel ~ 4,33 m, polnoc u gory, siatka 1074 x 1001,
klasy kafli jak w scripts/world.gd (1 grunt, 2 osiedle, 3 przemysl, 4 pole, 5 trawa, 6 las, 7 woda,
8 ulica, 9 droga glowna, 10 droga zolta, 11 cmentarz, 12 budynek, 13 poza mapa).
"""
import argparse
import json
import math
import os
import re
import shutil
import sys
import xml.etree.ElementTree as ET

import cv2
import numpy as np
import scipy.ndimage as ndi
from PIL import Image

R_EARTH = 6378137.0
S = 3                      # nadprobkowanie rastra (tak jak F=3 w starych skryptach)
DEFAULT_MPT = 4.33         # metrow na kafel (zoom 16 przy 3 px/kafel, szerokosc 52,86 N)
GRID_W, GRID_H = 1074, 1001

# ----------------------------------------------------------------------------------------------
# Reguly klasyfikacji tagow OSM -> klasy gry
# ----------------------------------------------------------------------------------------------
# highway -> (klasa, szerokosc w kaflach). Szerokosci zmierzone na obecnej siatce:
# ulica ~2, droga glowna ~4, zolta ~3 kafle.
ROADS = {
    "motorway": (9, 4.2), "motorway_link": (9, 3.0), "trunk": (9, 4.2), "trunk_link": (9, 3.0),
    "primary": (9, 4.0), "primary_link": (9, 3.0),
    "secondary": (10, 3.2), "secondary_link": (10, 2.4), "tertiary": (10, 3.0), "tertiary_link": (10, 2.2),
    "residential": (8, 2.0), "unclassified": (8, 2.0), "living_street": (8, 2.0), "road": (8, 2.0),
    "pedestrian": (8, 2.0), "service": (8, 1.5),
}
SKIP_SERVICE = {"driveway", "parking_aisle", "drive-through"}
WATER_LINES = {"river": 3.0, "canal": 2.5, "stream": 1.2}
# alejki i sciezki: rysowane jako utwardzony grunt (klasa 1) tylko na terenach zielonych (parki, lasy, cmentarze),
# zeby bylo widac uklad alejek; przy ulicach nie zmieniaja niczego (chodniki rysuje shader).
PATHS = {"footway": 0.6, "path": 0.6, "pedestrian": 0.9, "cycleway": 0.6, "track": 0.8, "bridleway": 0.6, "steps": 0.6}
PATH_ON = (5, 6, 11)

AREA_KEYS = ("building", "landuse", "natural", "leisure", "water", "amenity", "area", "man_made",
             "place", "tourism", "historic", "military")


def ground_rule(t):
    """(klasa, priorytet rysowania) dla obszaru albo None. Wyzszy priorytet rysowany pozniej (na wierzchu)."""
    lu, nat, le, am = t.get("landuse"), t.get("natural"), t.get("leisure"), t.get("amenity")
    if nat == "water" or t.get("waterway") == "riverbank" or lu in ("reservoir", "basin") or nat == "bay":
        return 7, 60
    if lu == "cemetery" or am == "grave_yard":
        return 11, 45
    if nat == "wood" or lu == "forest":
        return 6, 40
    if le in ("park", "garden", "playground", "pitch", "common", "golf_course", "nature_reserve",
              "dog_park", "stadium", "sports_centre", "track", "recreation_ground"):
        return 5, 32
    if lu in ("meadow", "grass", "village_green", "recreation_ground", "greenfield", "flowerbed") or \
            nat in ("grassland", "scrub", "heath", "wetland", "fell"):
        return 5, 30
    if lu in ("retail", "commercial", "industrial", "railway", "garages", "construction", "brownfield",
              "quarry", "landfill", "military", "depot"):
        return 3, 22
    if lu == "residential":
        return 2, 20
    if lu in ("orchard", "vineyard", "plant_nursery"):
        return 6, 12
    if lu == "allotments":
        return 5, 11
    if lu in ("farmland", "farmyard"):
        return 4, 10
    return None


SHED_B = {"garage", "garages", "shed", "hut", "cabin", "roof", "carport", "greenhouse", "service", "kiosk",
          "container", "static_caravan", "boathouse"}
INDUSTRIAL_B = {"industrial", "warehouse", "factory", "manufacture", "hangar", "storage_tank", "silo"}
HOUSE_B = {"house", "detached", "semidetached_house", "bungalow", "terrace", "farm", "cottage", "villa"}
BLOCK_B = {"apartments", "dormitory", "residential"}


# ----------------------------------------------------------------------------------------------
# Wczytywanie danych -> lista obiektow (kind, tags, [pierscienie lon/lat], id)
# ----------------------------------------------------------------------------------------------
class Feature:
    __slots__ = ("kind", "tags", "rings", "oid")

    def __init__(self, kind, tags, rings, oid=0):
        self.kind = kind          # "line" albo "poly"
        self.tags = tags
        self.rings = rings        # line: [Nx2]; poly: [zewnetrzny, dziura, dziura...]
        self.oid = oid


def join_rings(segs):
    """Skleja otwarte odcinki (way'e) w zamkniete pierscienie. Segmenty to listy krotek (lon, lat)."""
    segs = [list(s) for s in segs if len(s) >= 2]
    rings = []
    while segs:
        cur = segs.pop()
        while cur[0] != cur[-1]:
            found = False
            for i, s in enumerate(segs):
                if s[0] == cur[-1]:
                    cur = cur + s[1:]
                elif s[-1] == cur[-1]:
                    cur = cur + s[-2::-1]
                elif s[-1] == cur[0]:
                    cur = s[:-1] + cur
                elif s[0] == cur[0]:
                    cur = s[:0:-1] + cur
                else:
                    continue
                segs.pop(i)
                found = True
                break
            if not found:
                break
        if cur[0] != cur[-1] and len(cur) >= 3:
            cur = cur + [cur[0]]          # urwany pierscien (dane przyciete obszarem): domknij prosta
        if len(cur) >= 4:
            rings.append(cur)
    return rings


def point_in_ring(pt, ring):
    return cv2.pointPolygonTest(np.asarray(ring, np.float32).reshape(-1, 1, 2), (float(pt[0]), float(pt[1])), False) >= 0


def multipolygon_features(tags, outers, inners, oid):
    out = []
    o_rings = join_rings(outers)
    i_rings = join_rings(inners)
    holes = {i: [] for i in range(len(o_rings))}
    for ir in i_rings:
        owner = 0
        for i, orr in enumerate(o_rings):
            if point_in_ring(ir[0], orr):
                owner = i
                break
        if o_rings:
            holes[owner].append(ir)
    for i, orr in enumerate(o_rings):
        out.append(Feature("poly", tags, [np.asarray(orr, np.float64)] + [np.asarray(h, np.float64) for h in holes[i]], oid))
    return out


def features_from_osm(ways, rels):
    """ways: id -> (tags, [(lon, lat)...]); rels: lista (tags, id, [(role, coords | way_id)])."""
    feats = []
    for wid, (tags, coords) in ways.items():
        if len(coords) < 2 or not tags:
            continue
        closed = coords[0] == coords[-1] and len(coords) >= 4
        is_area = closed and any(k in tags for k in AREA_KEYS) and "highway" not in tags and \
            tags.get("waterway") in (None, "riverbank") and tags.get("area") != "no"
        if closed and tags.get("highway") and tags.get("area") == "yes":
            is_area = False
        if is_area:
            feats.append(Feature("poly", tags, [np.asarray(coords, np.float64)], wid))
        else:
            feats.append(Feature("line", tags, [np.asarray(coords, np.float64)], wid))
    for tags, rid, members in rels:
        if tags.get("type") != "multipolygon":
            continue
        outers, inners, first_way_tags = [], [], None
        for role, ref in members:
            coords = ref if isinstance(ref, list) else (ways[ref][1] if ref in ways else None)
            if not coords:
                continue
            if role == "inner":
                inners.append(coords)
            else:
                outers.append(coords)
                if first_way_tags is None and not isinstance(ref, list):
                    first_way_tags = ways[ref][0]
        t = {k: v for k, v in tags.items() if k != "type"}
        if not t and first_way_tags:
            t = first_way_tags
        if t:
            feats.extend(multipolygon_features(t, outers, inners, rid))
    return feats


def load_xml(path):
    nodes, ways, rels, bounds = {}, {}, [], None
    for _ev, el in ET.iterparse(path, events=("end",)):
        t = el.tag
        if t == "node":
            if el.get("lat") is not None:
                nodes[el.get("id")] = (float(el.get("lon")), float(el.get("lat")))
            el.clear()
        elif t == "bounds":
            bounds = tuple(float(el.get(k)) for k in ("minlat", "minlon", "maxlat", "maxlon"))
        elif t == "way":
            tags, refs = {}, []
            for c in el:
                if c.tag == "nd":
                    if c.get("lat") is not None:
                        nodes.setdefault(c.get("ref"), (float(c.get("lon")), float(c.get("lat"))))
                    refs.append(c.get("ref"))
                elif c.tag == "tag":
                    tags[c.get("k")] = c.get("v")
            coords = [nodes[r] for r in refs if r in nodes]
            ways[int(el.get("id"))] = (tags, coords)
            el.clear()
        elif t == "relation":
            tags, members = {}, []
            for c in el:
                if c.tag == "tag":
                    tags[c.get("k")] = c.get("v")
                elif c.tag == "member" and c.get("type") == "way":
                    geom = [(float(n.get("lon")), float(n.get("lat"))) for n in c if n.tag == "nd" and n.get("lat") is not None]
                    members.append((c.get("role", ""), geom if geom else int(c.get("ref"))))
            rels.append((tags, int(el.get("id")), members))
            el.clear()
    return features_from_osm(ways, rels), bounds


def load_overpass_json(data):
    nodes, ways, rels = {}, {}, []
    for e in data.get("elements", []):
        if e.get("type") == "node" and "lat" in e:
            nodes[e["id"]] = (float(e["lon"]), float(e["lat"]))
    for e in data.get("elements", []):
        if e.get("type") == "way":
            if "geometry" in e and e["geometry"]:
                coords = [(float(g["lon"]), float(g["lat"])) for g in e["geometry"] if g]
            else:
                coords = [nodes[n] for n in e.get("nodes", []) if n in nodes]
            ways[e["id"]] = (e.get("tags", {}), coords)
    for e in data.get("elements", []):
        if e.get("type") == "relation":
            members = []
            for m in e.get("members", []):
                if m.get("type") != "way":
                    continue
                if m.get("geometry"):
                    members.append((m.get("role", ""), [(float(g["lon"]), float(g["lat"])) for g in m["geometry"] if g]))
                else:
                    members.append((m.get("role", ""), m.get("ref")))
            rels.append((e.get("tags", {}), e["id"], members))
    b = data.get("bounds")
    bounds = (b["minlat"], b["minlon"], b["maxlat"], b["maxlon"]) if b else None
    return features_from_osm(ways, rels), bounds


def load_geojson(data):
    feats = []
    for i, f in enumerate(data.get("features", [])):
        props = f.get("properties") or {}
        tags = props.get("tags") if isinstance(props.get("tags"), dict) else {k: v for k, v in props.items() if not k.startswith("@")}
        g = f.get("geometry") or {}
        gt, co = g.get("type"), g.get("coordinates")
        if not tags or not co:
            continue
        if gt == "LineString":
            feats.append(Feature("line", tags, [np.asarray(co, np.float64)[:, :2]], i))
        elif gt == "MultiLineString":
            for ln in co:
                feats.append(Feature("line", tags, [np.asarray(ln, np.float64)[:, :2]], i))
        elif gt == "Polygon":
            feats.append(Feature("poly", tags, [np.asarray(r, np.float64)[:, :2] for r in co], i))
        elif gt == "MultiPolygon":
            for poly in co:
                feats.append(Feature("poly", tags, [np.asarray(r, np.float64)[:, :2] for r in poly], i))
    return feats, None


def load_any(path):
    ext = os.path.splitext(path)[1].lower()
    if ext in (".osm", ".xml"):
        return load_xml(path)
    with open(path, "r", encoding="utf-8") as fh:
        data = json.load(fh)
    if "features" in data:
        return load_geojson(data)
    if "elements" in data:
        return load_overpass_json(data)
    raise SystemExit("Nieznany format pliku: oczekiwano .osm/.xml, Overpass JSON albo GeoJSON")


# ----------------------------------------------------------------------------------------------
# Rzutowanie i dopasowanie do obecnej siatki
# ----------------------------------------------------------------------------------------------
def to_metres(coords, lon0, lat0):
    c = np.asarray(coords, np.float64)
    x = np.radians(c[:, 0] - lon0) * R_EARTH * math.cos(math.radians(lat0))
    y = np.radians(c[:, 1] - lat0) * R_EARTH
    return np.stack([x, y], 1)


def register(road_lines_m, old_roads, mpt0, span, pad=500):
    """Szuka skali (m/kafel) i przesuniecia, przy ktorych drogi OSM pokrywaja sie z drogami starej siatki.
    Zwraca (mpt, ox, oy, wynik). ox, oy: kafel gx = x_m/mpt + ox, gy = -y_m/mpt + oy."""
    H, W = old_roads.shape
    tmpl = cv2.GaussianBlur(old_roads.astype(np.float32), (0, 0), 1.5)
    cw, ch = W + 2 * pad, H + 2 * pad

    def run(mpt):
        canvas = np.zeros((ch, cw), np.uint8)
        for pts_m, wd in road_lines_m:
            p = np.stack([pts_m[:, 0] / mpt + cw / 2.0, -pts_m[:, 1] / mpt + ch / 2.0], 1)
            if p[:, 0].max() < 0 or p[:, 0].min() > cw or p[:, 1].max() < 0 or p[:, 1].min() > ch:
                continue
            cv2.polylines(canvas, [np.round(np.clip(p, -1e5, 1e5)).astype(np.int32)], False, 255, max(1, int(round(wd))))
        big = cv2.GaussianBlur(canvas.astype(np.float32) / 255.0, (0, 0), 1.5)
        res = cv2.matchTemplate(big, tmpl, cv2.TM_CCOEFF_NORMED)
        _mn, mx, _ml, loc = cv2.minMaxLoc(res)
        return mx, loc

    best = (-1.0, None, mpt0)
    steps = [mpt0 * (1.0 + k * span / 6.0) for k in range(-6, 7)]
    for m in steps:
        sc, loc = run(m)
        if sc > best[0]:
            best = (sc, loc, m)
    for k in range(-4, 5):                       # doprecyzowanie skali
        m = best[2] * (1.0 + k * 0.0025)
        sc, loc = run(m)
        if sc > best[0]:
            best = (sc, loc, m)
    sc, (mx_, my_), m = best
    ox = cw / 2.0 - mx_
    oy = ch / 2.0 - my_
    return m, ox, oy, sc


# ----------------------------------------------------------------------------------------------
# Rasteryzacja
# ----------------------------------------------------------------------------------------------
def px(pts_tile):
    return np.round(np.clip(pts_tile * S * 16.0, -3e5, 3e5)).astype(np.int32)


def fill_poly(img, pts_tile, color):
    cv2.fillPoly(img, [px(pts_tile)], color, lineType=cv2.LINE_8, shift=4)


def draw_line(img, pts_tile, width_tiles, color):
    th = max(1, int(round(width_tiles * S)))
    cv2.polylines(img, [px(pts_tile)], False, color, th, lineType=cv2.LINE_8, shift=4)


def core_bounds(feats, margin=0.15):
    """Zakres (minlat, minlon, maxlat, maxlon) danych, gdy plik go nie podaje (Overpass JSON, GeoJSON).
    Overpass z `(._;>;)` dociaga cale relacje (rzeka, lasy), ktorych wezly siegaja dziesiatki km poza
    zapytanie; srodek liczony ze wszystkich wezlow trafialby wtedy obok miasta (tak bylo z makow.osm.json:
    wynik korelacji 0, pusta mapa). Budynki i drogi sa pobierane tylko z obszaru zapytania, wiec ich zakres
    (bez 0,2% skrajnych wezlow) plus margines wyznacza, ktora czesc wszystkich danych brac pod uwage."""
    allc = np.concatenate([r for f in feats for r in f.rings])
    pts = [r for f in feats if "building" in f.tags or "highway" in f.tags for r in f.rings]
    lo, hi = allc.min(0), allc.max(0)
    if pts:
        c = np.concatenate(pts)
        clo, chi = np.percentile(c, 0.2, axis=0), np.percentile(c, 99.8, axis=0)
        m = (chi - clo) * margin
        lo, hi = np.maximum(lo, clo - m), np.minimum(hi, chi + m)
    return (float(lo[1]), float(lo[0]), float(hi[1]), float(hi[0]))


def build(feats, bounds, args, old_grid):
    H, W = args.size[1], args.size[0]
    # --- uklad lokalny ---
    if args.bbox:
        bounds = args.bbox
    elif not bounds:
        bounds = core_bounds(feats)
        print("zakres danych (bez dalekich wezlow relacji): %.4f,%.4f,%.4f,%.4f" % bounds)
    lon0 = float((bounds[1] + bounds[3]) / 2)
    lat0 = float((bounds[0] + bounds[2]) / 2)
    for f in feats:
        f.rings = [to_metres(r, lon0, lat0) for r in f.rings]
    bm = to_metres(np.array([[bounds[1], bounds[0]], [bounds[3], bounds[2]]]), lon0, lat0)

    # --- drogi (wspolne dla dopasowania i rasteryzacji) ---
    roads = []     # (klasa, szerokosc, pkt_m)
    wlines = []
    plines = []    # (szerokosc, pkt_m) alejki w parkach
    for f in feats:
        if f.kind != "line":
            continue
        t = f.tags
        hw = t.get("highway")
        if hw in ROADS:
            if t.get("tunnel") in ("yes", "building_passage", "culvert") or (str(t.get("layer", "0")).lstrip("-").isdigit() and int(t.get("layer", "0")) < 0):
                continue
            if hw == "service" and t.get("service") in SKIP_SERVICE and not args.all_service:
                continue
            c, wd = ROADS[hw]
            roads.append((c, wd, f.rings[0]))
        elif hw in PATHS and t.get("tunnel") not in ("yes",) and t.get("indoor") != "yes":
            plines.append((PATHS[hw], f.rings[0]))
        elif t.get("waterway") in WATER_LINES and t.get("tunnel") not in ("yes", "culvert"):
            wlines.append((WATER_LINES[t["waterway"]], f.rings[0]))
    print(f"drogi: {len(roads)} odcinkow, alejki: {len(plines)}, cieki: {len(wlines)}")

    # --- georeferencja ---
    mpt = args.mpt
    info = ""
    if args.anchor:
        alat, alon, ax, ay = args.anchor
        am = to_metres(np.array([[alon, alat]]), lon0, lat0)[0]
        ox = ax - am[0] / mpt
        oy = ay + am[1] / mpt
        info = f"kotwica: ({alat}, {alon}) -> kafel ({ax}, {ay}), {mpt:.3f} m/kafel"
    elif old_grid is not None:
        old_roads = np.isin(old_grid["under"], (8, 9, 10))
        lines_for_reg = [(p, wd) for _c, wd, p in roads]
        mpt, ox, oy, score = register(lines_for_reg, old_roads, args.mpt, args.mpt_range)
        info = f"dopasowanie do starej siatki: {mpt:.3f} m/kafel, wynik korelacji {score:.3f}"
        if score < 0.25:
            print("UWAGA: slabe dopasowanie do starej siatki; sprawdz wynik albo podaj --anchor", file=sys.stderr)
    else:
        ox = W / 2.0 - ((bm[0, 0] + bm[1, 0]) / 2.0) / mpt
        oy = H / 2.0 + ((bm[0, 1] + bm[1, 1]) / 2.0) / mpt
        info = "brak starej siatki i kotwicy: srodek danych w srodku siatki"
    print(info)

    def tt(pts_m):
        return np.stack([pts_m[:, 0] / mpt + ox, -pts_m[:, 1] / mpt + oy], 1)

    # --- teren (obszary) ---
    gc = np.ones((H * S, W * S), np.uint8)
    areas = []
    for f in feats:
        if f.kind == "poly" and "building" not in f.tags:
            gr = ground_rule(f.tags)
            if gr:
                areas.append((gr[1], gr[0], f))
    areas.sort(key=lambda a: a[0])
    for _prio, cls, f in areas:
        outer = px(tt(f.rings[0]))
        if len(f.rings) == 1:
            cv2.fillPoly(gc, [outer], int(cls), lineType=cv2.LINE_8, shift=4)
            continue
        x0, y0 = np.floor(outer.min(0) / 16.0).astype(int)
        x1, y1 = np.ceil(outer.max(0) / 16.0).astype(int)
        x0, y0, x1, y1 = max(x0 - 1, 0), max(y0 - 1, 0), min(x1 + 2, W * S), min(y1 + 2, H * S)
        if x1 <= x0 or y1 <= y0:
            continue
        m = np.zeros((y1 - y0, x1 - x0), np.uint8)
        off = np.array([x0 * 16, y0 * 16], np.int32)
        cv2.fillPoly(m, [outer - off], 1, lineType=cv2.LINE_8, shift=4)
        for h in f.rings[1:]:
            cv2.fillPoly(m, [px(tt(h)) - off], 0, lineType=cv2.LINE_8, shift=4)
        sub = gc[y0:y1, x0:x1]
        sub[m > 0] = cls
    if plines and not args.no_paths:
        pm = np.zeros_like(gc)
        for wd, pts in plines:
            draw_line(pm, tt(pts), wd, 1)
        gc[(pm > 0) & np.isin(gc, PATH_ON)] = 1
    for wd, pts in wlines:
        draw_line(gc, tt(pts), wd, 7)

    rc = np.zeros((H * S, W * S), np.uint8)
    for want in (8, 10, 9):
        for c, wd, pts in sorted([r for r in roads if r[0] == want], key=lambda r: r[1]):
            draw_line(rc, tt(pts), wd, c)

    def tile_count(mask):
        return mask.reshape(H, S, W, S).sum(axis=(1, 3), dtype=np.int32)

    ground_ids = [1, 2, 3, 4, 5, 6, 11]
    gstack = np.stack([tile_count(gc == c) for c in ground_ids])
    gbest = np.array(ground_ids, np.uint8)[gstack.argmax(0)]
    wat = tile_count(gc == 7)
    base = gbest.copy()
    base[wat >= 4] = 7
    c8, c9, c10 = tile_count(rc == 8), tile_count(rc == 9), tile_count(rc == 10)
    isroad = (c8 + c9 + c10) >= 3
    mainc = np.stack([c8.astype(float), c9 * 1.5 + 0.01, c10 * 1.2 + 0.01])
    rcls = np.array([8, 9, 10], np.uint8)[mainc.argmax(0)]
    lab, n = ndi.label(isroad, structure=np.ones((3, 3)))
    sz = np.bincount(lab.ravel())
    isroad &= ~((sz[lab] < 6) & (lab > 0))                    # drobne okruchy drog
    reg = np.where(isroad, rcls, base).astype(np.uint8)

    # --- poza mapa ---
    xs = (np.arange(W) + 0.5)
    ys = (np.arange(H) + 0.5)
    bx0, by1 = tt(bm[:1])[0]                                  # lewy dol w metrach -> kafle
    bx1, by0 = tt(bm[1:])[0]
    inside = (xs[None, :] >= min(bx0, bx1)) & (xs[None, :] <= max(bx0, bx1)) & \
             (ys[:, None] >= min(by0, by1)) & (ys[:, None] <= max(by0, by1))
    void = ~inside
    if old_grid is not None and args.keep_extent:
        void |= (old_grid["under"] == 13)
    reg[void] = 13

    # --- budynki ---
    bc = np.zeros((H * S, W * S), np.uint8)
    bl = []
    for f in feats:
        if f.kind == "poly" and "building" in f.tags and f.tags.get("building") != "no":
            ring = tt(f.rings[0])
            if len(ring) < 4:
                continue
            fill_poly(bc, ring, 255)
            bl.append((f, ring))
    cov = bc.reshape(H, S, W, S).mean(axis=(1, 3)) / 255.0
    roadm = np.isin(reg, (8, 9, 10))
    solid = (cov >= 0.5) & ~np.isin(reg, (7, 13)) & ~(roadm & (cov < 0.8))
    cls3 = reg.copy()
    cls3[solid] = 12
    rgb = np.zeros((H, W, 3), np.uint8)
    rgb[:, :, 0] = cls3 * 16
    rgb[:, :, 1] = reg * 16
    rgb[:, :, 2] = np.round(cov * 15).astype(np.uint8) * 16

    blds = make_buildings(bl, reg, args)
    return dict(rgb=rgb, reg=reg, cls3=cls3, cov=cov, buildings=blds, info=info, mpt=mpt,
                tt=tt, roads=roads, W=W, H=H)


def parse_int(v):
    try:
        return int(float(str(v).split(";")[0].replace(",", ".")))
    except (TypeError, ValueError):
        return None


def make_buildings(bl, reg, args):
    H, W = reg.shape
    out = []
    for f, ring in bl:
        tags = f.tags
        pts = ring[:-1] if np.allclose(ring[0], ring[-1]) else ring
        if len(pts) < 3:
            continue
        area = abs(0.5 * np.sum(pts[:, 0] * np.roll(pts[:, 1], -1) - np.roll(pts[:, 0], -1) * pts[:, 1]))
        if area < args.min_area:
            continue
        cx, cy = pts.mean(axis=0)
        if not (0 <= cx < W and 0 <= cy < H) or reg[int(cy), int(cx)] == 13:
            continue
        rng = np.random.default_rng((int(f.oid) * 2654435761) & 0xFFFFFFFF)
        (rcx, rcy), (rw, rh), ang = cv2.minAreaRect(pts.astype(np.float32))
        ra = max(rw * rh, 1e-6)
        fill = area / ra
        is_rect = (fill > 0.86 or (area < 2.0 and fill > 0.7)) and rw > 0.3 and rh > 0.3
        a = math.radians(ang if rw >= rh else ang + 90.0)
        if is_rect:
            w2 = max(rw, rh) / 2.0 + 0.04
            h2 = min(rw, rh) / 2.0 + 0.04
            ca, sa = math.cos(a), math.sin(a)
            poly = [(rcx + sx * w2 * ca - sy * h2 * sa, rcy + sx * w2 * sa + sy * h2 * ca) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            q = [round(rcx, 2), round(rcy, 2), round(w2, 2), round(h2, 2), round(a, 3)]
            long_s, short_s = w2 * 2, h2 * 2
        else:
            ap = cv2.approxPolyDP(pts.astype(np.float32).reshape(-1, 1, 2), 0.15, True).reshape(-1, 2)
            if len(ap) < 3:
                continue
            poly = [tuple(p) for p in ap]
            q = None
            long_s, short_s = max(rw, rh), min(rw, rh)
        asp = long_s / max(short_s, 1e-3)
        ug = int(reg[int(cy), int(cx)])
        if ug in (7, 13) or ug in (8, 9, 10):
            ug = 1
        h = rng.random()
        bt = tags.get("building", "yes")
        levels = parse_int(tags.get("building:levels"))
        shape = tags.get("roof:shape")
        # typ wg wielkosci (jak w starych skryptach), potem poprawki z tagow
        if ug == 3 or bt in INDUSTRIAL_B:
            t, fl, roof = 4, (1 if area < 12 else 2), 0
        elif bt in SHED_B or area < 1.4:
            t, fl, roof = 1, 1, (1 if q else 0)
        elif area < 8:
            t, fl, roof = 0, (1 if h < 0.3 else 2 if h < 0.9 else 3), (1 if q else 0)
            if q and short_s > 2.6:
                roof = 2 if h < 0.25 else 1
        elif area < 22 and bt not in BLOCK_B:
            t, fl, roof = 5, (3 if h < 0.4 else 4 if h < 0.8 else 2), (0 if h < 0.7 else 1)
            if not q:
                roof = 0
        else:
            if asp > 2.2 and area > 25:
                t, fl, roof = 3, 4 + int(h * 3), 0
            else:
                t, fl, roof = 2, 3 + int(h * 3), 0
        if bt in HOUSE_B and area < 12:
            t = 0
            fl = min(fl, 3)
            roof = roof or (1 if q else 0)
        if ug in (4, 5, 6) and area < 10:
            fl = min(fl, 2)
        if levels is not None:
            fl = max(1, min(levels, 8))
        if shape in ("flat",):
            roof = 0
        elif shape in ("gabled", "gambrel", "saltbox"):
            roof = 1 if q else 0
        elif shape in ("hipped", "half-hipped", "pyramidal", "hip"):
            roof = 2 if q else 0
        if q is None:
            roof = 0
        d = {"p": [round(float(v), 2) for xy in poly for v in xy], "n": int(fl), "r": int(roof), "t": int(t),
             "w": int(rng.integers(0, 6)), "c": int(rng.integers(0, 5))}
        if q:
            d["q"] = q
        out.append(d)
    return out


# ----------------------------------------------------------------------------------------------
# Podglady i raport
# ----------------------------------------------------------------------------------------------
COLORS = {0: (255, 0, 255), 1: (242, 239, 233), 2: (224, 223, 223), 3: (235, 219, 232), 4: (238, 240, 213),
          5: (205, 235, 176), 6: (173, 209, 158), 7: (170, 211, 223), 8: (255, 255, 255), 9: (250, 170, 100),
          10: (240, 240, 120), 11: (170, 203, 175), 12: (150, 110, 100), 13: (20, 20, 30)}


def class_preview(cls):
    pv = np.zeros(cls.shape + (3,), np.uint8)
    for k, c in COLORS.items():
        pv[cls == k] = c
    return pv


def load_old_grid(path):
    if not path or not os.path.exists(path):
        return None
    im = np.array(Image.open(path).convert("RGB"))
    return {"cls": im[:, :, 0] >> 4, "under": im[:, :, 1] >> 4, "cov": im[:, :, 2] >> 4}


def read_labels(repo):
    p = os.path.join(repo, "scripts", "main.gd")
    if not os.path.exists(p):
        return []
    txt = open(p, encoding="utf-8").read()
    m = re.search(r"const LABELS := \[(.*?)\n\]", txt, re.S)
    return [(a, int(b), int(c)) for a, b, c in re.findall(r'\["([^"]+)",\s*(\d+),\s*(\d+)\]', m.group(1))] if m else []


CLASS_NAMES = {1: "grunt", 2: "osiedle", 3: "przemysl", 4: "pole", 5: "trawa", 6: "las", 7: "woda", 8: "ulica",
               9: "droga glowna", 10: "droga zolta", 11: "cmentarz", 12: "budynek", 13: "poza mapa"}


def report(res, old_grid, repo):
    reg, cls3 = res["reg"], res["cls3"]
    print("\n== RAPORT ==")
    print(res["info"])
    u, c = np.unique(cls3, return_counts=True)
    print("klasy kafli (nowa siatka):", {CLASS_NAMES.get(int(a), a): int(b) for a, b in zip(u, c)})
    if old_grid is not None:
        u, c = np.unique(old_grid["cls"], return_counts=True)
        print("klasy kafli (stara siatka):", {CLASS_NAMES.get(int(a), a): int(b) for a, b in zip(u, c)})
        o_road = np.isin(old_grid["under"], (8, 9, 10))
        n_road = np.isin(reg, (8, 9, 10))
        d_o = ndi.binary_dilation(o_road, iterations=2)
        d_n = ndi.binary_dilation(n_road, iterations=2)
        both = (o_road & d_n).sum() / max(o_road.sum(), 1)
        both2 = (n_road & d_o).sum() / max(n_road.sum(), 1)
        print(f"drogi: {100 * both:.0f}% starych drog lezy w promieniu 2 kafli od nowych, {100 * both2:.0f}% nowych od starych")
    bl = res["buildings"]
    import collections
    print("budynki:", len(bl), "typy:", dict(collections.Counter(b["t"] for b in bl)), "z prostokatem:", sum(1 for b in bl if "q" in b))
    labs = read_labels(repo)
    if labs:
        print("etykiety z gry (klasa podloza w tym kaflu / stara):")
        for name, x, y in labs:
            if 0 <= x < res["W"] and 0 <= y < res["H"]:
                o = CLASS_NAMES.get(int(old_grid["under"][y, x]), "-") if old_grid is not None else "-"
                print(f"  {name:22s} ({x},{y}): nowa = {CLASS_NAMES.get(int(reg[y, x]), reg[y, x])}, stara = {o}")


def save_previews(res, old_grid, outdir):
    cls3 = res["cls3"]
    pv = class_preview(cls3)
    Image.fromarray(pv).save(os.path.join(outdir, "podglad_klasy.png"))
    # wycinek 1:10 wokol Rynku z obrysami budynkow
    x0, y0, w, h, sc = 480, 415, 110, 60, 9
    img = np.zeros((h * sc, w * sc, 3), np.uint8)
    sub = class_preview(res["reg"][y0:y0 + h, x0:x0 + w])
    img[:] = cv2.resize(sub, (w * sc, h * sc), interpolation=cv2.INTER_NEAREST)
    for b in res["buildings"]:
        p = np.array(b["p"], np.float64).reshape(-1, 2)
        if p[:, 0].max() < x0 or p[:, 0].min() > x0 + w or p[:, 1].max() < y0 or p[:, 1].min() > y0 + h:
            continue
        pp = np.round((p - [x0, y0]) * sc).astype(np.int32)
        cv2.fillPoly(img, [pp], (170, 175, 200))
        cv2.polylines(img, [pp], True, (60, 50, 50), 1)
    Image.fromarray(img).save(os.path.join(outdir, "podglad_rynek.png"))
    if old_grid is not None:
        o = np.isin(old_grid["under"], (8, 9, 10))
        n = np.isin(res["reg"], (8, 9, 10))
        ov = np.zeros(o.shape + (3,), np.uint8) + 20
        ov[o] = (230, 60, 60)
        ov[n] = (60, 200, 90)
        ov[o & n] = (240, 230, 80)
        Image.fromarray(ov).save(os.path.join(outdir, "nakladka_drog_stare_nowe.png"))


def main():
    ap = argparse.ArgumentParser(description="OSM -> makow_grid.png + buildings.json")
    ap.add_argument("input")
    ap.add_argument("--out-dir", default="out_osm")
    ap.add_argument("--old-grid", default=None, help="obecna siatka do dopasowania (domyslnie data_src/makow_grid.png)")
    ap.add_argument("--anchor", default=None, help="lat,lon,x,y: punkt na kafel (pomija dopasowanie)")
    ap.add_argument("--bbox", default=None, help="minlat,minlon,maxlat,maxlon: obszar danych (domyslnie z pliku albo z zakresu budynkow i drog)")
    ap.add_argument("--mpt", type=float, default=DEFAULT_MPT, help="metrow na kafel")
    ap.add_argument("--mpt-range", type=float, default=0.06, help="zakres szukania skali (ulamek)")
    ap.add_argument("--min-area", type=float, default=1.0, help="min. powierzchnia budynku w kaflach^2")
    ap.add_argument("--size", default=f"{GRID_W}x{GRID_H}")
    ap.add_argument("--no-keep-extent", action="store_true", help="nie zachowuj obszaru 'poza mapa' ze starej siatki")
    ap.add_argument("--all-service", action="store_true", help="rysuj tez dojazdy i uliczki parkingowe")
    ap.add_argument("--no-paths", action="store_true", help="nie rysuj alejek parkowych i sciezek lesnych")
    ap.add_argument("--install", action="store_true", help="wgraj wyniki do data_src/ (z kopia .bak)")
    args = ap.parse_args()
    args.size = tuple(int(v) for v in args.size.lower().split("x"))
    args.keep_extent = not args.no_keep_extent
    if args.bbox:
        args.bbox = tuple(float(v) for v in args.bbox.split(","))
    if args.anchor:
        a = args.anchor.split(",")
        args.anchor = (float(a[0]), float(a[1]), float(a[2]), float(a[3]))
    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    old_path = args.old_grid or os.path.join(repo, "data_src", "makow_grid.png")
    old_grid = load_old_grid(old_path)
    if old_grid is not None:
        args.size = (old_grid["cls"].shape[1], old_grid["cls"].shape[0])

    feats, bounds = load_any(args.input)
    print(f"wczytano {len(feats)} obiektow z {args.input}")
    if not feats:
        raise SystemExit("Brak obiektow w pliku")
    res = build(feats, bounds, args, old_grid)

    os.makedirs(args.out_dir, exist_ok=True)
    Image.fromarray(res["rgb"]).save(os.path.join(args.out_dir, "makow_grid.png"), optimize=True)
    with open(os.path.join(args.out_dir, "buildings.json"), "w") as fh:
        json.dump(res["buildings"], fh, separators=(",", ":"))
    save_previews(res, old_grid, args.out_dir)
    report(res, old_grid, repo)
    print(f"\nzapisano w {args.out_dir}/: makow_grid.png, buildings.json, podglady")
    if args.install:
        for name in ("makow_grid.png", "buildings.json"):
            dst = os.path.join(repo, "data_src", name)
            if os.path.exists(dst) and not os.path.exists(dst + ".bak"):
                shutil.copy2(dst, dst + ".bak")
            shutil.copy2(os.path.join(args.out_dir, name), dst)
        print("wgrano do data_src/ (stare pliki: *.bak). Uruchom teraz python3 tools/build_region.py")


if __name__ == "__main__":
    main()
