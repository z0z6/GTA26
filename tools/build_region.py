#!/usr/bin/env python3
"""
build_region.py: buduje mape calego regionu (Makow Mazowiecki + promien 10 km) dla gry.

Zrodla (wszystkie: (c) autorzy OpenStreetMap, ODbL):
  makow.osm.json         dokladne dane miasta (Overpass); uklad ulic, budynki, latarnie, drzewa, przejscia,
  data_src/makow_grid.png, data_src/buildings.json   siatka miasta zrobiona przez osm_to_grid.py,
  okolica.osm.json       OPCJONALNIE: dokladne dane okolicy (Overpass JSON, zapytanie nizej). Gdy plik istnieje,
                         zastepuje odczyt przyblizony, razem z prawdziwymi budynkami wsi,
  okolica_odczyt.json    okolica odczytana z przegladowej mapy OSM (dokladnosc ok. 20-40 m); uzywana, gdy
                         nie ma okolica.osm.json. Drogi, lasy, wody i wsie sa na swoich miejscach, a domy
                         w wioskach sa wtedy rozstawiane automatycznie wzdluz prawdziwych drog.

Wynik (data/):
  region.bin       gzip: W*H bajtow (klasa<<4 | podloze), potem W*H bajtow pokrycia budynkami (0..255)
  region.json      rozmiar, miejscowosci, punkty (szpital, komenda...), latarnie, drzewa, przejscia
  roads.json       graf drog: wezly + drogi (rodzaj, nazwa, szerokosc jezdni w kaflach, indeksy wezlow)
  buildings.json   obrysy budynkow
  overview.png     mapa pogladowa (minimapa i mapa pelnoekranowa)

Zapytanie Overpass (https://overpass-turbo.eu, Eksportuj -> surowe dane OSM -> okolica.osm.json):
  [out:json][timeout:180];
  ( nwr["building"](around:10200,52.8655,21.0985); way["highway"](around:10200,52.8655,21.0985);
    nwr["landuse"](around:10200,52.8655,21.0985); nwr["natural"~"wood|water|scrub|grassland|wetland"](around:10200,52.8655,21.0985);
    way["waterway"](around:10200,52.8655,21.0985); node["place"](around:10200,52.8655,21.0985); );
  (._;>;); out body;
"""
import collections
import gzip
import json
import math
import os
import sys
import types

import cv2
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import osm_to_grid as og  # noqa: E402

SIZE = 4700
CENTER = SIZE / 2
C_LAT, C_LON = 52.8655, 21.0985
RADIUS_M = 10000.0
# jezdnia w kaflach (1 kafel = 4,32 m): realne szerokosci polskich drog
WIDTH = {"primary": 2.0, "secondary": 1.7, "tertiary": 1.5, "unclassified": 1.2, "residential": 1.3, "living_street": 1.2,
         "service": 0.85, "pedestrian": 1.0, "road": 1.2, "track": 0.7, "footway": 0.4, "path": 0.35, "cycleway": 0.45, "steps": 0.4,
         "primary_link": 1.3, "secondary_link": 1.3, "tertiary_link": 1.2}
DRIVE = {"primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service", "road",
         "primary_link", "secondary_link", "tertiary_link", "pedestrian"}
CLS = {"primary": 9, "primary_link": 9, "secondary": 10, "tertiary": 10, "secondary_link": 10, "tertiary_link": 10}
KIND = ["primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service", "track", "footway"]


def kind_of(h):
    h = h.replace("_link", "")
    if h in ("path", "steps", "cycleway"):
        return KIND.index("footway")
    if h in ("road", "pedestrian"):
        return KIND.index("living_street")
    return KIND.index(h)


