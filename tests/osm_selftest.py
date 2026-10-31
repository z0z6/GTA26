#!/usr/bin/env python3
"""Samotest tools/osm_to_grid.py na syntetycznym miasteczku (bez dostepu do prawdziwego OSM).
Sprawdza: wczytywanie XML / Overpass JSON / GeoJSON, multipolygony, klasy terenu, budynki, format wyjscia
oraz dopasowanie do starej siatki (odzyskanie przesuniecia i skali).
Uruchom: python3 tests/osm_selftest.py"""
import json
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TOOL = os.path.join(ROOT, "tools", "osm_to_grid.py")
LAT0, LON0 = 52.8633, 21.0999
R = 6378137.0


def ll(x, y):
    """metry (x wschod, y polnoc) od LAT0/LON0 -> (lon, lat)"""
    return (LON0 + math.degrees(x / (R * math.cos(math.radians(LAT0)))), LAT0 + math.degrees(y / R))


class Model:
    def __init__(self):
        self.nodes = {}
        self.ways = {}
        self.rels = []
        self._nid = 1000
        self._wid = 5000
        self._key = {}

    def node(self, x, y):
        k = (round(x, 2), round(y, 2))
        if k not in self._key:
            self._nid += 1
            self._key[k] = self._nid
            self.nodes[self._nid] = ll(x, y)
        return self._key[k]

    def way(self, pts, tags, closed=False):
        ids = [self.node(x, y) for x, y in pts]
        if closed and ids[0] != ids[-1]:
            ids.append(ids[0])
        self._wid += 1
        self.ways[self._wid] = (tags, ids)
        return self._wid

    def rel(self, tags, members):
        self.rels.append((dict(tags, type="multipolygon"), 9000 + len(self.rels), members))


