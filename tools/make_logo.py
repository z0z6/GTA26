#!/usr/bin/env python3
"""Logo Szarej Strefy: oryginalny rysunek wektorowy (SVG). Motyw: kwiat maku polnego w stylu portretow postaci (gruby tusz, dwa tony,
promienie, raster) i tablica z nazwa gry. Uzycie: python3 tools/make_logo.py . katalog_wyjsciowy"""
import json, math, os, random, subprocess, sys
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
REPO, OUT = sys.argv[1], sys.argv[2]
INK, RED, RED2, RED3, CREAM, YEL, GREEN = "#14100f", "#c3202b", "#a01622", "#7c0f1a", "#f5ecd7", "#ffc20e", "#0b6b43"
F = TTFont(os.path.join(REPO, "fonts/Anton-Regular.ttf")); GS = F.getGlyphSet(); CM = F.getBestCmap(); UPM = F["head"].unitsPerEm

def text(s, x, y, size, track=0, anchor="middle", skew=0.0):
    k = size / UPM; adv = [GS[CM[ord(c)]].width * k + track for c in s]; w = sum(adv) - track
    px = x - (w / 2 if anchor == "middle" else 0); d = []
    for c, a in zip(s, adv):
        p = SVGPathPen(GS); GS[CM[ord(c)]].draw(TransformPen(p, (k, 0, skew * k, -k, px, y))); d.append(p.getCommands()); px += a
    return " ".join(d), w

def halftone(idn, col, step, r0, r1, x0, y0, x1, y1, fn):
    o = []; j = 0; y = y0
    while y < y1:
        x = x0 + (step / 2 if j % 2 else 0)
        while x < x1:
            r = r0 + (r1 - r0) * max(0, min(1, fn(x, y)))
            if r > .8: o.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r:.1f}"/>')
            x += step
        y += step * .866; j += 1
    return f'<g fill="{col}">' + "".join(o) + "</g>"

# ---- mak polny (rysunek wlasny)
CX, CY = 800, 560
PET, PET_D, PET_L, PET_X = "#e2322a", "#ab1a20", "#ff6e4e", "#7a1018"
LEAF, LEAF_D = "#5f9a3c", "#3d6d2a"

def smooth(p, closed=True):
    """Gladka krzywa przez punkty (Catmull-Rom -> Bezier)."""
    n = len(p); g = (lambda i: p[i % n]) if closed else (lambda i: p[max(0, min(n - 1, i))]); d = f"M{p[0][0]:.1f},{p[0][1]:.1f}"
    for i in range(n if closed else n - 1):
        a, b, c, e = g(i - 1), g(i), g(i + 1), g(i + 2)
        d += f" C{b[0] + (c[0] - a[0]) / 6:.1f},{b[1] + (c[1] - a[1]) / 6:.1f} {c[0] - (e[0] - b[0]) / 6:.1f},{c[1] - (e[1] - b[1]) / 6:.1f} {c[0]:.1f},{c[1]:.1f}"
    return d + (" Z" if closed else "")

