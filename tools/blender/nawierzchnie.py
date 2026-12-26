"""Nawierzchnie i dachy z prawdziwej geometrii: plytki, zdzbla, kamyki, skiby, dachowki. Zapisuje warstwy L<k>.png (1024 px, bez szwow)
i wypuklosc dachow N<k>.png. Skladanie w textures/surfaces.webp i textures/dachy_n.webp: zloz.py.
Teren ma wypieczone slonce z polnocnego zachodu, dachy rownomierne niebo (slonce liczy shader, bo dach moze stac dowolnie obrocony).
python nawierzchnie.py <katalog> [nazwy warstw]"""
import sys, os, math, numpy as np
from wspolne import *
TMP = sys.argv[1]; N = 1024
rng = np.random.default_rng(5)
C = lambda *c: np.array(c, float) / 255


def grid(s, h, col, m, k=0.0):
    """Powierzchnia z mapy wysokosci h (n x n, okresowa) na kwadracie [0,1]^2 przesunietym do srodka."""
    n = h.shape[0]; i = np.arange(n + 1); X, Y = np.meshgrid(i / n - .5, .5 - i / n); H = h[np.ix_(i % n, i % n)]; q = np.stack([X, Y, H + k], 2).reshape(-1, 3)
    c = (np.broadcast_to(col, h.shape + (3,)))[np.ix_(i % n, i % n)].reshape(-1, 3); a = (np.arange(n)[:, None] * (n + 1) + np.arange(n)).ravel(); f = np.stack([a + n + 1, a + n + 2, a + 1, a], 1); mesh(s, 'grunt', q, f, c, m, 1.0, True)


def slabs(rects, h, bev, cols, tilt=0.):
    """Plytki [x0,x1,y0,y1] w 0..1 ze sfazowana krawedzia."""
    v = []; f = []; c = []
    for (x0, x1, y0, y1), hh, co in zip(rects, h, cols):
        o = len(v); t = rng.normal(0, tilt, 2) if tilt else (0, 0); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        for ins, z in ((0, hh - bev), (bev, hh)):
            for x, y in ((x0 + ins, y0 + ins), (x1 - ins, y0 + ins), (x1 - ins, y1 - ins), (x0 + ins, y1 - ins)): v.append((x - .5, y - .5, z + (x - cx) * t[0] + (y - cy) * t[1]))
        for z0 in (0,):
            for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)): v.append((x - .5, y - .5, z0 - .01))
        for i in range(4): j = (i + 1) % 4; f.append((o + i, o + j, o + 4 + j, o + 4 + i)); f.append((o + 8 + i, o + 8 + j, o + j, o + i))
        f.append((o + 4, o + 5, o + 6, o + 7)); c += [co] * 12
    return np.array(v), np.array(f), np.array(c)


def stones(n, r0, r1, pal, dens=None, flat=.6, z=0.):
    """Kamyki: splaszczone, lekko pogniecione kule."""
    a = [(math.sin(p) * math.cos(t), math.sin(p) * math.sin(t), math.cos(p)) for p in (.0, .7, 1.25, 1.75) for t in np.linspace(0, 2 * math.pi, 8)[:-1]]; B = np.array(a); fs = []
    for i in range(3):
        for j in range(7): fs.append((i * 7 + j, (i + 1) * 7 + j, (i + 1) * 7 + (j + 1) % 7, i * 7 + (j + 1) % 7))
    p = rng.random((n, 2)); p = p if dens is None else p[rng.random(n) < dens[(p[:, 1] * dens.shape[0]).astype(int), (p[:, 0] * dens.shape[1]).astype(int)]]; n = len(p); r = r0 + (r1 - r0) * rng.random(n) ** 2.5
    an = rng.uniform(0, 6.28, n); st = rng.uniform(.65, 1, n); q = B[None] * (1 + rng.normal(0, .12, (n, len(B), 1))) * r[:, None, None]; x = q[..., 0]; y = q[..., 1] * st[:, None]
    v = np.stack([x * np.cos(an)[:, None] - y * np.sin(an)[:, None] + p[:, :1] - .5, x * np.sin(an)[:, None] + y * np.cos(an)[:, None] + .5 - p[:, 1:2], q[..., 2] * flat + z], 2).reshape(-1, 3)
    c = np.repeat(np.array(pal)[rng.integers(0, len(pal), n)] * rng.uniform(.8, 1.2, (n, 1)), len(B), 0); return v, (np.array(fs)[None] + np.arange(n)[:, None, None] * len(B)).reshape(-1, 4), c