def main():
    rng = np.random.default_rng(20261222)
    feats, b = og.load_any(os.path.join(REPO, "makow.osm.json"))
    b = og.core_bounds(feats)
    lon0, lat0 = (b[1] + b[3]) / 2, (b[0] + b[2]) / 2
    tg = np.array(Image.open(os.path.join(REPO, "data_src", "makow_grid.png")).convert("RGB"))
    tcls, tund, tcov = tg[:, :, 0] >> 4, tg[:, :, 1] >> 4, tg[:, :, 2] >> 4
    lines = [(og.to_metres(f.rings[0], lon0, lat0), og.ROADS[f.tags["highway"]][1]) for f in feats
             if f.kind == "line" and f.tags.get("highway") in og.ROADS and
             not (f.tags["highway"] == "service" and f.tags.get("service") in og.SKIP_SERVICE)]
    mpt, ox, oy, score = og.register(lines, np.isin(tund, (8, 9, 10)), og.DEFAULT_MPT, 0.06)
    print(f"skala {mpt:.3f} m/kafel, korelacja {score:.2f}")
    assert score > 0.6

    def raw(ll):
        m = og.to_metres(np.asarray(ll, float).reshape(-1, 2), lon0, lat0)
        return np.stack([m[:, 0] / mpt + ox, -m[:, 1] / mpt + oy], 1)
    c0 = raw([[C_LON, C_LAT]])[0]
    OX, OY = int(round(CENTER - c0[0])), int(round(CENTER - c0[1]))

    def T(ll):
        return raw(ll) + [OX, OY]
    R = RADIUS_M / mpt
    print("przesuniecie siatki miasta:", OX, OY, "promien w kaflach: %.0f" % R)

    # --------------------------------------------------------------- okolica
    exact = os.path.join(REPO, "okolica.osm.json")
    have_exact = os.path.exists(exact)
    ofeats, tr, node_places = [], None, []
    if have_exact:
        ofeats, _ = og.load_any(exact)
        with open(exact, encoding="utf-8") as fh:
            node_places = [e for e in json.load(fh)["elements"] if e["type"] == "node" and "place" in e.get("tags", {})]
        print("okolica: dane dokladne,", len(ofeats), "obiektow")
    else:
        print("okolica: odczyt z mapy przegladowej")
    with open(os.path.join(REPO, "okolica_odczyt.json"), encoding="utf-8") as fh:
        tr = json.load(fh)

    H = W = SIZE
    und = np.full((H, W), 4, np.uint8)

    def fill(ll, c, img=und):
        cv2.fillPoly(img, [np.round(T(ll) * 16).astype(np.int32)], int(c), lineType=cv2.LINE_8, shift=4)

    def line(ll, wd, c, img=und):
        cv2.polylines(img, [np.round(T(ll) * 16).astype(np.int32)], False, int(c), max(1, int(round(wd))), cv2.LINE_8, 4)

    def draw_feats(fs):
        ar = []
        for f in fs:
            if f.kind == "poly" and "building" not in f.tags:
                g = og.ground_rule(f.tags)
                if g:
                    ar.append((g[1], g[0], f))
        for _p, c, f in sorted(ar, key=lambda a: a[0]):
            if len(f.rings) == 1:
                fill(f.rings[0], c)
            else:
                m = np.zeros((H, W), np.uint8)
                fill(f.rings[0], 1, m)
                for h in f.rings[1:]:
                    fill(h, 0, m)
                und[m > 0] = c
        for f in fs:
            if f.kind == "line" and f.tags.get("waterway") in og.WATER_LINES and f.tags.get("tunnel") not in ("yes", "culvert"):
                line(f.rings[0], og.WATER_LINES[f.tags["waterway"]] * 1.2, 7)
    if have_exact:
        draw_feats(ofeats)
    else:
        for p in tr["residential"]:
            fill(p, 2)
        for p in tr["grass"]:
            fill(p, 5)
        m = np.zeros((H, W), np.uint8)
        for p in tr["forest"]:
            fill(p, 1, m)
        for p in tr["forest_holes"]:
            fill(p, 0, m)
        und[m > 0] = 6
        for p in tr["lake"]:
            fill(p, 7)
        for p in tr["streams"]:
            line(p, 1.6, 7)
        draw_feats([f for f in feats if f.tags.get("waterway") == "river" or f.tags.get("landuse") in ("forest", "meadow")])

    # --------------------------------------------------------------- graf drog
    ways = []      # [highway, nazwa, pts, dokladne]
    for f in feats:
        h = f.tags.get("highway")
        if f.kind == "line" and h in WIDTH and f.tags.get("indoor") != "yes":
            n = f.tags.get("name", "")
            if not n and f.tags.get("ref") and h in ("primary", "secondary", "tertiary"):
                n = ("DK" if h == "primary" else "DW" if h == "secondary" else "") + f.tags["ref"]
            ways.append([h, n, T(f.rings[0]), True])
    town_rect = (OX, OY, OX + tcls.shape[1], OY + tcls.shape[0])
    if have_exact:
        for f in ofeats:
            h = f.tags.get("highway")
            if f.kind == "line" and h in WIDTH:
                p = T(f.rings[0])
                inside = ((p[:, 0] > town_rect[0]) & (p[:, 0] < town_rect[2]) & (p[:, 1] > town_rect[1]) & (p[:, 1] < town_rect[3])).all()
                if not inside:
                    ways.append([h, f.tags.get("name", "") or f.tags.get("ref", ""), p, True])
    else:
        # odczyt nie moze dublowac dokladnych drog: odcinki biegnace tuz obok nich odpadaja
        occ = np.zeros((H, W), np.uint8)
        for h, n, p, _ in ways:
            if h in DRIVE or h == "track":
                cv2.polylines(occ, [np.round(p).astype(np.int32)], False, 1, 25)
        for q in tr["roads"]:
            p = T(q["p"])
            L = np.hypot(*np.diff(p, axis=0).T)
            k = np.maximum(1, (L / 3).astype(int))
            d = [p[0]]
            for a, z, kk in zip(p, p[1:], k):
                d += [a + (z - a) * t / kk for t in range(1, kk + 1)]
            d = np.array(d)
            io = np.clip(np.round(d).astype(int), 0, SIZE - 1)
            hid = occ[io[:, 1], io[:, 0]] > 0
            s = 0
            while s < len(d):
                if hid[s]:
                    s += 1
                    continue
                e = s
                while e + 1 < len(d) and not hid[e + 1]:
                    e += 1
                seg = d[max(0, s - 1):min(len(d), e + 2)]
                if np.hypot(*np.diff(seg, axis=0).T).sum() > 20:
                    seg = cv2.approxPolyDP(seg.astype(np.float32).reshape(-1, 1, 2), 0.8, False).reshape(-1, 2).astype(float)
                    ways.append([q["h"], q["n"], seg, False])
                s = e + 1
    # przyciecie do kola 10 km
    cut = []
    for h, n, p, ex in ways:
        d = np.hypot(p[:, 0] - CENTER, p[:, 1] - CENTER) < R - 4
        s = None
        for i in range(len(p) + 1):
            if i < len(p) and d[i]:
                s = i if s is None else s
            elif s is not None:
                if i - s >= 2:
                    cut.append([h, n, p[s:i], ex])
                s = None
    ways = cut
    # dosuniecie koncow do najblizszej drogi i wstawienie tam wezla
    seg_a, seg_b, seg_w, seg_i = [], [], [], []
    for wi, (h, n, p, ex) in enumerate(ways):
        if h in DRIVE or h == "track":
            for i in range(len(p) - 1):
                seg_a.append(p[i]); seg_b.append(p[i + 1]); seg_w.append(wi); seg_i.append(i)
    sa, sb, sw, si = np.array(seg_a), np.array(seg_b), np.array(seg_w), np.array(seg_i)
    ins = collections.defaultdict(list)
    ends = collections.Counter()
    for h, n, p, ex in ways:
        for q in p:
            ends[(round(q[0], 2), round(q[1], 2))] += 1
    snapped = 0
    for wi, (h, n, p, ex) in enumerate(ways):
        if ex or not (h in DRIVE):
            continue
        for e in (0, -1):
            q = p[e]
            if ends[(round(q[0], 2), round(q[1], 2))] > 1:
                continue
            ab = sb - sa
            t = np.clip(((q - sa) * ab).sum(1) / np.maximum((ab ** 2).sum(1), 1e-9), 0, 1)
            pr = sa + ab * t[:, None]
            dd = np.hypot(*(pr - q).T)
            dd[sw == wi] = 1e9
            j = int(dd.argmin())
            lim = 60 if not (h == "unclassified") else 45
            if dd[j] < lim:
                np_ = np.round(pr[j], 2)
                if t[j] in (0.0, 1.0):
                    np_ = sa[j] if t[j] == 0 else sb[j]
                else:
                    ins[int(sw[j])].append((int(si[j]) + float(t[j]), np_))
                if dd[j] > 1:
                    ways[wi][2] = np.vstack([[np_], ways[wi][2]]) if e == 0 else np.vstack([ways[wi][2], [np_]])
                    if e == 0:
                        ins[wi] = [(a + 1, z) for a, z in ins[wi]]
                        si[sw == wi] += 1
                else:
                    ways[wi][2][e] = np_
                snapped += 1
    for wi, lst in ins.items():
        p = ways[wi][2]
        out = []
        lst.sort(key=lambda x: x[0])
        k = 0
        for i in range(len(p)):
            out.append(p[i])
            while k < len(lst) and lst[k][0] < i + 1:
                out.append(lst[k][1]); k += 1
        ways[wi][2] = np.array(out)
    # skrzyzowania: przecinajace sie odcinki, z ktorych choc jeden pochodzi z odczytu, dostaja wspolny wezel
    sg = [(wi, i, p[i], p[i + 1], ex) for wi, (h, n, p, ex) in enumerate(ways) if h in DRIVE for i in range(len(p) - 1)]
    Pa = np.array([q[2] for q in sg]); Pb = np.array([q[3] for q in sg]); Pd = Pb - Pa
    ins2 = collections.defaultdict(list)
    ncross = 0
    for j, (wi, i, a0, b0, ex) in enumerate(sg):
        if ex:
            continue
        d0 = b0 - a0
        den = d0[0] * Pd[:, 1] - d0[1] * Pd[:, 0]
        r0 = Pa - a0
        with np.errstate(divide="ignore", invalid="ignore"):
            t0 = (r0[:, 0] * Pd[:, 1] - r0[:, 1] * Pd[:, 0]) / den
            u0 = (r0[:, 0] * d0[1] - r0[:, 1] * d0[0]) / den
        for k in np.nonzero((t0 > 0.001) & (t0 < 0.999) & (u0 > 0.001) & (u0 < 0.999))[0]:
            if sg[k][0] == wi or (not sg[k][4] and k < j):
                continue
            x = np.round(a0 + d0 * t0[k], 2)
            ins2[wi].append((i + float(t0[k]), x))
            ins2[sg[k][0]].append((sg[k][1] + float(u0[k]), x))
            ncross += 1
    for wi, lst in ins2.items():
        p = ways[wi][2]
        lst.sort(key=lambda x: x[0])
        out, k = [], 0
        for i in range(len(p)):
            out.append(p[i])
            while k < len(lst) and lst[k][0] < i + 1:
                out.append(lst[k][1]); k += 1
        ways[wi][2] = np.array(out)
    print("dodanych skrzyzowan:", ncross)
    # wezly wspolne (zaokraglenie do 5 cm) + uproszczenie z zachowaniem skrzyzowan
    cnt = collections.Counter()
    for h, n, p, ex in ways:
        for i, q in enumerate(p):
            cnt[(round(q[0], 2), round(q[1], 2))] += 1 if 0 < i < len(p) - 1 else 2
    nid, nodes, wout = {}, [], []
    for h, n, p, ex in ways:
        keys = [(round(q[0], 2), round(q[1], 2)) for q in p]
        keep = [0]
        for i in range(1, len(keys)):
            if cnt[keys[i]] > 1 or i == len(keys) - 1:
                seg = p[keep[-1]:i + 1]
                if len(seg) > 2:
                    ap = cv2.approxPolyDP(seg.astype(np.float32).reshape(-1, 1, 2), 0.12, False).reshape(-1, 2)
                    j0 = keep[-1]
                    for a in ap[1:-1]:
                        keep.append(j0 + int(np.hypot(*(seg - a).T).argmin()))
                keep.append(i)
        idx = []
        for i in keep:
            k = keys[i]
            if k not in nid:
                nid[k] = len(nodes)
                nodes.append(k)
            if not idx or idx[-1] != nid[k]:
                idx.append(nid[k])
        if len(idx) > 1:
            wout.append({"k": kind_of(h), "n": n, "w": WIDTH[h], "i": idx, "x": int(ex), "d": int(h in DRIVE)})
    # laczenie rozlacznych kawalkow sieci: najblizszy wezel kawalka -> najblizsza droga reszty sieci
    def comps():
        par = list(range(len(nodes)))

        def find(a):
            while par[a] != a:
                par[a] = par[par[a]]; a = par[a]
            return a
        for w in wout:
            if w["d"]:
                for a, z in zip(w["i"], w["i"][1:]):
                    par[find(a)] = find(z)
        g = collections.defaultdict(list)
        for k, w in enumerate(wout):
            if w["d"]:
                g[find(w["i"][0])].append(k)
        return g
    joined = 0
    for _round in range(400):
        g = comps()
        best_id = max(g, key=lambda c: len(g[c]))
        best = None
        S = [(k, j, wout[k]["i"][j], wout[k]["i"][j + 1]) for c in g if c == best_id for k in g[c] for j in range(len(wout[k]["i"]) - 1)]
        A = np.array([nodes[q[2]] for q in S], float); B = np.array([nodes[q[3]] for q in S], float); AB = B - A
        for c in g:
            if c == best_id or all(wout[k]["x"] for k in g[c]):
                continue
            cand = {wout[k]["i"][e] for k in g[c] for e in (0, -1)}
            for v in cand:
                q = np.array(nodes[v])
                t = np.clip(((q - A) * AB).sum(1) / np.maximum((AB ** 2).sum(1), 1e-9), 0, 1)
                dd = np.hypot(*(A + AB * t[:, None] - q).T)
                j = int(dd.argmin())
                if dd[j] < 90 and (best is None or dd[j] < best[0]):
                    best = (dd[j], v, S[j], A[j] + AB[j] * t[j], g[c][0], c)
        if best is None:
            break
        _dd, v, (k, j, na, nb), pt, k0, _c = best
        pt = (round(float(pt[0]), 2), round(float(pt[1]), 2))
        if pt in nid:
            m = nid[pt]
        else:
            m = nid[pt] = len(nodes); nodes.append(pt)
            wout[k]["i"].insert(j + 1, m)
        if m != v:
            best_w = max((wout[z] for z in g[_c] if v in wout[z]["i"]), key=lambda w: w["w"])
            wout.append({"k": best_w["k"], "n": best_w["n"], "w": best_w["w"], "i": [v, m], "x": 0, "d": 1})
        else:
            break
        joined += 1
    # luki na drogach glownych: slepy koniec drogi krajowej/wojewodzkiej/powiatowej -> najblizsza inna droga glowna,
    # jezeli po sieci jest do niej daleko (zla styczka odczytu z dokladnymi danymi)
    fixed = 0
    for _round in range(60):
        deg = collections.Counter()
        nb = collections.defaultdict(list)
        for w in wout:
            if w["d"]:
                for a_, z_ in zip(w["i"], w["i"][1:]):
                    L_ = math.dist(nodes[a_], nodes[z_])
                    deg[a_] += 1; deg[z_] += 1
                    nb[a_].append((z_, L_)); nb[z_].append((a_, L_))
        mains = [(k, j) for k, w in enumerate(wout) if w["d"] and w["k"] <= 2 for j in range(len(w["i"]) - 1)]
        A = np.array([nodes[wout[k]["i"][j]] for k, j in mains]); B = np.array([nodes[wout[k]["i"][j + 1]] for k, j in mains]); AB = B - A
        done_ = False
        for k0, w in enumerate(wout):
            if not w["d"] or w["k"] > 2:
                continue
            for v in (w["i"][0], w["i"][-1]):
                q = np.array(nodes[v])
                if deg[v] != 1 or math.hypot(q[0] - CENTER, q[1] - CENTER) > R - 40:
                    continue
                dist = {v: 0.0}
                import heapq
                hq = [(0.0, v)]
                while hq:
                    d0, u = heapq.heappop(hq)
                    if d0 > dist[u] or d0 > 260:
                        continue
                    for o, L_ in nb[u]:
                        if d0 + L_ < dist.get(o, 1e9):
                            dist[o] = d0 + L_; heapq.heappush(hq, (d0 + L_, o))
                t_ = np.clip(((q - A) * AB).sum(1) / np.maximum((AB ** 2).sum(1), 1e-9), 0, 1)
                P_ = A + AB * t_[:, None]
                dd = np.hypot(*(P_ - q).T)
                for j_ in np.argsort(dd)[:40]:
                    if dd[j_] > 75:
                        break
                    k, j = mains[j_]
                    na, nb_ = wout[k]["i"][j], wout[k]["i"][j + 1]
                    if min(dist.get(na, 1e9), dist.get(nb_, 1e9)) < 250:
                        continue
                    pt = (round(float(P_[j_][0]), 2), round(float(P_[j_][1]), 2))
                    if pt in nid:
                        m = nid[pt]
                    else:
                        m = nid[pt] = len(nodes); nodes.append(pt)
                        wout[k]["i"].insert(j + 1, m)
                    wout.append({"k": w["k"], "n": w["n"], "w": w["w"], "i": [v, m], "x": 0, "d": 1})
                    done_ = True
                    break
                if done_:
                    break
            if done_:
                break
        if not done_:
            break
        fixed += 1
    print("zaszytych luk na drogach glownych:", fixed)
    print("polaczonych kawalkow sieci:", joined)
    # tylko glowna skladowa sieci przejezdnej jest "d"
    par = list(range(len(nodes)))

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]; a = par[a]
        return a
    for w in wout:
        if w["d"]:
            for a, z in zip(w["i"], w["i"][1:]):
                par[find(a)] = find(z)
    comp = collections.Counter(find(i) for w in wout if w["d"] for i in w["i"])
    big = comp.most_common(1)[0][0]
    lost = 0
    keepw = []
    for w in wout:
        if w["d"] and find(w["i"][0]) != big:
            lost += 1
            if not w["x"]:
                continue
            w["d"] = 0
        keepw.append(w)
    wout = keepw
    km = sum(math.dist(nodes[a], nodes[z]) for w in wout if w["d"] for a, z in zip(w["i"], w["i"][1:])) * mpt / 1000
    print(f"drogi: {len(wout)} odcinkow, {len(nodes)} wezlow, {km:.0f} km przejezdnych, dosunietych koncow {snapped}, poza siecia {lost}")

    # --------------------------------------------------------------- raster drog i miasto
    # miasto: dokladna siatka; kafle "nieopisane" w szczerym polu zamieniamy na pole
    th, tw = tund.shape
    built = np.isin(tund, (2, 3, 8, 9, 10)) | (tcls == 12)
    near = cv2.dilate(built.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17))) > 0
    tu = tund.copy()
    isr = np.isin(tu, (8, 9, 10))
    tu[isr] = 1
    dense = cv2.blur((tcls == 12).astype(np.float32), (41, 41)) > 0.035
    tu[(tu == 1) & ~dense & isr] = 5
    tu[(tund == 1) & ~near] = 4
    tu[(tund == 1) & near & ~dense] = 5
    grave = cv2.dilate((tund == 11).astype(np.uint8), np.ones((13, 13))) > 0
    tu[(tund == 1) & grave & ~dense] = 5             # alejki cmentarza: trawa, nie pole
    sub = und[OY:OY + th, OX:OX + tw]
    ok = tund != 13
    sub[ok] = tu[ok]
    road = np.zeros((H, W), np.uint8)
    for want in (8, 10, 9):
        for w in wout:
            if w["d"]:
                hk = KIND[w["k"]]
                if CLS.get(hk, 8) != want:
                    continue
                p = np.array([nodes[i] for i in w["i"]])
                cv2.polylines(road, [np.round((p - 0.5) * 16).astype(np.int32)], False, want, max(1, int(round(w["w"] + 0.4))), cv2.LINE_8, 4)
    cls = und.copy()
    town_solid = np.zeros((H, W), bool)
    town_solid[OY:OY + th, OX:OX + tw] = tcls == 12
    cov = np.zeros((H, W), np.uint8)
    cov[OY:OY + th, OX:OX + tw] = tcov * 17
    # mosty: droga nad woda; podloze pod mostem zostaje woda (rysuje je shader), klasa = droga
    bridge = (road > 0) & (und == 7)
    cls[road > 0] = road[road > 0]
    und[(road > 0) & ~bridge & np.isin(und, (4, 6, 7))] = 5
    cls[town_solid & (road == 0)] = 12
    cov[(road > 0)] = np.minimum(cov[road > 0], 90)

    # --------------------------------------------------------------- budynki
    with open(os.path.join(REPO, "data_src", "buildings.json")) as fh:
        blds = json.load(fh)
    for q in blds:
        q["p"] = [round(v + (OX if i % 2 == 0 else OY), 2) for i, v in enumerate(q["p"])]
        if "q" in q:
            q["q"][0] = round(q["q"][0] + OX, 2); q["q"][1] = round(q["q"][1] + OY, 2)
    ntown = len(blds)
    src = ofeats if have_exact else feats
    bl = []
    for f in src:
        if f.kind == "poly" and f.tags.get("building", "no") != "no":
            ring = T(f.rings[0])
            c = ring.mean(0)
            i, j = int(c[0]) - OX, int(c[1]) - OY
            if 0 <= i < tw and 0 <= j < th and tund[j, i] != 13:
                continue
            if math.hypot(c[0] - CENTER, c[1] - CENTER) < R - 6 and len(ring) >= 4:
                bl.append((f, ring))
    extra = og.make_buildings(bl, und, types.SimpleNamespace(min_area=1.0))
    print("budynki: miasto", ntown, "+ dokladne poza miastem", len(extra))

    def stamp(q):
        p = np.array(q["p"]).reshape(-1, 2)
        x0, y0 = np.floor(p.min(0)).astype(int) - 1
        x1, y1 = np.ceil(p.max(0)).astype(int) + 2
        m = np.zeros(((y1 - y0) * 4, (x1 - x0) * 4), np.uint8)
        cv2.fillPoly(m, [np.round((p - [x0, y0]) * 4 * 16).astype(np.int32)], 255, cv2.LINE_8, 4)
        c = m.reshape(y1 - y0, 4, x1 - x0, 4).mean((1, 3))
        s = cov[y0:y1, x0:x1]
        np.maximum(s, c.astype(np.uint8), out=s)
        cs = cls[y0:y1, x0:x1]
        cs[(c > 127) & (cs < 7)] = 12
    for q in extra:
        stamp(q)
    blds += extra

    places = []
    if have_exact:
        for e in node_places:
            if e["tags"]["place"] in ("village", "hamlet", "town") and "name" in e["tags"]:
                q = T([[e["lon"], e["lat"]]])[0]
                places.append([e["tags"]["name"], round(float(q[0]), 1), round(float(q[1]), 1)])
    have = {q[0] for q in places}
    for n, lo, la in tr["places"]:                 # zlecenia odwoluja sie do tych nazw, wiec musza byc zawsze
        if n not in have:
            q = T([[lo, la]])[0]
            places.append([n, round(float(q[0]), 1), round(float(q[1]), 1)])
    places = [p for p in places if math.hypot(p[1] - CENTER, p[2] - CENTER) < R - 20]

    if not have_exact:
        # domy w wioskach: wzdluz prawdziwych drog, gesciej przy srodku wsi i na terenach zabudowy
        pc = np.array([p[1:] for p in places])
        block = (road > 0) | (und == 7) | (und == 6)
        block[OY:OY + th, OX:OX + tw] |= ok
        free = cv2.dilate(block.astype(np.uint8), np.ones((3, 3))) == 0
        used = (cov > 0)
        n = 0
        for w in wout:
            if not w["d"] or w["k"] == 6:
                continue
            p = np.array([nodes[i] for i in w["i"]], float)
            for a, z in zip(p, p[1:]):
                L = math.dist(a, z)
                if L < 0.5:
                    continue
                d = (z - a) / L
                for side in (-1, 1):
                    s = rng.uniform(0, 5)
                    while s < L:
                        q = a + d * s
                        dv = np.hypot(*(pc - q).T).min()
                        i, j = int(q[0]), int(q[1])
                        resid = (und[max(j - 8, 0):j + 9, max(i - 8, 0):i + 9] == 2).any()
                        pr = 0.80 if resid else 0.62 if dv < 75 else 0.36 if dv < 150 else 0.10 if dv < 260 else 0.025
                        if rng.random() < pr:
                            nrm = np.array([-d[1], d[0]]) * side
                            hw, hh = rng.uniform(1.0, 1.7), rng.uniform(0.85, 1.25)
                            set_b = w["w"] / 2 + rng.uniform(1.6, 3.6) + hh
                            tries = [(q + nrm * set_b, hw, hh, 0)]
                            if rng.random() < 0.6:
                                tries.append((q + nrm * (set_b + rng.uniform(4.2, 7.0)) + d * rng.uniform(-2, 2), rng.uniform(1.2, 2.9), rng.uniform(0.8, 1.2), 1))
                            ang = math.atan2(d[1], d[0]) + rng.normal(0, 0.03) + (math.pi / 2 if rng.random() < 0.35 else 0)
                            for c, A, B, t in tries:
                                if math.hypot(c[0] - CENTER, c[1] - CENTER) > R - 8:
                                    continue
                                ca, sa_ = math.cos(ang), math.sin(ang)
                                poly = [(c[0] + sx * A * ca - sy * B * sa_, c[1] + sx * A * sa_ + sy * B * ca) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                                pa = np.array(poly)
                                x0, y0 = np.floor(pa.min(0)).astype(int) - 1
                                x1, y1 = np.ceil(pa.max(0)).astype(int) + 1
                                if x0 < 1 or y0 < 1 or x1 >= W or y1 >= H or not free[y0:y1, x0:x1].all() or used[y0:y1, x0:x1].any():
                                    continue
                                e = {"p": [round(float(v), 2) for xy in poly for v in xy], "n": (1 if t else int(rng.choice([1, 2, 2]))), "r": 1 if rng.random() < .8 else 2,
                                     "t": 1 if t else 0, "w": int(rng.integers(0, 6)), "c": int(rng.integers(0, 5)),
                                     "q": [round(float(c[0]), 2), round(float(c[1]), 2), round(float(max(A, B)), 2), round(float(min(A, B)), 2), round(ang if A >= B else ang + math.pi / 2, 3)], "g": 1}
                                blds.append(e); stamp(e); used[y0:y1, x0:x1] = True; n += 1
                                g = und[max(y0 - 1, 0):y1 + 1, max(x0 - 1, 0):x1 + 1]
                                g[g == 4] = 5
                        s += rng.uniform(5.0, 8.5)
        print("budynki wiejskie rozstawione wzdluz drog:", n)
    # podworka przejmuja zmiane podloza
    m = (cls < 7) & (cls != und)
    cls[m] = und[m]

    yy, xx = np.ogrid[:H, :W]
    out = (xx - CENTER) ** 2 + (yy - CENTER) ** 2 > R * R
    cls[out] = 13; und[out] = 13; cov[out] = 0

    # --------------------------------------------------------------- punkty z OSM
    with open(os.path.join(REPO, "makow.osm.json"), encoding="utf-8") as fh:
        el = json.load(fh)["elements"]
    N = {e["id"]: e for e in el if e["type"] == "node"}
    WY = {e["id"]: e for e in el if e["type"] == "way"}
    props = {"lamps": [], "trees": [], "cross": [], "stops": []}
    poi = {}

    def pos(e):
        if e["type"] == "relation":
            e = WY[e["members"][0]["ref"]]
        ll = [(N[i]["lon"], N[i]["lat"]) for i in e["nodes"]] if "nodes" in e else [(e["lon"], e["lat"])]
        return [round(float(v), 2) for v in T([np.mean(ll, 0)])[0]]
    names = {"police": "komenda", "hospital": "szpital", "fuel": "stacja", "vehicle_inspection": "warsztat"}
    for e in el:
        t = e.get("tags", {})
        if e["type"] == "node":
            k = {"street_lamp": "lamps", "crossing": "cross", "bus_stop": "stops"}.get(t.get("highway")) or ("trees" if t.get("natural") == "tree" else None)
            if k:
                props[k] += pos(e)
        for key in (t.get("amenity"), t.get("building")):
            if key in names:
                poi[names[key]] = pos(e)
        if t.get("name") in ("Zalew", "Park Sapera", "Stadion Miejski", "Miejski Dom Kultury"):
            poi[t["name"]] = pos(e)
    ox0 = [OX, OY]
    old_labels = [["Rynek", 534, 442], ["Zalew", 608, 352], ["Park Sapera", 577, 505], ["Szpital", 296, 544], ["Cmentarz", 353, 732],
                  ["Jarmark", 367, 294], ["Mleczarnia", 352, 192], ["Stadion", 645, 561], ["Liceum", 471, 411], ["Stacja wąskotorowa", 358, 419],
                  ["Osiedle Ciechanowska", 440, 353], ["Osiedle Rzemiosła", 243, 299], ["Osiedle Pomowskie", 692, 305], ["Osiedle Polna", 397, 577],
                  ["Osiedle Królów Polskich", 460, 512], ["Osiedle Grzanka", 670, 620]]
    labels = [[n, x + ox0[0], y + ox0[1]] for n, x, y in old_labels]
    meta = {"size": SIZE, "mpt": round(mpt, 4), "radius": round(R, 1), "off": ox0, "exact": have_exact, "places": places, "labels": labels, "poi": poi, **props}

    dd = os.path.join(REPO, "data")
    os.makedirs(dd, exist_ok=True)
    rawb = ((cls.astype(np.uint8) << 4) | und).tobytes() + cov.tobytes()
    with open(os.path.join(dd, "region.bin"), "wb") as fh:
        fh.write(gzip.compress(rawb, 9, mtime=0))

    def dump(name, o):
        with open(os.path.join(dd, name), "w", encoding="utf-8") as fh:
            json.dump(o, fh, ensure_ascii=False, separators=(",", ":"))
    dump("region.json", meta)
    dump("roads.json", {"nodes": [round(v, 2) for q in nodes for v in q], "ways": [{k: v for k, v in w.items() if k != "x"} for w in wout]})
    dump("buildings.json", blds)

    # --------------------------------------------------------------- mapa pogladowa (1 px = 2 kafle)
    pal = np.zeros((16, 3), np.uint8)
    for k, c in {1: "3c3f45", 2: "43474a", 3: "4a4652", 4: "2f3a2c", 5: "35492f", 6: "1f3a26", 7: "2a5d78", 11: "3b4a40", 12: "8d8779", 13: "0d0f12"}.items():
        pal[k] = [int(c[i:i + 2], 16) for i in (0, 2, 4)]
    img = pal[np.where(cls == 12, 12, und)]
    S2 = SIZE // 2
    img = cv2.resize(img, (S2, S2), interpolation=cv2.INTER_AREA)
    for kk, col, th_ in ((6, (110, 112, 118), 1), (4, (150, 152, 158), 1), (5, (150, 152, 158), 1), (3, (140, 142, 148), 1), (2, (214, 208, 180), 2), (1, (240, 214, 120), 2), (0, (246, 160, 80), 3)):
        for w in wout:
            if w["k"] == kk and w["d"]:
                p = np.array([nodes[i] for i in w["i"]]) / 2
                cv2.polylines(img, [np.round(p * 16).astype(np.int32)], False, col, th_, cv2.LINE_AA, 4)
    Image.fromarray(img).save(os.path.join(dd, "overview.png"))
    print("budynki razem:", len(blds), "miejscowosci:", len(places), "poi:", poi)


if __name__ == "__main__":
    main()