def petal(idn, mid, half, R, seed, squash=.90, wd=13, blotch=True):
    """Platek: szeroki wachlarz z pofalowanym brzegiem. mid = kierunek w stopniach (0 w prawo, 90 w dol)."""
    r = random.Random(seed); ph = r.uniform(0, 6.3); f = lambda a, q: (CX + q * math.cos(a), CY + q * math.sin(a) * squash)
    A = lambda u: math.radians(mid + half * u); rim = lambda u: R * (1 - .20 * abs(u) ** 3.2) * (1 + .030 * math.sin(u * 7.5 + ph) + .016 * math.sin(u * 17 + ph * 2))
    us = [-1 + 2 * i / 22 for i in range(23)]; edge = [f(A(u), rim(u)) for u in us]
    d = smooth([f(A(-.35), 26)] + [f(A(-.93), R * .42), f(A(-1.02), R * .66)] + edge + [f(A(1.02), R * .66), f(A(.93), R * .42)] + [f(A(.35), 26)])
    lum = lambda u: math.cos(A(u) - math.radians(222))          # swiatlo z lewej gory
    side = 1 if lum(.8) < lum(-.8) else -1
    sh = smooth([f(A(side * .10), 40), f(A(side * .30), R * .45), f(A(side * .22), R * .72), f(A(side * .46), R * .86), f(A(side * .52), R * 1.15), f(A(side * 1.4), R * 1.25), f(A(side * 1.5), R * .5)])
    hi = smooth([f(A(-side * u), R * q) for u, q in ((.80, .60), (.84, .80), (.62, .925), (.30, .955), (.52, .87), (.70, .74))])
    o = f'<clipPath id="{idn}"><path d="{d}"/></clipPath><path d="{d}" fill="{PET}" stroke="{INK}" stroke-width="{wd}" stroke-linejoin="round"/><g clip-path="url(#{idn})"><path d="{sh}" fill="{PET_D}"/><path d="{hi}" fill="{PET_L}"/>'
    for i in range(9):                                          # faldki od nasady i od brzegu
        u = -.84 + 1.68 * i / 8 + r.uniform(-.05, .05); a = r.uniform(.36, .44); b = r.uniform(.60, .80)
        o += f'<path d="{smooth([f(A(u), R * a), f(A(u * 1.03 + .02), R * (a + b) / 2), f(A(u * 1.02), R * b)], False)}" fill="none" stroke="{PET_X}" stroke-width="{wd * .42:.1f}" stroke-linecap="round" opacity=".8"/>'
        if i % 2: o += f'<path d="{smooth([f(A(u + .06), R * 1.02), f(A(u + .04), R * .93), f(A(u + .05), R * r.uniform(.82, .88))], False)}" fill="none" stroke="{INK}" stroke-width="{wd * .5:.1f}" stroke-linecap="round"/>'
    c = f(A(0), R * .30)
    o += halftone("p", PET_X, 17, 0, 6.6, c[0] - R * .75, c[1] - R * .75, c[0] + R * .75, c[1] + R * .75, lambda x, y: 1.45 - math.hypot(x - CX, (y - CY) / squash) / (R * .46))
    if blotch:
        o += f'<path d="{smooth([f(A(-.42), 20), f(A(-.60), R * .27), f(A(-.40), R * .43), f(A(-.16), R * .415), f(A(0), R * .435), f(A(.18), R * .415), f(A(.42), R * .43), f(A(.60), R * .27), f(A(.42), 20)])}" fill="#17101a"/>'
        o += f'<path d="{smooth([f(A(-.42), R * .30), f(A(-.30), R * .365), f(A(-.20), R * .345)], False)}" fill="none" stroke="#5a3f66" stroke-width="{wd * .55:.1f}" stroke-linecap="round"/>'
    return o + f'</g><path d="{d}" fill="none" stroke="{INK}" stroke-width="{wd}" stroke-linejoin="round"/>'

def heart(wd=13):
    """Srodek kwiatu: wieniec precikow i makowka z gwiazda znamion."""
    r = random.Random(3); o = ""; f = lambda a, q: (CX + q * math.cos(a), CY + 2 + q * math.sin(a) * .90)
    for ring, n, q0 in ((0, 26, 128), (1, 20, 100)):
        for i in range(n):
            a = 2 * math.pi * (i + ring * .5) / n + r.uniform(-.05, .05); q = q0 + r.uniform(-9, 9); x, y = f(a, q); x0, y0 = f(a + r.uniform(-.1, .1), 40)
            o += f'<path d="M{x0:.0f},{y0:.0f} L{x:.0f},{y:.0f}" stroke="#4b3556" stroke-width="4.5"/><ellipse cx="{x:.1f}" cy="{y:.1f}" rx="12.5" ry="8.5" transform="rotate({math.degrees(a) + 90 + r.uniform(-25, 25):.0f} {x:.1f} {y:.1f})" fill="{"#2c1d35" if ring == 0 else "#3d2a49"}" stroke="{INK}" stroke-width="4"/><circle cx="{x - 3:.1f}" cy="{y - 3:.1f}" r="2.6" fill="#a98bb8"/>'
    pt = [f(2 * math.pi * i / 40, 66 + (4.5 if i % 4 == 0 else -1.5 if i % 4 == 2 else 1)) for i in range(40)]; d = smooth(pt)
    o += f'<clipPath id="cap"><path d="{d}"/></clipPath><path d="{d}" fill="#a9c464" stroke="{INK}" stroke-width="{wd * .9:.1f}"/><g clip-path="url(#cap)"><path d="M{CX + 14},{CY - 80} C{CX + 44},{CY - 20} {CX + 30},{CY + 40} {CX - 30},{CY + 80} L{CX + 90},{CY + 90} L{CX + 90},{CY - 80} Z" fill="#7a9a44"/><path d="M{CX - 50},{CY - 8} C{CX - 46},{CY - 34} {CX - 28},{CY - 48} {CX - 8},{CY - 52}" fill="none" stroke="#d9ea9c" stroke-width="9" stroke-linecap="round"/></g>'
    for i in range(10):
        x, y = f(2 * math.pi * i / 10 - .3, 53); o += f'<path d="M{CX},{CY + 2} L{x:.1f},{y:.1f}" stroke="#2c1d35" stroke-width="10.5" stroke-linecap="round"/>'
    return o + f'<circle cx="{CX}" cy="{CY + 2}" r="11" fill="#2c1d35"/><path d="{d}" fill="none" stroke="{INK}" stroke-width="{wd * .9:.1f}"/>'

