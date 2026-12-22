#!/usr/bin/env python3
"""Synteza tekstur gry (wlasne, bez zdjec i cudzych materialow). Wymaga: numpy, opencv-python, scipy.

textures/surfaces.webp   2 x 8 kafli po 1024 px, importowane jako Texture2DArray (indeksy L_* w shaders/common.gdshaderinc)
textures/crowns.webp     4 x 2 korony drzew po 512 px z przezroczystoscia

Kazda powierzchnia powtarza sie bez szwu i ma realna skale (podana w metrach przy funkcji). Swiatlo pada z polnocnego zachodu,
tak jak w shaderach i cieniach budynkow."""
import math
import os

import cv2
import numpy as np
import scipy.ndimage as ndi
from scipy.spatial import cKDTree

N = 1024
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "textures")
rng = np.random.default_rng(1410)
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)


def g(a, s):
    return ndi.gaussian_filter(a, s, mode="wrap")


def noise(beta=1.0, lo=1, hi=None, seed=None):
    """Szum 1/f^beta, okresowy, znormalizowany do sredniej 0 i odchylenia 1."""
    r = np.random.default_rng(seed) if seed is not None else rng
    F = np.fft.rfft2(r.normal(size=(N, N)))
    fy, fx = np.fft.fftfreq(N)[:, None] * N, np.fft.rfftfreq(N)[None] * N
    f = np.hypot(fx, fy); f[0, 0] = 1
    k = f ** -beta * (f >= lo)
    if hi:
        k *= np.exp(-(f / hi) ** 2)
    a = np.fft.irfft2(F * k, s=(N, N)); return ((a - a.mean()) / a.std()).astype(np.float32)