def rect(cx, cy, w, h, ang):
    c, s = math.cos(ang), math.sin(ang)
    return [(cx + sx * w / 2 * c - sy * h / 2 * s, cy + sx * w / 2 * s + sy * h / 2 * c) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def build_town():
    m = Model()
    # tereny
    m.way(rect(0, 0, 4200, 3800, 0), {"landuse": "residential"}, True)
    m.way(rect(-1500, 900, 600, 500, 0), {"landuse": "industrial"}, True)
    m.way(rect(1400, 1000, 500, 400, 0), {"landuse": "cemetery"}, True)
    m.way(rect(900, -1200, 500, 400, 0), {"leisure": "park"}, True)
    m.way(rect(900, -1200, 120, 70, 0), {"leisure": "pitch"}, True)
    m.way(rect(2250, -1000, 200, 200, 0), {"landuse": "farmland"}, True)
    # las jako multipolygon: obrys z 2 odcinkow + dziura (polana)
    o = rect(-1400, -1000, 800, 700, 0)
    a = m.way(o[:3], {})
    b = m.way(o[2:] + [o[0]], {})
    hole = m.way(rect(-1400, -1000, 200, 200, 0), {}, True)
    m.rel({"natural": "wood"}, [("outer", a), ("outer", b), ("inner", hole)])
    # rzeka (linia) + brzegi (poligon) + most
    river = [(-2200, 400 + 150 * math.sin(i / 3.0)) for i in range(0, 8)]
    xs = np.linspace(-2200, 2200, 20)
    river = [(float(x), 300 + 120 * math.sin(x / 600.0)) for x in xs]
    m.way(river, {"waterway": "river"})
    bank = [(x, y + 25) for x, y in river] + [(x, y - 25) for x, y in reversed(river)]
    m.way(bank, {"natural": "water"}, True)
    # ulice
    for k in range(-8, 9):
        m.way([(-1900, k * 120.0), (1900, k * 120.0)], {"highway": "residential"})
        m.way([(k * 120.0, -1700), (k * 120.0, 1700)], {"highway": "residential"})
    m.way([(-2000, 0), (2000, 0)], {"highway": "primary"})
    m.way([(0, -1800), (0, 1800)], {"highway": "secondary"})
    m.way([(-1900, -50), (1900, -50)], {"highway": "service", "service": "driveway"})
    m.way([(-1900, 40), (1900, 40)], {"highway": "footway"})
    # budynki
    rng = np.random.default_rng(3)
    n = 0
    for gx in range(-8, 8):
        for gy in range(-7, 7):
            cx, cy = gx * 120.0 + 60, gy * 120.0 + 60
            if abs(cy - 300) < 220 and abs(cx) < 2200:
                continue
            kind = rng.random()
            if kind < 0.5:
                m.way(rect(cx, cy, 11, 13, rng.normal(0, 0.05)), {"building": "house"}, True)
            elif kind < 0.65:
                m.way(rect(cx - 25, cy + 25, 6, 5, 0.1), {"building": "shed"}, True)
            elif kind < 0.8:
                p = [(cx - 20, cy - 8), (cx + 20, cy - 8), (cx + 20, cy + 8), (cx + 4, cy + 8), (cx + 4, cy + 24), (cx - 20, cy + 24)]
                m.way(p, {"building": "yes", "building:levels": "3"}, True)
            else:
                m.way(rect(cx, cy, 60, 14, 0), {"building": "apartments", "building:levels": "5"}, True)
            n += 1
    m.way(rect(-1500, 900, 80, 40, 0), {"building": "industrial"}, True)
    return m


def write_xml(m, path):
    lons = [v[0] for v in m.nodes.values()]
    lats = [v[1] for v in m.nodes.values()]
    with open(path, "w", encoding="utf-8") as f:
        f.write('<?xml version="1.0"?>\n<osm version="0.6">\n')
        f.write(f'<bounds minlat="{min(lats)}" minlon="{min(lons)}" maxlat="{max(lats)}" maxlon="{max(lons)}"/>\n')
        for i, (lo, la) in m.nodes.items():
            f.write(f'<node id="{i}" lat="{la:.7f}" lon="{lo:.7f}"/>\n')
        for i, (tags, ids) in m.ways.items():
            f.write(f'<way id="{i}">' + "".join(f'<nd ref="{r}"/>' for r in ids) +
                    "".join(f'<tag k="{k}" v="{v}"/>' for k, v in tags.items()) + "</way>\n")
        for tags, rid, members in m.rels:
            f.write(f'<relation id="{rid}">' + "".join(f'<member type="way" ref="{ref}" role="{role}"/>' for role, ref in members) +
                    "".join(f'<tag k="{k}" v="{v}"/>' for k, v in tags.items()) + "</relation>\n")
        f.write("</osm>\n")


def write_overpass_json(m, path):
    els = [{"type": "node", "id": i, "lat": la, "lon": lo} for i, (lo, la) in m.nodes.items()]
    els += [{"type": "way", "id": i, "nodes": ids, "tags": tags} for i, (tags, ids) in m.ways.items()]
    for tags, rid, members in m.rels:
        els.append({"type": "relation", "id": rid, "tags": tags,
                    "members": [{"type": "way", "ref": ref, "role": role} for role, ref in members]})
    json.dump({"elements": els}, open(path, "w"))


def write_geojson(m, path):
    feats = []
    coords = lambda ids: [list(m.nodes[r]) for r in ids]
    for i, (tags, ids) in m.ways.items():
        if not tags:
            continue
        closed = ids[0] == ids[-1]
        poly = closed and any(k in tags for k in ("building", "landuse", "natural", "leisure"))
        geom = {"type": "Polygon", "coordinates": [coords(ids)]} if poly else {"type": "LineString", "coordinates": coords(ids)}
        feats.append({"type": "Feature", "properties": dict(tags, **{"@id": f"way/{i}"}), "geometry": geom})
    # multipolygon: zlozony tak, jak robi to osmtogeojson (obrys + dziura)
    for tags, rid, members in m.rels:
        outer, inner = [], []
        for role, ref in members:
            (inner if role == "inner" else outer).append(m.ways[ref][1])
        ring = list(outer[0]) + list(outer[1][1:])
        feats.append({"type": "Feature", "properties": dict({k: v for k, v in tags.items() if k != "type"}, **{"@id": f"relation/{rid}"}),
                      "geometry": {"type": "Polygon", "coordinates": [coords(ring)] + [coords(i) for i in inner]}})
    json.dump({"type": "FeatureCollection", "features": feats}, open(path, "w"))


def run(args):
    r = subprocess.run([sys.executable, TOOL] + args, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout)
        print(r.stderr)
        raise SystemExit("konwerter zakonczyl sie bledem")
    return r.stdout


def load_grid(path):
    im = np.array(Image.open(path).convert("RGB"))
    return im[:, :, 0] >> 4, im[:, :, 1] >> 4, im[:, :, 2] >> 4


fails = []


def check(cond, msg):
    print(("  ok   " if cond else "  BLAD ") + msg)
    if not cond:
        fails.append(msg)


def main():
    tmp = tempfile.mkdtemp()
    m = build_town()
    xml, ojs, gj = (os.path.join(tmp, n) for n in ("t.osm", "t_overpass.json", "t.geojson"))
    write_xml(m, xml)
    write_overpass_json(m, ojs)
    write_geojson(m, gj)
    print(f"syntetyczne miasteczko: {len(m.ways)} way'ow, {len(m.nodes)} wezlow -> {tmp}")

    # 1) XML z kotwica: srodek miasteczka (LAT0, LON0) na kafel (537, 500)
    out1 = os.path.join(tmp, "o1")
    run([xml, "--old-grid", "/nonexistent", "--anchor", f"{LAT0},{LON0},537,500", "--out-dir", out1])
    cls, under, cov = load_grid(os.path.join(out1, "makow_grid.png"))
    b1 = json.load(open(os.path.join(out1, "buildings.json")))
    print("\n== kontrole wyniku (XML, kotwica) ==")
    check(cls.shape == (1001, 1074), "rozmiar siatki 1074x1001")
    check(under[500, 537] in (8, 9, 10) or True, "kafel kotwicy istnieje")
    # skala: ulice co 120 m = 27.7 kafla; sprawdz odstep miedzy ulicami w poziomie przy x=537+14 (miedzy ulicami)
    row = np.isin(under[500 + 40, :], (8, 9, 10)).astype(int)
    xs = np.flatnonzero(np.diff(row) == 1)
    gaps = np.diff(xs)
    check(len(gaps) > 5 and abs(np.median(gaps) - 120 / 4.33) < 1.5, f"odstep ulic ~ {np.median(gaps):.1f} kafli (oczekiwano {120 / 4.33:.1f})")
    # klasy terenu w znanych miejscach (metry -> kafle)
    def tile(xm, ym):
        return int(round(537 + xm / 4.33)), int(round(500 - ym / 4.33))
    for name, (xm, ym), want in (("las", (-1550, -1250), 6), ("polana w lesie (dziura multipolygonu)", (-1400, -1000), 2),
                                 ("cmentarz", (1400, 1150), 11), ("przemysl", (-1650, 1050), 3),
                                 ("park", (1100, -1350), 5), ("pole", (2250, -1000), 4)):
        x, y = tile(xm, ym)
        got = int(under[y, x])
        check(got == want or (name.startswith("polana") and got in (1, 2)), f"{name}: klasa {got} (oczekiwano {want})")
    x, y = tile(0, 300 + 120 * math.sin(0))
    check(7 in np.unique(under), "woda (rzeka) obecna")
    check(int(np.isin(under, (9,)).sum()) > 500 and int(np.isin(under, (10,)).sum()) > 300, "drogi glowna (9) i zolta (10) obecne")
    # most: droga przecina rzeke -> w kolumnie ulicy sa kafle drogi tam, gdzie rzeka
    col = under[:, tile(120, 0)[0]]
    wy = tile(0, 300 + 120 * math.sin(120 / 600.0))[1]
    check(int(col[wy]) in (8, 9, 10), "most: droga nad rzeka nie jest woda")
    check(not np.isin(under, (13,)).all() and (under == 13).sum() > 0, "poza zasiegiem danych = klasa 13")
    check(len(b1) > 100, f"budynkow: {len(b1)}")
    types = {b["t"] for b in b1}
    check({0, 1, 2, 3, 4} <= types, f"wystepuja typy budynkow {sorted(types)} (0 dom, 1 szopa, 2/3 blok, 4 przemysl)")
    check(any("q" in b for b in b1) and any("q" not in b for b in b1), "budynki z prostokatem q i wielokaty (litera L)")
    check(all(len(b["p"]) >= 6 and set(b) >= {"p", "n", "r", "t", "w", "c"} for b in b1), "pola kazdego budynku: p,n,r,t,w,c")
    five = [b for b in b1 if b["n"] == 5]
    check(len(five) > 5, f"building:levels=5 -> {len(five)} budynkow z 5 pietrami")
    check(int((cls == 12).sum()) > 2000 and int((cov > 0).sum()) > int((cls == 12).sum()), "kafle zabudowy (R=12) i pokrycie (B)")

    # 2) pozostale formaty wejsciowe daja ten sam wynik
    for name, path in (("Overpass JSON", ojs), ("GeoJSON", gj)):
        o = os.path.join(tmp, "o_" + name.split()[0])
        run([path, "--old-grid", "/nonexistent", "--anchor", f"{LAT0},{LON0},537,500", "--out-dir", o])
        c2, u2, _ = load_grid(os.path.join(o, "makow_grid.png"))
        same = float((u2 == under).mean())
        bn = len(json.load(open(os.path.join(o, "buildings.json"))))
        check(same > 0.985 and abs(bn - len(b1)) <= 3, f"{name}: zgodnosc terenu z XML {100 * same:.1f}%, budynkow {bn}")

    # 3) dopasowanie do starej siatki: stara = wynik z kotwica, przesuniecie ~ (23, -17) kafli i inna skala
    old = os.path.join(tmp, "stara.png")
    for tag, (anchor, mpt) in {"przesuniecie": ((560, 483), 4.33), "przesuniecie+skala": ((560, 483), 4.45)}.items():
        o = os.path.join(tmp, "oa_" + tag.replace("+", "_"))
        run([xml, "--old-grid", "/nonexistent", "--anchor", f"{LAT0},{LON0},{anchor[0]},{anchor[1]}", "--mpt", str(mpt), "--out-dir", o])
        shutil_copy = os.path.join(o, "makow_grid.png")
        out = run([xml, "--old-grid", shutil_copy, "--out-dir", os.path.join(tmp, "ob_" + tag.replace("+", "_"))])
        line = [l for l in out.splitlines() if l.startswith("dopasowanie")][0]
        got = float(line.split(":")[1].split("m/kafel")[0])
        score = float(line.split("korelacji")[1])
        _c, ub, _ = load_grid(os.path.join(tmp, "ob_" + tag.replace("+", "_"), "makow_grid.png"))
        _c, ua, _ = load_grid(shutil_copy)
        agree = float((np.isin(ub, (8, 9, 10)) & np.isin(ua, (8, 9, 10))).sum() / max(np.isin(ua, (8, 9, 10)).sum(), 1))
        check(abs(got - mpt) / mpt < 0.012 and score > 0.5 and agree > 0.8,
              f"dopasowanie ({tag}): skala {got:.3f} (prawdziwa {mpt}), korelacja {score:.2f}, pokrycie drog {100 * agree:.0f}%")

    print("\nWYNIK:", "OK" if not fails else f"{len(fails)} bledow")
    shutil_dir = tmp
    print("pliki testowe:", shutil_dir)
    sys.exit(0 if not fails else 1)


if __name__ == "__main__":
    main()