def stem(p, w=26, wd=13, hairs=True, seed=1):
    r = random.Random(seed); d = smooth(p, False); o = ""
    if hairs:                                                   # mak polny ma szorstka, owlosiona lodyge
        for (x0, y0), (x1, y1) in zip(p, p[1:]):
            L = math.hypot(x1 - x0, y1 - y0); nx, ny = -(y1 - y0) / L, (x1 - x0) / L
            for i in range(int(L / 20)):
                t = (i + .5) / (L / 20); s = -1 if i % 2 else 1; x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t; h = w * .5 + r.uniform(13, 20)
                o += f'<path d="M{x:.0f},{y:.0f} L{x + nx * s * h:.0f},{y + ny * s * h - 5:.0f}" stroke="{INK}" stroke-width="4.5" stroke-linecap="round"/>'
    return o + f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w + 2 * wd * .8:.0f}" stroke-linecap="round"/><path d="{d}" fill="none" stroke="{LEAF}" stroke-width="{w}" stroke-linecap="round"/><path d="{d}" fill="none" stroke="{LEAF_D}" stroke-width="{w * .36:.0f}" stroke-linecap="round" transform="translate({w * .28:.0f} 0)"/>'

def leaf(x, y, ang, L, seed, wd=13, flip=1):
    """Pierzasto wcinany lisc."""
    r = random.Random(seed); a = math.radians(ang); T = lambda u, v: (x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a)); bend = lambda u: flip * 46 * (u / L) ** 2 * (L / 330)
    top, bot = [], []; n = 5
    for i in range(n):
        u = L * (.14 + .17 * i); h = L * (.27 - .036 * i) * r.uniform(.9, 1.1); q = L * .038
        top += [T(u - L * .055, bend(u) - q), T(u + L * .115, bend(u + L * .11) - h), T(u + L * .075, bend(u) - q * 1.25)]; bot += [T(u - L * .055, bend(u) + q), T(u + L * .115, bend(u + L * .11) + h), T(u + L * .075, bend(u) + q * 1.25)]
    pt = [T(0, 0)] + top + [T(L, bend(L))] + bot[::-1]; d = "M" + " L".join(f"{p:.1f},{q:.1f}" for p, q in pt) + " Z"
    low = [T(0, 0)] + [T(L * k / 8, bend(L * k / 8)) for k in range(1, 9)] + bot[::-1]; dl = "M" + " L".join(f"{p:.1f},{q:.1f}" for p, q in low) + " Z"; mid = smooth([T(L * k / 6, bend(L * k / 6)) for k in range(6)], False)
    return f'<path d="{d}" fill="{LEAF}" stroke="{INK}" stroke-width="{wd}" stroke-linejoin="round"/><path d="{dl}" fill="{LEAF_D}"/><path d="{d}" fill="none" stroke="{INK}" stroke-width="{wd * .8:.0f}" stroke-linejoin="round"/><path d="{mid}" fill="none" stroke="{INK}" stroke-width="{wd * .5:.1f}" stroke-linecap="round"/>'

