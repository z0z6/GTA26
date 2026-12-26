"""Korony drzew do textures/crowns.webp: 8 gatunkow x 3 pietra wysokosci (cala korona, gora, sam czubek).
python drzewa.py <katalog roboczy> <plik wyjsciowy>"""
import sys, os, math, numpy as np, cv2
from scipy import ndimage as ndi
from wspolne import *

TMP, OUT = sys.argv[1], sys.argv[2]; PX = 384
PAL = {'klon': ((78, 108, 40), (100, 130, 52), (128, 152, 70)), 'lipa': ((86, 112, 44), (110, 136, 56), (142, 160, 76)), 'dab': ((72, 94, 38), (92, 114, 48), (118, 132, 64)),
       'brzoza': ((108, 130, 60), (134, 152, 78), (166, 176, 104)), 'sosna': ((62, 88, 58), (80, 108, 68), (106, 130, 84)), 'swierk': ((52, 74, 44), (68, 92, 54), (92, 116, 70))}


def lisciaste(kind, r):
    n = {'klon': 46, 'lipa': 58, 'dab': 38, 'brzoza': 50}[kind]; sd = r.uniform(0, 6)
    cl = []
    for i in range(n):
        q = math.sqrt((i + .5) / n); a = i * 2.39996 + r.normal(0, .25); wob = 1 + .11 * math.sin(3 * a + sd) + .07 * math.sin(5 * a + 2 * sd); rad = r.uniform(.055, .125) * (1.2 if kind == 'dab' else 1)
        d = q * (.485 * wob - rad); cl.append((d * math.cos(a), d * math.sin(a), .52 + .62 * math.sqrt(max(0, 1 - q * q)) + r.uniform(-.14, .12), rad))
    cl = np.array(cl); K = {'brzoza': 42000}.get(kind, 46000); w = cl[:, 3] ** 2; i = r.choice(n, K, p=w / w.sum())
    d = r.normal(size=(K, 3)); d[:, 2] = np.where(d[:, 2] < -.4, -d[:, 2], d[:, 2]); d /= np.linalg.norm(d, axis=1, keepdims=True)
    c = cl[i, :3] + d * (cl[i, 3] * r.uniform(.6, 1.08, K))[:, None] * np.array([1, 1, .8]); nr = d + r.normal(0, .5, (K, 3)); nr[:, 2] += .35
    sz = r.uniform(.0062, .0115, K) * {'brzoza': .8, 'klon': 1.15}.get(kind, 1); v, f = quads(r, c, nr, sz, .62)
    tone = r.normal(1, .07, n)[i] * r.uniform(.84, 1.16, K); return v, f, c[:, 2], tone


def iglaste(kind, r):
    if kind == 'sosna':
        n = 26; q = np.sqrt((np.arange(n) + .5) / n); a = np.arange(n) * 2.39996 + r.normal(0, .3, n); rad = r.uniform(.09, .16, n); d = q * (.47 - rad)
        cl = np.c_[d * np.cos(a), d * np.sin(a), .75 + .5 * np.sqrt(1 - q * q) + r.uniform(-.08, .08, n)]; K = 60000; i = r.integers(0, n, K); e = r.normal(size=(K, 3)); e[:, 2] = np.abs(e[:, 2]) * .8; e /= np.linalg.norm(e, axis=1, keepdims=True)
        c = cl[i] + e * (rad[i] * r.uniform(.45, 1.05, K))[:, None] * np.array([1, 1, .6]); al = e + r.normal(0, .45, (K, 3)); nr = np.cross(al, r.normal(size=(K, 3))); v, f = quads(r, c, nr, r.uniform(.012, .02, K), .16, al)
        return v, f, c[:, 2], r.normal(1, .06, n)[i] * r.uniform(.8, 1.22, K)
    L = 15; vs = []; K = 84000; lay = (r.random(K) ** 1.45 * L).astype(int); z0 = lay / L; nb = 8 + (lay * 5) % 4; b = r.integers(0, 99, K) % nb
    sd = r.uniform(0, 50); ha = lambda x: ((np.sin((x + sd) * 127.1) * 43758.5) % 1); key = lay * 31 + b; an = b / nb * 2 * math.pi + lay * .83 + sd + (ha(key) - .5) * .5; ln = (.475 * (1 - z0) ** .9 + .03) * (.70 + .32 * ha(key + 7.)); t = r.random(K) ** .75
    side = r.choice((-1, 1), K); w = .30 * ln * (1 - t) ** .8 + .012; off = side * r.random(K) * w; x = t * ln + np.abs(off) * .55; c = np.c_[np.cos(an) * x - np.sin(an) * off, np.sin(an) * x + np.cos(an) * off, .3 + z0 * 1.15 - x * .42 + r.normal(0, .008, K)]
    al = np.c_[np.cos(an + side * .75), np.sin(an + side * .75), np.full(K, -.35)] + r.normal(0, .18, (K, 3)); nr = np.c_[r.normal(0, .45, (K, 2)), np.ones(K)]; v, f = quads(r, c, nr, r.uniform(.008, .016, K), .2, al)
    return v, f, c[:, 2], r.uniform(.78, 1.22, K) * (.85 + .4 * t)