def blades(n, ln, wd, pal, pos=None, dens=None, up=(.5, 1.1), an=None, z=0., bend=.5):
    """Zdzbla z dwoch odcinkow. ln, wd = zakres dlugosci i szerokosci, up = pochylenie nad ziemia (rad)."""
    p = rng.random((n, 2)) if pos is None else pos
    if dens is not None: p = p[rng.random(len(p)) < dens[(p[:, 1] % 1 * dens.shape[0]).astype(int), (p[:, 0] % 1 * dens.shape[1]).astype(int)]]
    n = len(p); a = rng.uniform(0, 6.283, n) if an is None else an(n); L = rng.uniform(*ln, n); W = rng.uniform(*wd, n); e = rng.uniform(*up, n); d = np.c_[np.cos(a), np.sin(a)]; s = np.c_[-d[:, 1], d[:, 0]] * W[:, None]
    P = np.c_[p[:, 0] - .5, .5 - p[:, 1], np.full(n, z)]; m = P + np.c_[d * (L * np.cos(e) * .5)[:, None], L * np.sin(e) * .6]; e2 = e * (1 - bend); t = m + np.c_[d * (L * np.cos(e2) * .55)[:, None], L * np.sin(e2) * .4]; S = np.c_[s, np.zeros(n)]
    v = np.stack([P - S, P + S, m + S * .8, m - S * .8, t], 1).reshape(-1, 3); b = np.arange(n)[:, None] * 5; f = np.concatenate([b + [0, 1, 2], b + [0, 2, 3], b + [3, 2, 4]]); c = np.repeat(np.array(pal)[rng.integers(0, len(pal), n)] * rng.uniform(.8, 1.2, (n, 1)), 5, 0); return v, f, c


def leaves(n, sz, pal, dens=None, z=(0, .002), asp=.6, tilt=.5):
    p = rng.random((n, 2)); p = p if dens is None else p[rng.random(n) < dens[(p[:, 1] * dens.shape[0]).astype(int), (p[:, 0] * dens.shape[1]).astype(int)]]; n = len(p)
    nr = np.c_[rng.normal(0, tilt, (n, 2)), np.ones(n)]; nr /= np.linalg.norm(nr, axis=1, keepdims=True); v, f = quads(rng, np.c_[p[:, 0] - .5, .5 - p[:, 1], rng.uniform(*z, n)], nr, rng.uniform(*sz, n), asp); return v, f, np.repeat(np.array(pal)[rng.integers(0, len(pal), n)] * rng.uniform(.8, 1.2, (n, 1)), 4, 0)


def add(s, q, m): mesh(s, 'x', *q, m, 1.0)


sm = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
GREEN = [C(84, 108, 44), C(98, 122, 50), C(112, 134, 58), C(72, 96, 40), C(128, 140, 72)]
STRAW = [C(206, 182, 124), C(188, 162, 104), C(220, 198, 142), C(172, 148, 96)]


def trawa(s, k=1., dens=None):
    M = 1 / 8.64; h = noise(512, 1.6, 2, 60, 1); add_c = C(74, 78, 40) * (1 + .12 * h[..., None]); grid(s, h * .02 * M, add_c, mat('ziemia', .95)); g = mat('trawa', .5, .3)
    pat = noise(256, 1.4, 2, 24, 2); d = np.clip(.72 + .22 * pat, .42, 1); add(s, blades(int(330000 * k), (.07 * M, .17 * M), (.0035 * M, .0075 * M), GREEN, dens=d, up=(.35, 1.25)), g)
    add(s, blades(int(26000 * k), (.10 * M, .22 * M), (.004 * M, .008 * M), [C(150, 150, 84), C(168, 160, 100), C(130, 138, 68)], dens=np.clip(.35 - .4 * pat, 0, 1)), g)
    add(s, leaves(int(36000 * k), (.018 * M, .032 * M), [C(78, 112, 52), C(92, 124, 60)], np.clip(noise(256, 1.2, 3, 20, 3) - .8, 0, 1), (.03 * M, .09 * M), .8), g); return M