def bud(x, y, rot, k=1.0, wd=13):
    """Zwieszony pak: zielone, owlosione dzialki, w szparze widac czerwien."""
    r = random.Random(8); o = f'<g transform="translate({x} {y}) rotate({rot}) scale({k})">'
    for i in range(18):
        a = 2 * math.pi * i / 18; o += f'<path d="M{44 * math.cos(a):.0f},{66 + 70 * math.sin(a):.0f} L{(62 + r.uniform(0, 9)) * math.cos(a):.0f},{66 + (90 + r.uniform(0, 9)) * math.sin(a):.0f}" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
    d = "M0,-12 C44,-8 62,44 52,92 C44,130 20,148 0,150 C-20,148 -44,130 -52,92 C-62,44 -44,-8 0,-12 Z"
    return o + f'<path d="{d}" fill="{LEAF}" stroke="{INK}" stroke-width="{wd}"/><path d="M10,-8 C48,0 58,48 49,92 C42,124 20,142 4,146 C28,104 30,40 10,-8 Z" fill="{LEAF_D}"/><path d="M-14,18 C-24,60 -20,108 2,146 C8,110 6,56 -14,18 Z" fill="{PET}" stroke="{INK}" stroke-width="{wd * .6:.0f}" stroke-linejoin="round"/><path d="M-38,40 C-42,58 -42,78 -38,94" fill="none" stroke="#a8d077" stroke-width="8" stroke-linecap="round"/></g>'

def plant(wd=13):
    """Caly kwiat: lodyga, liscie, pak i cztery platki."""
    o = stem([(800, 700), (812, 850), (800, 980), (786, 1240)], 30, wd, seed=2) + stem([(790, 1200), (900, 1010), (1040, 905), (1118, 885), (1150, 925)], 20, wd, seed=5) + bud(1152, 930, -8, .86, wd)
    o += leaf(800, 1010, 206, 330, 4, wd, -1) + leaf(806, 1050, -22, 235, 6, wd, 1)
    o += petal("pb", -90, 74, 372, 11, wd=wd) + petal("pl", 172, 62, 380, 21, wd=wd) + petal("pr", 8, 62, 380, 34, wd=wd) + petal("pf", 90, 66, 338, 47, wd=wd)
    return o + heart(wd)

FR = (412, 118, 776, 1010)                                      # ramka jak przy portretach postaci: x, y, szerokosc, wysokosc
BG, BG2 = "#17706c", "#238a80"

def rays(x, y, R=1300):
    return "".join(f'<path d="M{x},{y} L{x + R * math.cos(t):.0f},{y + R * math.sin(t):.0f} L{x + R * math.cos(t + .16):.0f},{y + R * math.sin(t + .16):.0f} Z" fill="{BG2}"/>' for t in [k * math.pi / 10 + .05 for k in range(20)])

def field(x, y, w, h):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{BG}"/>' + rays(CX, CY) + f'<g opacity=".38">{halftone("f", INK, 23, 0, 9.5, x, y + h * .42, x + w, y + h, lambda a, b: (b - y - h * .45) / (h * .6))}</g>'

def defs():
    x, y, w, h = FR
    return f'<defs><clipPath id="fr"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="34"/></clipPath><clipPath id="low"><path d="M{x},{CY} H{x + w} V{y + h} H{x} Z M0,0 H1700 V{CY} H0 Z M0,{CY} H1700 V{y + h} H0 Z"/></clipPath></defs>'

def badge(wd=13):
    x, y, w, h = FR; b = lambda g, r, c: f'<rect x="{x - g}" y="{y - g}" width="{w + 2 * g}" height="{h + 2 * g}" rx="{r}" fill="{c}"/>'
    return b(34, 62, INK) + b(22, 52, CREAM) + b(9, 40, INK) + f'<g clip-path="url(#fr)">{field(x, y, w, h)}</g><g clip-path="url(#low)"><g transform="translate({CX} 600) scale(1.13) translate({-CX} -600)">{plant(wd)}</g></g>'