def light(h, k=1.0):
    """Oswietlenie z mapy wysokosci (px), swiatlo z NW."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
    n = np.sqrt(1 + (dx * k) ** 2 + (dy * k) ** 2)
    return (0.5 * dx * k + 0.42 * dy * k + 0.76) / n / 0.76


def col(rgb, m):
    return np.asarray(rgb, np.float32)[None, None] * m[..., None]


def mix(a, b, m):
    return a * (1 - m[..., None]) + b * m[..., None]


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def strokes(img, n, length, colors, width=1, ang=None, spread=math.pi, bend=0.3, dens=None, pos=None):
    """Zdzbla/igly/slomki: krotkie wygiete kreski z zawijaniem na brzegach."""
    pal = np.asarray(colors, np.float32)
    P = rng.uniform(0, N, (n, 2)) if pos is None else pos(n)
    if dens is not None:
        P = P[rng.random(len(P)) < dens[P[:, 1].astype(int) % N, P[:, 0].astype(int) % N]]
    n = len(P)
    a = rng.uniform(0, 2 * math.pi, n) if ang is None else ang + rng.normal(0, spread, n)
    L = rng.uniform(*length, n); c = pal[rng.integers(0, len(pal), n)] * rng.uniform(.82, 1.15, (n, 1))
    b = rng.normal(0, bend, n)
    p1 = P + np.stack([np.cos(a), np.sin(a)], 1) * (L * .5)[:, None]
    p2 = p1 + np.stack([np.cos(a + b), np.sin(a + b)], 1) * (L * .5)[:, None]
    lo = np.minimum(np.minimum(P, p1), p2).min(1) < 2; hi = np.maximum(np.maximum(P, p1), p2).max(1) > N - 2
    for i in range(n):
        q = np.stack([P[i], p1[i], p2[i]])
        w = width if np.isscalar(width) else int(rng.integers(width[0], width[1] + 1))
        for ox in ((0,) if not (lo[i] or hi[i]) else (-N, 0, N)):
            for oy in ((0,) if not (lo[i] or hi[i]) else (-N, 0, N)):
                cv2.polylines(img, [np.round((q + [ox, oy]) * 16).astype(np.int32)], False, c[i].tolist(), w, cv2.LINE_AA, 4)
    return img


def stones(n, seed):
    """Voronoi okresowy: (odleglosc, druga odleglosc, id)."""
    r = np.random.default_rng(seed); p = r.uniform(0, N, (n, 2))
    d, i = cKDTree(p, boxsize=N).query(np.stack([X.ravel(), Y.ravel()], 1), k=2)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N), r


def asphalt():                                              # 8,64 m, drobne kruszywo w lepiszczu
    d, d2, i, r = stones(70000, 1); t = r.normal(0, 1, 70000)[i]; pale = r.random(70000)[i] > .90
    core = np.clip(1.5 - d / 2.0, 0, 1)
    m = 70 + 8.5 * t * core + 26 * pale * core * np.abs(t) + 5.5 * rng.normal(size=(N, N)) - 7 * (1 - core)
    m = m * (1 + .030 * noise(1.4, 2, 50)) * light(.35 * core, .8)
    w = r.uniform(-1, 1, 70000)[i]
    return np.stack([m * (1.02 + .035 * w * core), m, m * (.98 - .035 * w * core)], 2)


def joints(ax, w, soft):
    f = np.abs((ax + .5) % 1 - .5); return 1 - sm(w, w + soft, f)


def slabs():                                                # 8 m, plyty 50 x 50 cm
    u, v = X / 64, Y / 64
    i = (u.astype(int) * 57 + v.astype(int) * 131) % 256
    r = np.random.default_rng(3); t = r.normal(1, .055, 256)[i]; tint = r.normal(0, .02, 256)[i]
    j = np.maximum(joints(u, .018, .022), joints(v, .018, .022))
    gr = noise(.25, 8, 330)
    h = (1 - j) * 2.2 + .22 * gr + r.normal(0, .02, 256)[i] * ((u % 1) - .5) * 60
    m = 150 * t * light(h, .55) * (1 + .03 * gr + .045 * noise(1.6, 2, 40)) * (1 - .10 * (rng.random((N, N)) > .985))
    c = np.stack([m * (1.015 + tint), m, m * (.945 - tint)], 2)
    dirt = sm(.2, 1.6, noise(1.2, 3, 80)) * .16; c *= (1 - dirt)[..., None]
    c = mix(c, col((82, 78, 66), 1 + .15 * gr), j * .85)
    moss = j * sm(.4, 1.3, noise(1.0, 3, 60)) * .7
    return mix(c, col((88, 98, 52), 1 + .2 * gr), moss)


def kostka():                                               # 4 m, kostka 10 x 20 cm w jodelke
    S = 40 / N; x, y = X * S, Y * S
    i, j = np.floor(x).astype(int), np.floor(y).astype(int); k = (i - j) % 4; ho = k < 2
    bx = np.where(ho, i - k, i); by = np.where(ho, j, j - (k == 2)); w = np.where(ho, 2, 1); h_ = np.where(ho, 1, 2)
    fx, fy = x - bx, y - by
    e = np.minimum(np.minimum(fx, w - fx), np.minimum(fy, h_ - fy))
    id_ = ((bx % 40) * 73 + (by % 40) * 151 + ho * 7) % 1024
    r = np.random.default_rng(5); t = r.normal(1, .085, 1024)[id_]; pink = (r.random(1024)[id_] < .0)
    gr = noise(.2, 16, 400); H = sm(.015, .15, e) * 3.2 + .22 * gr
    m = 128 * t * light(H, .6) * (1 + .035 * gr + .04 * noise(1.5, 2, 30))
    c = np.stack([m * 1.03, m * .995, m * .94], 2)
    jn = 1 - sm(.02, .075, e)
    c = mix(c, col((84, 78, 62), 1 + .25 * noise(.3, 20)), jn * .9)
    return mix(c, col((86, 98, 48), 1 + .2 * gr), jn * sm(.7, 1.5, noise(1.1, 2, 40)) * .75)


def concrete():                                             # 8,64 m, plyty betonowe 2,16 m
    u, v = X / 256, Y / 256
    i = u.astype(int) * 4 + v.astype(int); t = np.random.default_rng(8).normal(1, .045, 16)[i]
    j = np.maximum(joints(u, .006, .006), joints(v, .006, .006)); gr = noise(.35, 4, 380)
    pits = g((rng.random((N, N)) > .9975).astype(np.float32), .9) * 5
    m = 142 * t * light((1 - j) * 2 + .16 * gr - pits, .6) * (1 + .03 * gr + .06 * noise(1.5, 1, 30))
    m *= 1 - .28 * sm(1.1, 2.4, noise(1.7, 2, 40, 99))      # plamy po oleju
    c = np.stack([m * 1.01, m, m * .95], 2)
    edge = np.maximum(joints(u, .0, .05), joints(v, .0, .05)) * sm(.2, 1.5, noise(1, 3, 90))
    c *= (1 - .18 * edge)[..., None]
    c = mix(c, col((66, 62, 52), 1 + .2 * gr), j * .9)
    im = c.astype(np.float32).copy()
    return strokes(im, 900, (6, 16), [(92, 112, 48), (112, 124, 60)], 1, dens=np.clip(j * 1.0, 0, 1) * sm(.3, 1.1, noise(1, 2, 20)))


def grass():                                                # 8,64 m
    big, mid = noise(1.5, 2, 24), noise(1.2, 5, 90)
    im = col((52, 58, 30), 1 + .10 * mid).astype(np.float32)
    P = [((58, 74, 32), (64, 82, 36), (74, 84, 40)), ((74, 96, 42), (84, 104, 46), (92, 104, 54)), ((94, 118, 52), (104, 126, 58), (116, 126, 66)), ((122, 142, 72), (134, 150, 80), (150, 148, 92))]
    d = np.clip(.75 + .22 * mid, .2, 1)
    strokes(im, 60000, (9, 20), P[0], 2, dens=d); strokes(im, 70000, (8, 20), P[1], 1, dens=d); strokes(im, 52000, (7, 18), P[2], 1, dens=np.clip(.6 + .3 * mid + .15 * big, 0, 1))
    strokes(im, 15000, (6, 15), P[3], 1, dens=np.clip(.45 + .3 * mid, 0, 1))
    strokes(im, 9000, (7, 18), ((164, 150, 96), (150, 134, 84), (138, 122, 72)), 1, dens=np.clip(.25 - .3 * big, 0, 1))
    for _ in range(260):                                   # koniczyna i drobne kwiatki
        x, y = rng.uniform(4, N - 4, 2)
        if big[int(y), int(x)] > .5:
            for k in range(3):
                cv2.circle(im, (int(x + 3 * math.cos(k * 2.1)), int(y + 3 * math.sin(k * 2.1))), 2, (92, 124, 60), -1, cv2.LINE_AA)
    for _ in range(46):
        x, y = rng.uniform(4, N - 4, 2); cv2.circle(im, (int(x), int(y)), 2, ((214, 188, 60), (226, 224, 206))[rng.integers(0, 2)], -1, cv2.LINE_AA)
    return im * (1 + .07 * big + .05 * mid)[..., None]


def forest():                                               # 8,64 m, sciolka
    gr, mid = noise(.6, 6, 300), noise(1.2, 3, 60)
    im = (col((70, 54, 36), 1 + .16 * gr + .10 * mid)).astype(np.float32)
    im = mix(im, col((62, 74, 32), 1 + .22 * gr), sm(.2, 1.2, noise(1.3, 2, 40)) * .85).astype(np.float32)   # mech
    strokes(im, 90000, (5, 13), ((104, 76, 46), (124, 92, 56), (84, 60, 38), (138, 108, 70)), 1)
    for _ in range(5200):                                  # opadle liscie
        c = ((132, 92, 44), (112, 76, 40), (150, 116, 60), (96, 70, 42), (120, 112, 56))[rng.integers(0, 5)]
        x, y = rng.uniform(6, N - 6, 2); a = rng.uniform(0, 360); s = rng.uniform(2.2, 4.6)
        cv2.ellipse(im, (int(x) + 1, int(y) + 1), (int(s), max(1, int(s * .55))), a, 0, 360, (34, 27, 18), -1, cv2.LINE_AA)
        cv2.ellipse(im, (int(x), int(y)), (int(s), max(1, int(s * .55))), a, 0, 360, tuple(float(q * rng.uniform(.8, 1.15)) for q in c), -1, cv2.LINE_AA)
    strokes(im, 170, (26, 90), ((58, 44, 32), (88, 72, 56)), (1, 3), bend=.5)
    strokes(im, 7000, (6, 15), ((78, 98, 44), (92, 112, 52)), 1, dens=sm(.5, 1.4, noise(1.2, 2, 30, 4)))
    return im


def ploughed():                                             # 8,64 m, skiby co 36 cm wzdluz x
    w = 5 * g(noise(1.0, 3, 40), 2); f = ((Y + w) * 24 / N) % 1
    clod = noise(.75, 10, 260); H = 9 * np.sin(f * 2 * np.pi) + 4.2 * clod
    m = light(g(H, .7), .42) * (1 + .10 * clod + .05 * noise(1.5, 2, 20)) * (.86 + .14 * np.sin(f * 2 * np.pi))
    im = np.stack([102 * m, 80 * m, 58 * m], 2).astype(np.float32)
    return strokes(im, 2600, (5, 15), ((158, 138, 96), (138, 116, 78)), 1)


def rows(im, n, k, length, pal, jit, spread, dens=None):
    def pos(q):
        r = rng.integers(0, k, q); return np.stack([rng.uniform(0, N, q), ((r + .5) * N / k + rng.normal(0, jit, q)) % N], 1)
    return strokes(im, n, length, pal, 1, ang=0, spread=spread, dens=dens, pos=pos)


def crop():                                                 # 8,64 m, oziminy w rzedach co 18 cm
    cl = noise(.7, 10, 280); im = (np.stack([98 + 0 * X, 78 + 0 * X, 54 + 0 * X], 2) * (light(3 * cl, .4) * (1 + .1 * cl))[..., None]).astype(np.float32)
    d = np.clip(.85 + .2 * noise(1.2, 2, 30), .3, 1)
    rows(im, 62000, 48, (8, 17), ((62, 86, 34), (72, 98, 40), (82, 108, 46)), 2.6, 1.2, d)
    rows(im, 44000, 48, (7, 15), ((96, 126, 54), (110, 138, 62), (126, 146, 74)), 2.2, 1.3, d)
    return im * (1 + .05 * noise(1.5, 2, 20))[..., None]


def stubble():                                              # 8,64 m, rzysko
    cl = noise(.7, 10, 280); im = (np.stack([132 + 0 * X, 110 + 0 * X, 74 + 0 * X], 2) * (light(3 * cl, .35) * (1 + .09 * cl))[..., None]).astype(np.float32)
    strokes(im, 26000, (8, 26), ((172, 148, 98), (190, 166, 112), (154, 128, 82)), 1, ang=0, spread=.8, bend=.15)
    rows(im, 46000, 48, (4, 9), ((206, 182, 124), (188, 162, 104), (220, 198, 142)), 1.8, 1.4)
    strokes(im, 3500, (6, 14), ((104, 118, 54), (122, 130, 66)), 1, dens=sm(.3, 1.4, noise(1.2, 2, 30)))
    return im


def gravel():                                               # 4,32 m, ubita droga gruntowa ze zwirem
    d, d2, i, r = stones(16000, 9); e = d2 - d
    big = r.random(16000)[i] < .30; t = r.normal(1, .15, 16000)[i]; hue = r.uniform(-1, 1, 16000)[i]
    gr = noise(.5, 8, 380); base = 128 * light(1.6 * gr, .4) * (1 + .06 * gr + .08 * noise(1.4, 2, 30))
    c = np.stack([base, base * .87, base * .67], 2)
    st = 146 * t * light(g(np.clip(e / 5, 0, 1) * 3, .6), .5)
    s = np.stack([st * (1 + .05 * hue), st * .96, st * (.88 - .06 * hue)], 2)
    return mix(c, s, big * sm(.6, 1.8, e))


def roof_tile():                                            # 5,12 m; neutralna jasnosc (mnozona przez kolor dachu): 128 = 1,0
    u, v = X / 64, Y / (N / 14); row = np.floor(v).astype(int) % 14; fv = v % 1; fu = u % 1
    i = (u.astype(int) * 37 + row * 61) % 256; t = np.random.default_rng(21).normal(1, .075, 256)[i]
    H = 7 * np.sin(fu * 2 * np.pi) + 2.5 * np.cos(fu * 4 * np.pi)
    m = 126 * t * light(H, .33) * (.80 + .26 * sm(0, .5, fv)) * (1 - .5 * (1 - sm(0, .10, fv))) * (1 + .20 * (sm(.86, .97, fv)))
    m *= (1 + .035 * noise(.3, 20, 400) + .06 * noise(1.4, 2, 30)) * (1 - .35 * joints(u, .0, .035))
    c = np.stack([m, m, m], 2); moss = sm(.9, 2.2, noise(1.0, 3, 70)) * .45
    return mix(c, col((104, 116, 88), .8 + .1 * noise(.4, 10, 300)), moss)


def roof_felt():                                            # 8 m, papa w pasach co 1 m
    fv = (Y / 128) % 1; i = (Y / 128).astype(int); t = np.random.default_rng(22).normal(1, .05, 8)[i]
    gr = noise(.1, 40, 480); m = 124 * t * (1 + .09 * gr + .07 * noise(1.5, 1, 30)) * (1 - .32 * (1 - sm(0, .018, fv))) * (1 + .13 * (sm(.96, .985, fv)))
    pond = sm(.7, 1.0, noise(1.9, 1, 14)); ring = pond * (1 - sm(1.0, 1.25, noise(1.9, 1, 14, 5)))
    m *= 1 - .15 * pond + .03 * ring; m *= 1 - .22 * joints(X / 512 + i * .37, .0, .006)
    return np.stack([m, m, m * .99], 2)


def roof_sheet():                                           # 4 m, blacha trapezowa co 20 cm
    f = (X / (N / 20)) % 1; H = 6 * (sm(.08, .2, f) - sm(.45, .57, f))
    m = 128 * light(H, .55) * (1 + .02 * noise(.3, 20, 400) + .06 * noise(1.6, 2, 24)) * (1 - .2 * joints(Y / 512, .0, .006))
    c = np.stack([m, m, m], 2); rust = sm(1.6, 2.6, noise(1.1, 3, 80)) * .5
    return mix(c, col((150, 104, 74), 1 + .1 * noise(.5, 8)), rust)


def plaster():                                              # 4 m
    gr = noise(.35, 12, 420); m = 128 * light(.45 * gr, .5) * (1 + .05 * noise(1.5, 1, 30)); streak = noise(1.0, 2, 200)
    s = g(np.repeat(streak[:1], N, 0) * 1.0, (0, 1.5)); m *= 1 + .02 * s
    return np.stack([m, m, m * .985], 2)


def cemetery():                                             # 12,8 m, nagrobki 1 x 2,1 m
    im = grass()[:, :, :] * .93; path = 1 - sm(.0, .05, np.abs(((Y / 256) % 1) - .92) - .06)
    gr = gravel(); im = mix(im, cv2.resize(np.tile(gr, (3, 3, 1)).astype(np.float32), (N, N), interpolation=cv2.INTER_AREA), path * .9).astype(np.float32)
    pal = ((92, 92, 96), (60, 58, 60), (138, 132, 124), (108, 82, 74), (78, 86, 84), (156, 152, 144))
    for r in range(4):
        for c in range(8):
            x, y = c * 128 + 24 + rng.integers(-3, 4), r * 256 + 34 + rng.integers(-4, 5); w, h = 78 + rng.integers(-6, 7), 164 + rng.integers(-10, 11)
            k = np.array(pal[rng.integers(0, 6)], float) * rng.uniform(.9, 1.1)
            sh = im[y + 6:y + h + 12, x + 8:x + w + 12]; sh *= .5
            cv2.rectangle(im, (x, y), (x + w, y + h), (k * .85 + 24).tolist(), -1); cv2.rectangle(im, (x + 7, y + 34), (x + w - 7, y + h - 7), k.tolist(), -1)
            cv2.line(im, (x + 7, y + 34), (x + w - 7, y + 34), (k * 1.35 + 12).tolist(), 2); cv2.line(im, (x + 7, y + 34), (x + 7, y + h - 7), (k * 1.25 + 10).tolist(), 2)
            cv2.rectangle(im, (x + 10, y + 6), (x + w - 10, y + 24), (k * 1.2 + 14).tolist(), -1); cv2.rectangle(im, (x + 10, y + 22), (x + w - 10, y + 27), (k * .5).tolist(), -1)
            for _ in range(int(rng.integers(0, 4))):      # znicze i kwiaty
                q = ((206, 60, 44), (226, 176, 60), (222, 214, 206), (190, 80, 120))[rng.integers(0, 4)]
                cx, cy = x + int(rng.integers(16, w - 14)), y + int(rng.integers(44, 74)); cv2.circle(im, (cx + 1, cy + 2), 7, (30, 34, 24), -1, cv2.LINE_AA); cv2.circle(im, (cx, cy), 6, q, -1, cv2.LINE_AA)
    n = .97 + .035 * noise(.4, 10, 400)
    return im * n[..., None]


def utility():                                              # R, G: nachylenie fal; B: spekania asfaltu (17 m)
    h = noise(1.25, 5, 70); dx = np.roll(h, -1, 1) - h; dy = np.roll(h, -1, 0) - h; s = 34 / max(dx.std(), dy.std())
    cr = np.zeros((N, N), np.float32)
    def walk(p, a, n, w):
        for _ in range(n):
            a += rng.normal(0, .42); q = p + np.array([math.cos(a), math.sin(a)]) * rng.uniform(4, 9)
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    cv2.line(cr, tuple(np.round((p + [ox, oy]) * 16).astype(int).tolist()), tuple(np.round((q + [ox, oy]) * 16).astype(int).tolist()), 255., w, cv2.LINE_AA, 4)
            p = q
            if rng.random() < .05 and n > 12: walk(p.copy(), a + rng.choice([-1, 1]) * rng.uniform(.6, 1.3), n // 3, 1)
    for _ in range(13): walk(rng.uniform(0, N, 2), rng.choice([0, math.pi / 2]) + rng.normal(0, .25), int(rng.integers(25, 80)), 1 if rng.random() < .8 else 2)
    return np.stack([128 + dx * s, 128 + dy * s, cr], 2)


# ---------------------------------------------------------------------------------------------- korony drzew
def crown(kind, seed):
    r = np.random.default_rng(seed); S = 1024; R = S * .465; im = np.zeros((S, S, 4), np.float32); L = np.array([-.5, -.42, .76]); L /= np.linalg.norm(L)
    pal = {"klon": ((62, 88, 34), (84, 112, 44), (108, 132, 58)), "lipa": ((70, 92, 36), (92, 116, 46), (122, 140, 64)), "brzoza": ((92, 112, 50), (118, 136, 66), (150, 160, 88)),
           "dab": ((58, 76, 32), (76, 96, 40), (100, 114, 54)), "sosna": ((48, 70, 44), (64, 88, 54), (88, 110, 68)), "swierk": ((34, 58, 40), (48, 74, 50), (70, 98, 66))}[kind]
    pal = np.array(pal, np.float32)
    if kind == "swierk":
        lev = 11
        for k in range(lev):
            rad = R * (1 - k / lev) ** .9 * .98; z = k / lev; nb = int(9 + 5 * (1 - z)); a0 = r.uniform(0, 6.28)
            for b in range(nb):
                a = a0 + 2 * math.pi * b / nb + r.normal(0, .10); ln = rad * r.uniform(.84, 1.03); d = np.array([math.cos(a), math.sin(a)]); s = np.array([-d[1], d[0]])
                lit = .52 + .30 * z + .34 * max(0, d @ L[:2]) * 1.2
                for t in np.arange(.08, 1, .013):
                    p = S / 2 + d * ln * t; w = ln * .30 * (1 - t) ** .75 + 9
                    for sd in (-1, 1):
                        an = r.normal(.62, .28); q = p + (s * sd * math.cos(an) + d * math.sin(an)) * w * r.uniform(.45, 1.2); c = pal[r.integers(0, 3)] * lit * r.uniform(.62, 1.32)
                        cv2.line(im, tuple(np.round(p * 8).astype(int).tolist()), tuple(np.round(q * 8).astype(int).tolist()), (*c.tolist(), 255.), 2, cv2.LINE_AA, 3)
        cv2.circle(im, (S // 2, S // 2), 9, (*(pal[2] * 1.2).tolist(), 255.), -1, cv2.LINE_AA)
    else:
        nc = {"klon": 80, "lipa": 96, "brzoza": 72, "dab": 66, "sosna": 44}[kind]; cl = []
        for k in range(nc):
            q = min(1, math.sqrt((k + .5) / nc) * r.uniform(.93, 1.06)); a = k * 2.39996 + r.normal(0, .22); rad = R * r.uniform(.15, .27) * (1.1 if kind == "dab" else 1); wob = 1 + .10 * math.sin(3 * a + seed) + .06 * math.sin(5 * a + 2 * seed)
            dd = q * (R * .87 * wob - rad); cl.append((dd * math.cos(a), dd * math.sin(a), math.sqrt(max(0, 1 - q * q)) * R * .75 + r.uniform(-.05, .05) * R, rad))
        cl = np.array(cl); n = {"brzoza": 27000, "sosna": 30000}.get(kind, 34000); ci = r.integers(0, nc, n); v = r.normal(size=(n, 3)); v[:, 2] = np.abs(v[:, 2]); v /= np.linalg.norm(v, axis=1)[:, None]
        P = cl[ci, :3] + v * cl[ci, 3:4] * r.uniform(.82, 1.04, (n, 1)); nrm = v * .72 + P / (np.linalg.norm(P, axis=1)[:, None] + 1e-6) * .28
        lam = np.clip(nrm @ L, 0, 1); zr = (P[:, 2] - P[:, 2].min()) / np.ptp(P[:, 2])
        # zacienienie: ile kep wystaje nad lisciem od strony swiatla
        occ = np.zeros(n)
        for c in cl:
            w = c[:3] - P; t = w @ L; dp = np.linalg.norm(w - t[:, None] * L, axis=1); occ += (t > c[3] * .5) * np.clip(1 - dp / c[3], 0, 1)
        lit = (.34 + .62 * lam + .22 * zr) * np.exp(-.42 * np.minimum(occ, 1.9)); tone = r.normal(0, 1, nc)[ci]
        for i in np.argsort(P[:, 2]):
            x, y = P[i, 0] + S / 2, P[i, 1] + S / 2; c = pal[r.integers(0, 3)] * lit[i] * (1 + .07 * tone[i]) * 1.12
            if kind == "sosna":
                for _ in range(3):
                    a = r.uniform(0, 6.28); cv2.line(im, (int(x), int(y)), (int(x + 11 * math.cos(a)), int(y + 11 * math.sin(a))), (*c.tolist(), 255.), 2, cv2.LINE_AA)
            else:
                sz = r.uniform(3.6, 7.0) * (.8 if kind == "brzoza" else 1); cv2.ellipse(im, (int(x), int(y)), (int(sz), int(sz * .62) + 1), r.uniform(0, 360), 0, 360, (*c.tolist(), 255.), -1, cv2.LINE_AA)
    a = im[..., 3:4] / 255; rgb = np.where(a > .01, im[..., :3], 0)
    o = cv2.resize(np.concatenate([rgb, a * 255], 2), (512, 512), interpolation=cv2.INTER_AREA); al = o[..., 3:4] / 255
    rgb = np.where(al > .004, o[..., :3] / np.maximum(al, .004), 0)
    bg = rgb.copy(); m = (al[..., 0] > .5)                 # kolor pod przezroczystymi brzegami, zeby mipmapy nie mialy czarnej obwodki
    ix = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True); bg = np.where(m[..., None], rgb, rgb[ix[0], ix[1]])
    return np.concatenate([bg, o[..., 3:4]], 2)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    fs = [asphalt, slabs, kostka, concrete, grass, forest, ploughed, crop, stubble, gravel, roof_tile, roof_felt, roof_sheet, plaster, cemetery, utility]
    big = np.zeros((8 * N, 2 * N, 3), np.uint8)
    for k, f in enumerate(fs):
        a = np.clip(f(), 0, 255).astype(np.uint8); big[(k // 2) * N:(k // 2 + 1) * N, (k % 2) * N:(k % 2 + 1) * N] = a; print(f.__name__, a.mean((0, 1)).round())
    cv2.imwrite(os.path.join(OUT, "surfaces.webp"), big[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 90])
    at = np.zeros((1024, 2048, 4), np.uint8)
    for k, (kd, sd) in enumerate([("klon", 1), ("lipa", 2), ("dab", 3), ("brzoza", 4), ("sosna", 5), ("swierk", 6), ("sosna", 7), ("swierk", 8)]):
        at[(k // 4) * 512:(k // 4 + 1) * 512, (k % 4) * 512:(k % 4 + 1) * 512] = np.clip(crown(kd, sd), 0, 255)
    cv2.imwrite(os.path.join(OUT, "crowns.webp"), at[:, :, [2, 1, 0, 3]].copy(), [cv2.IMWRITE_WEBP_QUALITY, 92])