def kwiaty(s, M): add(s, leaves(110, (.014 * M, .022 * M), [C(236, 206, 60), C(240, 238, 228), C(240, 238, 228)], None, (.12 * M, .15 * M), .95, .15), mat('kwiat', .7))


def L4(s): kwiaty(s, trawa(s)); return dict()


def L1(s):                                          # plyty chodnikowe 50 x 50 cm, 8 m
    M = 1 / 8; h = noise(512, .9, 8, 200, 4); grid(s, h * .003 * M, C(104, 96, 80) * (1 + .15 * h[..., None]), mat('piasek', .95), -.018 * M); R = []; H = []; K = []; g = .0045 * M
    for i in range(16):
        for j in range(16): R.append((i / 16 + g, (i + 1) / 16 - g, j / 16 + g, (j + 1) / 16 - g)); H.append(rng.normal(0, .0035) * M); t = rng.normal(1, .045); K.append(np.array((170, 164, 152)) / 255 * t * (1 + rng.normal(0, .02, 3)))
    add(s, slabs(R, H, .007 * M, K, .012), mat_beton()); mo = np.clip(noise(256, 1.2, 2, 20, 6) - .9, 0, 1); add(s, blades(9000, (.03 * M, .09 * M), (.003 * M, .006 * M), GREEN, joints(9000, 16, .006 * M), mo), mat('trawa', .5, .3)); return dict()


def joints(n, k, w): p = rng.random((n, 2)); e = rng.random(n) < .5; q = np.round(p * k) / k + rng.normal(0, w, (n, 2)); p[e, 0] = q[e, 0]; p[~e, 1] = q[~e, 1]; return p % 1


def mat_beton(sc=90., rough=.85, bump=.0009):
    """Kolor wierzcholkow + plamy i ziarno. Szum 4D po torusie, wiec bez szwow."""
    m = mat('beton', rough); nt = m.node_tree; p = nt.nodes['Principled BSDF']; g = p.inputs['Base Color'].links[0].from_socket; im = bpy.data.images.new('szum', 1024, 1024, float_buffer=True); a = noise(1024, .55, 6, 480, 11) * .55 + noise(1024, 1.5, 2, 60, 12) * .75; q = np.ones((1024, 1024, 4), 'f4'); q[..., :3] = (1 + .085 * a)[..., None]; im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(q[::-1].ravel()); im.update(); im.pack()
    ge = nt.nodes.new('ShaderNodeNewGeometry'); ad = nt.nodes.new('ShaderNodeVectorMath'); ad.inputs[1].default_value = (.5, .5, 0); nt.links.new(ge.outputs['Position'], ad.inputs[0]); t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.links.new(ad.outputs[0], t.inputs[0]); x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; nt.links.new(g, x.inputs[6]); nt.links.new(t.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], p.inputs['Base Color'])
    b = nt.nodes.new('ShaderNodeBump'); b.inputs['Distance'].default_value = bump; nt.links.new(t.outputs[0], b.inputs['Height']); nt.links.new(b.outputs[0], p.inputs['Normal']); return m


