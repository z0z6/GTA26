#!/usr/bin/env python3
"""Logo Szarej Strefy: oryginalny rysunek wektorowy (SVG). Motywy: czerwona tarcza, blondyn z profilu, czarny kapelusz, ulice Mąkowa.
Uzycie: python3 make_logo.py KATALOG_REPO KATALOG_WYJSCIOWY"""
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

def shield(s=1.0, cx=800, cy=760):
    P = [(-470, -560), (-160, -610, 160, -610, 470, -560), (500, -180, 470, 180, 300, 400), (200, 525, 90, 590, 0, 650), (-90, 590, -200, 525, -300, 400), (-470, 180, -500, -180, -470, -560)]
    f = lambda q: " ".join(f"{cx + a * s:.1f},{cy + b * s:.1f}" for a, b in zip(q[::2], q[1::2]))
    return "M" + f(P[0]) + "".join(" C" + f(q) for q in P[1:]) + "Z"

def streets():
    d = json.load(open(os.path.join(REPO, "data/roads.json"))); N = d["nodes"]; out = {0: [], 1: []}; cx, cy, k = 2395, 2385, 1.30
    for w in d["ways"]:
        if not w["d"] or w["k"] > 5: continue
        q = [(800 + (N[2 * i] - cx) * k, 760 + (N[2 * i + 1] - cy) * k) for i in w["i"]]
        if any(280 < x < 1320 and 100 < y < 1450 for x, y in q): out[0 if w["k"] <= 2 else 1].append("M" + "L".join(f"{x:.0f},{y:.0f}" for x, y in q))
    return out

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

# ---- postac (uklad wlasny, patrzy w lewo)
FACE = "M640,560 C628,590 616,612 613,636 C612,652 622,662 618,680 C606,712 574,748 552,782 C544,796 552,806 570,808 C584,810 596,812 598,822 C600,834 586,842 582,852 C579,862 590,868 602,870 C588,876 582,888 588,900 C593,910 604,914 602,926 C599,946 588,962 594,984 C602,1012 640,1030 684,1026 C742,1020 800,996 842,960 L1010,960 L1040,560 Z"
NECK = "M706,1016 C716,1060 712,1100 690,1150 L960,1220 L1010,930 L840,940 Z"
SHADE = "M842,960 C800,996 742,1020 684,1026 C660,1028 636,1022 620,1012 C700,1004 770,970 812,916 C842,876 846,800 842,700 L640,640 C634,610 640,585 648,560 L1040,560 L1010,960 Z"
HAIR = "M812,560 C800,640 818,700 806,752 C846,790 836,850 850,900 C858,948 842,992 866,1040 C896,1090 968,1104 1024,1078 C1000,1072 988,1060 984,1046 C1030,1066 1090,1050 1118,1010 C1092,1014 1076,1006 1066,994 C1104,990 1130,950 1128,906 C1112,920 1098,920 1086,912 C1120,872 1118,790 1098,716 C1086,660 1070,610 1050,560 Z"
HAIR_D = "M846,600 C850,690 846,760 866,830 C880,890 872,960 896,1024 C876,960 900,900 890,830 C880,750 884,680 878,600 Z M930,600 C948,700 930,790 956,870 C972,930 964,990 1004,1046 C984,980 1000,920 984,856 C968,780 978,690 966,600 Z M1020,600 C1046,690 1030,780 1052,850 C1064,900 1060,950 1066,994 C1080,940 1084,900 1074,850 C1062,780 1066,690 1044,600 Z"
HAIR_L = "M824,610 C832,690 830,740 848,800 C844,740 852,680 846,606 Z M900,600 C914,690 906,770 926,850 C920,770 930,690 922,600 Z M990,600 C1010,690 1000,770 1022,850 C1016,770 1024,680 1008,600 Z"
BRIM = "M470,604 C540,540 640,520 760,508 C900,494 1050,500 1168,470 C1186,470 1190,486 1176,500 C1080,590 960,606 840,612 C700,618 580,612 494,634 C470,638 456,622 470,604 Z"
CROWN = "M640,528 C632,440 636,350 676,262 C690,232 726,236 760,254 C810,280 860,262 900,236 C944,208 990,232 1010,280 C1040,356 1052,430 1058,506 C920,560 760,560 640,528 Z"
CROWN_D = "M900,236 C944,208 990,232 1010,280 C1040,356 1052,430 1058,506 C1010,526 950,538 900,542 C960,450 950,330 900,236 Z"
BAND = "M642,470 C780,512 930,498 1053,442 C1056,464 1057,486 1058,506 C920,560 760,560 641,528 C640,508 640,490 642,470 Z"
LENS = "M612,640 C660,628 730,634 776,648 C782,690 768,740 730,752 C690,764 650,752 634,722 C622,700 612,672 612,640 Z"
COAT = "M560,1470 C566,1330 600,1230 672,1150 C700,1118 724,1090 744,1056 L800,1150 L1000,1010 C1030,1070 1080,1110 1150,1150 C1230,1200 1270,1300 1290,1470 Z"
COLLAR = "M744,1050 C700,1090 650,1130 634,1200 L742,1300 L852,1150 C810,1130 770,1100 744,1050 Z"
COLLAR2 = "M1014,980 C1000,1050 930,1120 838,1158 L880,1310 L1130,1180 C1100,1110 1060,1040 1014,980 Z"