at = np.zeros((3 * PX, 8 * PX, 4), np.uint8)
for k, (kind, seed) in enumerate((('klon', 1), ('lipa', 2), ('dab', 3), ('brzoza', 4), ('sosna', 5), ('swierk', 6), ('sosna', 7), ('swierk', 8))):
    r = np.random.default_rng(seed); v, f, z, tone = (lisciaste if k < 4 else iglaste)(kind, r); K = len(z)
    pal = np.array(PAL[kind], float)[r.integers(0, 3, K)] / 255 * tone[:, None]; pal[:, 0] *= r.uniform(.9, 1.12, K); col = np.repeat(pal, 4, 0)
    s = start(PX, PX, 1.06, 96, True); light(s, 5.2, .5, (.74, .82, 1.0)); m = mat('lisc', .5, .32 if k < 4 else .12, .4)
    lo, hi = np.quantile(z, (.5, .8)); band = np.digitize(z, (lo, hi)); obs = []
    for j in range(3):
        g = np.flatnonzero(band == j); vi = (g[:, None] * 4 + np.arange(4)).ravel(); obs.append(mesh(s, f'p{j}', v[vi], np.arange(len(vi)).reshape(-1, 4), col[vi], m)[0])
    bark = mat('kora', .95); a = np.linspace(0, 2 * math.pi, 9)[:-1]; tv = np.r_[np.c_[np.cos(a) * .03, np.sin(a) * .03, a * 0], np.c_[np.cos(a) * .012, np.sin(a) * .012, a * 0 + .95]]
    mesh(s, 'pien', tv, [[i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i] for i in range(8)], np.tile((.33, .27, .21), (16, 1)), bark)
    for j in range(3):
        for i, o in enumerate(obs): o.visible_camera = i >= j        # nizsze pietra dalej rzucaja swiatlo, tylko ich nie widac
        bpy.data.objects['pien'].visible_camera = j == 0
        p = os.path.join(TMP, f'd{k}_{j}.png'); render(s, p); im = cv2.imread(p, -1); al = im[..., 3]
        ix = ndi.distance_transform_edt(al < 100, return_distances=False, return_indices=True); im[..., :3] = im[ix[0], ix[1], :3]; im[..., 3] = al       # kolor pod przezroczystoscia: bez ciemnych obwodek
        at[j * PX:(j + 1) * PX, k * PX:(k + 1) * PX] = im
    print(kind, at[:PX, k * PX:(k + 1) * PX][at[:PX, k * PX:(k + 1) * PX, 3] > 200][:, 2::-1].mean(0).round(), flush=True)
cv2.imwrite(OUT, at, [cv2.IMWRITE_WEBP_QUALITY, 93])