def L2(s):                                          # kostka 10 x 20 cm w jodelke, 4 m
    M = 1 / 4; h = noise(512, .8, 8, 200, 7); grid(s, h * .002 * M, C(96, 84, 66) * (1 + .15 * h[..., None]), mat('piasek', .95), -.012 * M); R = []; H = []; K = []; g = .003 * M; pal = [(166, 138, 116), (150, 122, 104), (178, 152, 128), (140, 118, 106), (160, 128, 104)]
    for i in range(-2, 42):
        for j in range(-2, 42):
            k = (i - j) % 4
            if k == 0: r = (i, i + 2, j, j + 1)
            elif k == 2: r = (i, i + 1, j - 1, j + 1)
            else: continue
            if not (0 <= r[0] < 40 and 0 <= r[2] < 40): continue
            R.append((r[0] / 40 + g, r[1] / 40 - g, r[2] / 40 + g, r[3] / 40 - g)); H.append(rng.normal(0, .0022) * M); K.append(np.array(pal[rng.integers(0, 5)]) / 255 * rng.normal(1, .07))
    add(s, slabs(R, H, .006 * M, K, .02), mat_beton(bump=.0012)); add(s, blades(5000, (.02 * M, .05 * M), (.002 * M, .004 * M), GREEN, None, np.clip(noise(256, 1.2, 2, 20, 8) - 1.1, 0, 1) * .4), mat('trawa', .5, .3)); return dict()


def L3(s):                                          # plyty betonowe 2,16 m
    M = 1 / 8.64; h = noise(512, .9, 8, 200, 9); grid(s, h * .004 * M, C(82, 78, 66) * (1 + .15 * h[..., None]), mat('piasek', .95), -.03 * M); R = []; H = []; K = []; g = .009 * M
    for i in range(4):
        for j in range(4): R.append((i / 4 + g, (i + 1) / 4 - g, j / 4 + g, (j + 1) / 4 - g)); H.append(rng.normal(0, .007) * M); K.append(np.array((164, 162, 154)) / 255 * rng.normal(1, .05))
    add(s, slabs(R, H, .012 * M, K, .004), mat_beton(bump=.0008)); add(s, blades(26000, (.04 * M, .14 * M), (.003 * M, .007 * M), GREEN, joints(26000, 4, .012 * M), np.clip(noise(256, 1.0, 2, 30, 10) * .6 + .1, 0, 1)), mat('trawa', .5, .3)); return dict()