def plate():
    rnd = random.Random(4); X0, X1, Y0, Y1 = 62, 1538, 1062, 1356; sk = 26
    pl = lambda g, dx=0, dy=0: f"M{X0-g+sk+dx},{Y0-g+dy} L{X1+g+sk+dx},{Y0-g+dy} L{X1+g-sk+dx},{Y1+g+dy} L{X0-g-sk+dx},{Y1+g+dy} Z"
    t, w = text("SZARA STREFA", 788, 1306, 256, 5, skew=.09)
    cr = []
    for _ in range(15):                                         # pekniecia asfaltu w literach
        x, y = rnd.uniform(130, 1470), rnd.uniform(1090, 1310); a = rnd.uniform(0, 6.3); p = [(x, y)]
        for _ in range(rnd.randint(4, 8)): a += rnd.gauss(0, .7); x += 20 * math.cos(a); y += 20 * math.sin(a); p.append((x, y))
        cr.append("M" + "L".join(f"{a:.0f},{b:.0f}" for a, b in p))
    sub, _ = text("MĄKÓW MAZOWIECKI", 800, 1428, 56, 9)
    return f'''<path d="{pl(16, 14, 18)}" fill="#000" opacity=".35"/><path d="{pl(16)}" fill="{INK}"/><path d="{pl(4)}" fill="{YEL}"/><path d="{pl(-8)}" fill="{INK}"/><path d="{pl(-14)}" fill="#33373d"/>
<clipPath id="pl"><path d="{pl(-14)}"/></clipPath><g clip-path="url(#pl)">{"".join(f'<circle cx="{rnd.uniform(40,1570):.0f}" cy="{rnd.uniform(1060,1360):.0f}" r="{rnd.uniform(1,2.6):.1f}" fill="{rnd.choice(["#4a4f57","#24272b","#5a606a"])}"/>' for _ in range(900))}</g>
<path d="{t}" transform="translate(9 11)" fill="{INK}" stroke="{INK}" stroke-width="20" stroke-linejoin="round"/><path d="{t}" fill="{INK}" stroke="{INK}" stroke-width="15" stroke-linejoin="round"/><path d="{t}" fill="{CREAM}"/>
<clipPath id="tx"><path d="{t}"/></clipPath><g clip-path="url(#tx)"><path d="M0,1222 H1600 V1400 H0 Z" fill="#cfc4ab"/>{halftone("t", "#cfc4ab", 14, .2, 6.6, 60, 1160, 1545, 1226, lambda x, y: (y - 1160) / 62)}<path d="{' '.join(cr)}" fill="none" stroke="#6d675b" stroke-width="4" stroke-linejoin="round"/></g>
<rect x="488" y="1368" width="624" height="84" rx="16" fill="{INK}"/><rect x="496" y="1376" width="608" height="68" rx="11" fill="#fff"/><rect x="502" y="1382" width="596" height="56" rx="8" fill="{GREEN}"/><path d="{text("MĄKÓW MAZOWIECKI", 800, 1431, 46, 7)[0]}" fill="#fff"/>'''

def svg(body, vb="0 0 1600 1600"):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}">{defs()}{body}</svg>'

def horizontal():
    t, w = text("SZARA STREFA", 1330, 760, 420, 9, anchor="start", skew=.09); b, bw = text("MĄKÓW MAZOWIECKI", 0, 0, 74, 12); x = 1330 + w / 2
    return f'''{badge(14)}<path d="{t}" transform="translate(12 15)" fill="{INK}" stroke="{INK}" stroke-width="26" stroke-linejoin="round"/><path d="{t}" fill="{INK}" stroke="{INK}" stroke-width="22" stroke-linejoin="round"/><path d="{t}" fill="{CREAM}"/>
<clipPath id="th"><path d="{t}"/></clipPath><g clip-path="url(#th)"><path d="M1300,615 H3800 V780 H1300 Z" fill="#cfc4ab"/>{halftone("t", "#cfc4ab", 20, .2, 9.6, 1300, 520, 1360 + w + 60, 620, lambda x, y: (y - 520) / 90)}</g>
<rect x="{x-bw/2-46:.0f}" y="836" width="{bw+92:.0f}" height="128" rx="24" fill="{INK}"/><rect x="{x-bw/2-35:.0f}" y="847" width="{bw+70:.0f}" height="106" rx="16" fill="#fff"/><rect x="{x-bw/2-27:.0f}" y="855" width="{bw+54:.0f}" height="90" rx="11" fill="{GREEN}"/><path d="{text("MĄKÓW MAZOWIECKI", x, 932, 74, 12)[0]}" fill="#fff"/>''', w

def icon():
    """Ikona: sam kwiat na promieniach."""
    x, y, s = 330, 90, 940; r = 180
    return f'<clipPath id="ic"><rect x="{x}" y="{y}" width="{s}" height="{s}" rx="{r}"/></clipPath><g clip-path="url(#ic)">{field(x, y, s, s)}{plant(17)}</g><rect x="{x + 13}" y="{y + 13}" width="{s - 26}" height="{s - 26}" rx="{r - 13}" fill="none" stroke="{INK}" stroke-width="26"/>'

os.makedirs(OUT, exist_ok=True)
open(f"{OUT}/logo.svg", "w").write(svg(badge() + plate(), "20 74 1560 1406"))
open(f"{OUT}/ikona.svg", "w").write(svg(icon(), "330 90 940 940"))
h, w = horizontal(); open(f"{OUT}/logo_poziome.svg", "w").write(svg(h, f"340 60 {1330 + w + 60 - 340:.0f} 1130"))