def figure(wd=13):
    st = f'stroke="{INK}" stroke-width="{wd}" stroke-linejoin="round"'
    a = [f'<path d="{COAT}" fill="#262a31" {st}/>', f'<path d="{NECK}" fill="#c98658" {st}/>', f'<path d="M700,1040 C780,1020 840,990 880,950 L990,950 L960,1180 L760,1160 Z" fill="#9c5f3c" clip-path="url(#neck)"/>',
         f'<path d="{FACE}" fill="#eebd8e" {st}/>', f'<path d="{SHADE}" fill="#c98658" clip-path="url(#face)"/>',
         '<path d="M560,786 C580,760 604,728 622,700 C632,730 622,776 604,806 C590,800 566,804 560,786 Z" fill="#ffd9b0"/>', '<path d="M604,936 C598,956 600,984 622,998 C640,986 636,946 604,936 Z" fill="#ffd9b0"/>',
         f'<path d="M598,822 C612,826 622,820 626,806" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>', f'<path d="M598,871 C632,874 664,866 690,842" fill="none" stroke="{INK}" stroke-width="10" stroke-linecap="round"/>',
         f'<path d="M690,842 C700,836 704,848 700,860" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>',
         halftone("z", "#8a5236", 13, .3, 3.6, 624, 880, 850, 1020, lambda x, y: (y - 885) / 120 + (x - 700) / 420),
         # zdzblo pszenicy
         f'<path d="{HAIR}" fill="#f0c04a" {st}/>', f'<path d="{HAIR_D}" fill="#b87a22"/>', f'<path d="{HAIR_L}" fill="#ffe08a"/>',
         f'<path d="M770,652 L880,664 L880,690 L772,680 Z" fill="{INK}"/>', f'<path d="{LENS}" fill="url(#lens)" stroke="{INK}" stroke-width="{wd}" stroke-linejoin="round"/>',
         f'<g clip-path="url(#lensc)"><path d="M600,722 h200 v60 h-200 Z" fill="#3a1118"/><path d="M684,722 L700,722 L742,790 L640,790 Z" fill="{INK}"/><path d="M690,730 l4,0 l3,14 l-9,0 Z M686,750 l12,0 l4,18 l-20,0 Z" fill="{YEL}"/><path d="M606,722 v-16 h16 v-10 h12 v16 h18 v-22 l9,-14 l9,14 v32 Z M716,722 v-14 h14 v-12 h20 v10 h14 v16 h20 v10 Z" fill="#3a1118"/><path d="M640,630 L676,630 L640,760 L610,760 Z" fill="#fff" opacity=".34"/></g>',
         f'<path d="{COLLAR2}" fill="#343a43" {st}/>', f'<path d="{COLLAR}" fill="#3d444f" {st}/>', f'<path d="M634,1200 L742,1300 L760,1276 L656,1180 Z M880,1310 L1130,1180 L1118,1152 L872,1278 Z" fill="{YEL}"/>',
         f'<path d="{CROWN}" fill="#2a2c32" {st}/>', f'<path d="{CROWN_D}" fill="{INK}"/>', '<path d="M668,470 C664,400 676,330 702,280 C712,262 728,270 724,290 C704,350 700,410 704,482 Z" fill="#555b66"/>',
         f'<path d="{BAND}" fill="{RED}" stroke="{INK}" stroke-width="8"/>', f'<path d="M900,498 C960,488 1010,466 1053,442 C1056,464 1057,486 1058,506 C1010,526 950,538 900,542 Z" fill="{RED3}"/>',
         f'<path d="{BRIM}" fill="#1f2126" {st}/>', '<path d="M506,594 C570,554 660,540 770,530 C880,520 990,520 1080,506 C960,540 860,546 760,554 C660,562 570,574 506,594 Z" fill="#555b66"/>']
    return "".join(a)