def L5(s):                                          # sciolka lesna
    M = 1 / 8.64; h = noise(512, 1.5, 2, 90, 12); grid(s, h * .03 * M, C(74, 60, 42) * (1 + .15 * h[..., None]), mat('ziemia', .95)); g = mat('lisc', .65, .2); pat = noise(256, 1.4, 2, 20, 13)
    add(s, leaves(120000, (.018 * M, .045 * M), [C(120, 88, 54), C(98, 72, 46), C(140, 106, 64), C(86, 66, 46), C(108, 92, 60)], None, (.0, .05 * M), .55, .6), g); add(s, blades(60000, (.04 * M, .09 * M), (.0012 * M, .0025 * M), [C(128, 96, 60), C(104, 78, 50)], up=(0, .3)), g)
    add(s, blades(60000, (.05 * M, .14 * M), (.004 * M, .008 * M), [C(74, 96, 44), C(90, 110, 54), C(62, 84, 40)], dens=np.clip(pat * .5 + .1, 0, 1)), g); add(s, leaves(60000, (.012 * M, .024 * M), [C(88, 112, 48), C(104, 124, 54)], np.clip(noise(256, 1.6, 2, 24, 14) - .7, 0, 1), (.03 * M, .06 * M), .8), g)
    n = 34; p = rng.random((n, 2)); q = np.repeat(p, 160, 0); t = np.tile(np.linspace(0, 1, 160), n); a = np.repeat(rng.uniform(0, 6.28, n), 160) + (np.tile(np.arange(160), n) % 8) * .785; r = t * np.repeat(rng.uniform(.18, .36, n), 160) * M; an = a + np.where(np.tile(np.arange(160) // 8, n) % 2, 1.1, -1.1)      # paprocie
    add(s, blades(0, (.05 * M, .10 * M), (.007 * M, .012 * M), [C(84, 116, 46), C(98, 128, 54)], np.c_[q[:, 0] + np.cos(a) * r, q[:, 1] - np.sin(a) * r], up=(.0, .3), an=lambda k: an, z=.11 * M), g)
    add(s, blades(420, (.25 * M, .8 * M), (.006 * M, .013 * M), [C(92, 78, 62), C(116, 100, 80)], up=(0, .06), z=.045 * M, bend=0), mat('galaz', .9)); return dict()


def L6(s):                                          # orka, skiby co 36 cm
    M = 1 / 8.64; n = 1024; Y = np.arange(n)[:, None] / n * 24; w = noise(n, 1.4, 2, 40, 15) * .06; f = (Y + w) % 1; cl = noise(n, .75, 10, 420, 16); h = (.075 * np.sin(f * 6.283) + .028 * cl * (1 + .3 * np.sin(f * 6.283)) + .02 * noise(n, 1.3, 3, 60, 17)) * M
    grid(s, h, C(116, 90, 66) * (1 + .09 * noise(n, 1.2, 3, 200, 18)[..., None] + .05 * np.sin(f * 6.283)[..., None]), mat('ziemia', .97)); add(s, stones(26000, .012 * M, .06 * M, [C(112, 86, 62), C(124, 98, 72), C(102, 78, 58)], None, .8, .0), mat('gruda', .97))
    add(s, blades(5000, (.05 * M, .16 * M), (.002 * M, .004 * M), STRAW, up=(0, .2), z=.06 * M), mat('sloma', .7)); return dict()


def rzedy(n, k, sg): p = rng.random((n, 2)); p[:, 1] = ((np.floor(p[:, 1] * k) + .5) / k + rng.normal(0, sg, n)) % 1; return p


def L7(s):                                          # oziminy w rzedach co 18 cm
    M = 1 / 8.64; h = noise(512, 1.0, 4, 200, 19); grid(s, h * .012 * M, C(118, 94, 68) * (1 + .1 * h[..., None]), mat('ziemia', .97)); d = np.clip(.8 + .18 * noise(256, 1.4, 2, 20, 20), .2, 1)
    add(s, blades(210000, (.07 * M, .16 * M), (.004 * M, .0075 * M), [C(92, 124, 50), C(108, 140, 58), C(80, 110, 46), C(126, 150, 72)], rzedy(210000, 48, .018 * M), d, (.55, 1.3)), mat('zboze', .5, .3)); return dict()


def L8(s):                                          # rzysko
    M = 1 / 8.64; h = noise(512, 1.0, 4, 200, 21); grid(s, h * .012 * M, C(134, 112, 78) * (1 + .1 * h[..., None]), mat('ziemia', .97)); g = mat('sloma', .55, .15)
    add(s, blades(80000, (.06 * M, .10 * M), (.003 * M, .005 * M), STRAW, rzedy(80000, 48, .012 * M), None, (1.0, 1.5), bend=.1), g); add(s, blades(70000, (.08 * M, .28 * M), (.002 * M, .004 * M), STRAW, up=(0, .18), z=.02 * M, bend=.2), g); add(s, blades(9000, (.05 * M, .1 * M), (.003 * M, .006 * M), GREEN, None, np.clip(noise(256, 1.2, 2, 30, 22) - .4, 0, 1)), mat('trawa', .5, .3)); return dict()


ZWIR = [C(158, 146, 122), C(134, 124, 108), C(176, 164, 142), C(120, 110, 96), C(150, 128, 100)]
def L9(s):                                          # ubity zwir, 4,32 m
    M = 1 / 4.32; h = noise(1024, .9, 3, 380, 23); grid(s, h * .004 * M, C(140, 122, 94) * (1 + .09 * h[..., None]), mat('piasek', .97)); d = np.clip(.55 + .35 * noise(256, 1.3, 2, 20, 24), .1, 1)
    add(s, stones(60000, .004 * M, .02 * M, ZWIR, d, .6, -.002 * M), mat('kamien', .8)); add(s, stones(700, .02 * M, .038 * M, ZWIR, d, .5, -.004 * M), mat('kamien', .8)); return dict()


def L10(s):                                         # dachowka esowka: 16 kolumn, 14 rzedow na 5,12 m; w dol obrazu = w dol polaci
    M = 1 / 5.12; nu, nv = 14, 5; u = np.linspace(0, 1, nu); prof = .030 * np.sin(u * 2 * math.pi) + .010 * np.cos(u * 4 * math.pi); v = []; f = []; c = []; st = 1 / 14
    for r in range(-1, 15):
        for q in range(-1, 17):
            o = len(v); jx, jy, jz = rng.normal(0, .0015 * M), rng.normal(0, .003 * M), rng.normal(0, .002 * M); t = np.random.default_rng((q % 16) * 97 + (r % 14)).normal(1, .085); co = np.array((.52, .52, .52)) * t
            for j in range(nv):
                w = j / (nv - 1); y = .5 - (r + w * 1.16) * st + jy; z = .034 * w * 1.16 + (-.006 * max(0, w - .8) / .2)
                for i in range(nu): v.append(((q + u[i] * 1.03) / 16 - .5 + jx, y, (prof[i] + z) * M + jz)); c.append(co * (.92 + .1 * w))
            for i in range(nu): v.append((v[o + (nv - 1) * nu + i][0], v[o + (nv - 1) * nu + i][1] + .001 * M, v[o + (nv - 1) * nu + i][2] - .022 * M)); c.append(co * .8)
            for j in range(nv):
                for i in range(nu - 1): a = o + j * nu + i; f.append((a + nu, a + nu + 1, a + 1, a))
    m = mat_beton(rough=.7, bump=.0007); mesh(s, 'dach', v, f, c, m, 0, True); add(s, leaves(9000, (.008 * M, .02 * M), [C(112, 124, 88), C(124, 132, 100)], np.clip(noise(256, 1.1, 3, 40, 25) - 1.2, 0, 1) * .6, (.03 * M, .05 * M), .9, .3), mat('mech', .95)); return dict(roof=True)


def L11(s):                                         # papa: pasy co 1 m na zaklad, 8 m
    M = 1 / 8; R = []; K = []; v = []; f = []; c = []
    n = 1024; Y = np.arange(n)[:, None] / n; fv = (Y * 8) % 1; i = (Y * 8).astype(int); t = np.random.default_rng(22).normal(1, .02, 8)[i]; X = np.arange(n)[None] / n; pol = ((X * 2 + i * .37) % 1); h = .012 * (1 - fv) + .004 * noise(n, 1.5, 2, 40, 26) + .0012 * noise(n, .2, 60, 500, 27) - .006 * np.exp(-((pol - .5) * 512 / 3) ** 2)
    pond = sm(.6, 1.1, noise(n, 1.9, 1, 14, 28)); grid(s, h * M * 1.6, (np.array((.49, .49, .487)) * (t * (1 + .06 * noise(n, .2, 40, 480, 29) + .05 * noise(n, 1.5, 1, 30, 30)) * (1 - .05 * pond) * (1 - .10 * np.exp(-((fv - .02) / .02) ** 2)))[..., None]), mat('papa', .9)); return dict(roof=True)


def L12(s):                                         # blacha trapezowa co 20 cm, 4 m
    M = 1 / 4; n = 1024; X = np.arange(n)[None] / n; Y = np.arange(n)[:, None] / n; fr = (X * 20) % 1; h = np.broadcast_to(.032 * (sm(.08, .20, fr) - sm(.45, .57, fr)), (n, n)) + .010 * (Y * 2 % 1) + .0008 * noise(n, 1.6, 2, 30, 31)
    ru = sm(1.7, 2.7, noise(n, 1.1, 3, 80, 32)) * .5; c = np.array((.5, .5, .5)) * (1 + .02 * noise(n, .3, 20, 400, 33) + .05 * noise(n, 1.6, 2, 24, 34))[..., None]; c = c * (1 - ru[..., None]) + C(150, 104, 74) * ru[..., None]; grid(s, h * M, c, mat('blacha', .45)); return dict(roof=True)


def L14(s):                                         # cmentarz, 12,8 m: 8 x 4 groby
    M = trawa(s, .8) * 8.64 / 12.8; h = noise(256, 1, 4, 100, 40); p = blades; R = []; H = []; K = []; pal = ((92, 92, 96), (60, 58, 60), (138, 132, 124), (108, 82, 74), (78, 86, 84), (156, 152, 144)); kw = []
    for r in range(4): R.append((0, 1, 1 - (r + .92) / 4 - .017, 1 - (r + .92) / 4 + .017)); H.append(.05 * M); K.append(np.array(C(150, 138, 116)))
    v, f, c = slabs(R, H, .004 * M, K); add(s, (v, f, c), mat_beton()); add(s, stones(22000, .008 * M, .03 * M, ZWIR, np.repeat((np.abs((np.arange(256) / 64) % 1 - .92) < .066).astype(float)[:, None], 256, 1), .6, .05 * M), mat('kamien', .8)); R = []; H = []; K = []
    for r in range(4):
        for q in range(8):
            x = (q + .5) / 8 + rng.normal(0, .003); y1 = 1 - (r + .13) / 4; w = .036 * rng.uniform(.9, 1.08); l = .155 * rng.uniform(.92, 1.05); k = np.array(pal[rng.integers(0, 6)]) / 255 * rng.uniform(.95, 1.2)
            R += [(x - w, x + w, y1 - l, y1), (x - w * .84, x + w * .84, y1 - l * .97, y1 - l * .17), (x - w * .8, x + w * .8, y1 - l * .11, y1 - l * .03)]; H += [.16 * M, .30 * M, .95 * M]; K += [k * .8 + .06, k, k * 1.12 + .04]
            for _ in range(int(rng.integers(1, 6))): kw.append((x + rng.uniform(-.7, .7) * w, y1 - l * rng.uniform(.2, .5), rng.integers(0, 4)))
    add(s, slabs(R, H, .008 * M, K), mat('granit', .18, 0, .6)); P = np.repeat(np.array(kw)[:, :2], 26, 0) + rng.normal(0, .06 * M, (len(kw) * 26, 2)); cc = np.array([(206, 60, 44), (226, 176, 60), (222, 214, 206), (190, 80, 120)])[np.repeat(np.array(kw)[:, 2].astype(int), 26)] / 255; n = len(P)
    q, f = quads(rng, np.c_[P - .5, rng.uniform(.33, .46, n) * M], np.c_[rng.normal(0, .5, (n, 2)), np.ones(n)], .032 * M, .9); add(s, (q, f, np.repeat(cc, 4, 0)), mat('kwiat', .6)); return dict()


for k in ([int(a) for a in sys.argv[2:]] or [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14]):
    rng = np.random.default_rng(100 + k); s = start(N, N, 1.0, 40); o = globals()[f'L{k}'](s); roof = o.get('roof')
    if roof: light(s, 0, 1.0, (1, 1, 1)); bpy.context.view_layer.use_pass_normal = True
    else: light(s, 4.4, .62, (.78, .86, 1.0), 3)
    if roof:                                        # drugi przebieg: normalna jako kolor
        render(s, os.path.join(TMP, f'L{k}.png')); s.world.node_tree.nodes['Background'].inputs[1].default_value = 0; m = bpy.data.materials.new('n'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); e = nt.nodes.new('ShaderNodeEmission'); g = nt.nodes.new('ShaderNodeNewGeometry'); a = nt.nodes.new('ShaderNodeVectorMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = a.inputs[2].default_value = (.5, .5, .5)
        ot = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(g.outputs['Normal'], a.inputs[0]); nt.links.new(a.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], ot.inputs[0]); s.view_layers[0].material_override = m; s.view_settings.view_transform = 'Raw'; s.cycles.samples = 16; s.cycles.use_denoising = False; render(s, os.path.join(TMP, f'N{k}.png'))
    else: render(s, os.path.join(TMP, f'L{k}.png'))
    print('warstwa', k, flush=True)