def defs():
    return f'''<defs><clipPath id="sh"><path d="{shield(.90)}"/></clipPath><clipPath id="top"><path d="{shield(.90)} M0,0 H1600 V700 H0 Z"/></clipPath><clipPath id="neck"><path d="{NECK}"/></clipPath><clipPath id="face"><path d="{FACE}"/></clipPath><clipPath id="lensc"><path d="{LENS}"/></clipPath>
<linearGradient id="lens" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a2a6a"/><stop offset=".45" stop-color="#d9435f"/><stop offset=".78" stop-color="#ffb347"/></linearGradient>
<linearGradient id="field" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#dc2f36"/><stop offset="1" stop-color="{RED2}"/></linearGradient></defs>'''

def badge(wd=13):
    s = streets()
    return f'''<path d="{shield(1.045)}" fill="{INK}"/><path d="{shield(1.0)}" fill="{CREAM}"/><path d="{shield(.935)}" fill="{INK}"/><path d="{shield(.90)}" fill="url(#field)"/>
<g clip-path="url(#sh)"><g fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="{' '.join(s[1])}" stroke="{RED3}" stroke-width="5" opacity=".75"/><path d="{' '.join(s[0])}" stroke="{RED3}" stroke-width="15"/><path d="{' '.join(s[0])}" stroke="#ef6a55" stroke-width="3" stroke-dasharray="14 12"/></g>
{halftone("f", RED3, 22, .2, 8.5, 330, 700, 1280, 1420, lambda x, y: (y - 760) / 560)}<g transform="translate(92 74) scale(.90)">{figure(wd)}</g></g>'''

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

def svg(body, vb="0 0 1600 1600", extra=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}">{defs()}{extra}{body}</svg>'
os.makedirs(OUT, exist_ok=True)
def horizontal():
    t, w = text("SZARA STREFA", 1010, 800, 420, 9, anchor="start", skew=.09); b, bw = text("MĄKÓW MAZOWIECKI", 0, 0, 74, 12)
    x = 1010 + w / 2
    return f'''<g transform="translate(-300 60) scale(.92)">{badge(14)}</g><path d="{t}" transform="translate(12 15)" fill="{INK}" stroke="{INK}" stroke-width="26" stroke-linejoin="round"/><path d="{t}" fill="{INK}" stroke="{INK}" stroke-width="22" stroke-linejoin="round"/><path d="{t}" fill="{CREAM}"/>
<clipPath id="th"><path d="{t}"/></clipPath><g clip-path="url(#th)"><path d="M1000,655 H3400 V820 H1000 Z" fill="#cfc4ab"/>{halftone("t", "#cfc4ab", 20, .2, 9.6, 1000, 560, 1040 + w + 60, 660, lambda x, y: (y - 560) / 90)}</g>
<rect x="{x-bw/2-46:.0f}" y="876" width="{bw+92:.0f}" height="128" rx="24" fill="{INK}"/><rect x="{x-bw/2-35:.0f}" y="887" width="{bw+70:.0f}" height="106" rx="16" fill="#fff"/><rect x="{x-bw/2-27:.0f}" y="895" width="{bw+54:.0f}" height="90" rx="11" fill="{GREEN}"/><path d="{text("MĄKÓW MAZOWIECKI", x, 972, 74, 12)[0]}" fill="#fff"/>''', w

def mono(c, light=False):
    """Jeden kolor: pieczatka, haft, znak wodny."""
    m = [FACE, HAIR]
    t, _ = text("SZARA STREFA", 800, 1360, 236, 6, skew=.09)
    r = f'''<mask id="m"><rect width="1600" height="1600" fill="#000"/><path d="{shield(1.0)}" fill="#fff"/><path d="{shield(.94)}" fill="#000"/><path d="{shield(.90)}" fill="#fff"/>
<g clip-path="url(#sh)"><path d="{' '.join(streets()[0])}" fill="none" stroke="#000" stroke-width="8"/><g transform="translate(92 74) scale(.90)" stroke="#000" stroke-width="26" stroke-linejoin="round"><path d="{NECK}" fill="#000"/><path d="{FACE}" fill="#000" stroke-width="8"/><path d="{HAIR}" fill="#000"/>
<path d="M598,871 C632,874 664,866 690,842" fill="none" stroke="#fff" stroke-width="11"/><path d="{HAIR_D}" fill="#fff" stroke="none"/><path d="{CROWN}" fill="#000" stroke="none"/><path d="{CROWN}" fill="#fff" stroke="none" transform="translate(42 20) scale(.95)"/><path d="{BAND}" fill="#000" stroke="none"/><path d="{BRIM}" fill="#fff"/><path d="{LENS}" fill="#fff" stroke="none"/><path d="M640,650 L668,650 L642,730 L628,712 Z" fill="#000" stroke="none"/><path d="M770,652 L880,664 L880,690 L772,680 Z" fill="#fff" stroke="none"/></g></g>
<rect x="0" y="1168" width="1600" height="432" fill="#000"/><path d="{t}" fill="#000" stroke="#000" stroke-width="56" stroke-linejoin="round"/><path d="{t}" fill="#fff"/></mask><rect width="1600" height="1600" fill="{c}" mask="url(#m)"/>'''
    if light:                                        # na ciemne tlo: twarz i wlosy jasne, pole tarczy przezroczyste
        a, b = r.index(f'<path d="{shield(.90)}"'), r.index('<rect x="0" y="1168"')
        r = r[:a] + r[a:b].replace("#fff", "@").replace("#000", "#fff").replace("@", "#000") + r[b:]
    return r

open(f"{OUT}/logo.svg", "w").write(svg(badge() + plate(), "20 90 1560 1390"))
open(f"{OUT}/ikona.svg", "w").write(svg(f'<g transform="translate(-0 0)"><rect x="250" y="90" width="1100" height="1100" rx="210" fill="url(#field)"/><clipPath id="ic"><rect x="250" y="90" width="1100" height="1100" rx="210"/></clipPath><g clip-path="url(#ic)"><g fill="none" stroke="{RED3}" stroke-linecap="round"><path d="{" ".join(streets()[0])}" stroke-width="16"/><path d="{" ".join(streets()[1])}" stroke-width="5" opacity=".7"/></g><g transform="translate(10 -28)">{figure(17)}</g></g><rect x="264" y="104" width="1072" height="1072" rx="198" fill="none" stroke="{INK}" stroke-width="28"/></g>', "250 90 1100 1100"))

h, w = horizontal(); open(f"{OUT}/logo_poziome.svg", "w").write(svg(h, f"-70 90 {1010+w+70+60:.0f} 1390".replace("1390", "1290")))
open(f"{OUT}/logo_mono_czarne.svg", "w").write(svg(mono("#14100f"), "60 110 1480 1320")); open(f"{OUT}/logo_mono_biale.svg", "w").write(svg(mono("#ffffff", True), "60 110 1480 1320"))
