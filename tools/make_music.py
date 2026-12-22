#!/usr/bin/env python3
"""Muzyka gry: wlasne kompozycje renderowane w stereo (numpy + scipy, bez probek), z aranzacja (wstep, zwrotka, refren, przejscie).
Uzycie: python3 tools/make_music.py [nazwa ...]   ->  audio/m_*.ogg"""
import os
import subprocess
import sys
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
R = np.random.default_rng(26)
MAJ, MIN, DOR, MIX, HAR = [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 8, 10], [0, 2, 3, 5, 7, 9, 10], [0, 2, 4, 5, 7, 9, 10], [0, 2, 3, 5, 7, 8, 11]
_sos = {}


def flt(x, fc, kind="low", n=2):
    k = (kind, n, fc if np.isscalar(fc) else tuple(fc))
    if k not in _sos:
        _sos[k] = butter(n, np.minimum(np.array(fc) / (SR / 2), .98), kind, output="sos")
    return sosfilt(_sos[k], x)


def T(d):
    return np.arange(int(SR * d)) / SR


def adsr(n, a, d, s, r):
    a, d, r = (max(1, int(SR * q)) for q in (a, d, r))
    e = np.full(n, float(s)); e[:min(a, n)] = np.linspace(0, 1, a)[:n]
    if n > a:
        m = min(d, n - a); e[a:a + m] = np.linspace(1, s, d)[:m]
    r = min(r, n); e[-r:] *= np.linspace(1, 0, r)
    return e


def saw(f, x, ph=0.0):
    """Pila pasmowo ograniczona (polyBLEP w skrocie: suma harmonicznych)."""
    k = max(1, int(min(28, 13000 / f)))
    return sum(np.sin(2 * np.pi * f * i * x + ph * i) / i for i in range(1, k + 1)) * .6


def note(inst, m, d, v=1.0):
    f = 440 * 2 ** ((m - 69) / 12); rel = {"pad": .5, "ep": .35, "vib": .7, "choir": .5}.get(inst, .12); x = T(d + rel); n = len(x)
    if inst == "sub":
        return np.tanh(1.3 * np.sin(2 * np.pi * f * x) + .25 * np.sin(4 * np.pi * f * x)) * adsr(n, .006, .1, .8, .08)
    if inst == "sbass":
        s = saw(f, x) + .5 * saw(f * 1.004, x, 1); c = flt(s, 420 + 900 * v) + .5 * flt(s, 1900) * np.exp(-x * 14); return np.tanh(1.4 * c) * adsr(n, .004, .12, .7, .06)
    if inst == "ubass":       # kontrabas
        s = sum(np.sin(2 * np.pi * f * k * x * (1 + .0004 * k * k)) * np.exp(-x * (2.2 + 1.9 * k)) / k ** .7 for k in range(1, 8)); s += .12 * flt(R.normal(size=n), (500, 2500), "band") * np.exp(-x * 70); return s * adsr(n, .004, .3, .8, .1)
    if inst in ("gtr", "nyl", "dist"):
        D = SR / f - .5; p = int(D); fr = D - p; b = np.zeros(n); q = R.uniform(-1, 1, p); q = np.convolve(q, np.ones(3) / 3, "same") if inst != "gtr" else q; b[:p] = q - q.mean()
        g = .996 if inst != "nyl" else .990; a = np.zeros(p + 3); a[0] = 1; a[p:p + 3] = [-g * .5 * (1 - fr), -g * .5, -g * .5 * fr]; s = lfilter([1], a, b)      # strojenie ulamkowe
        s = s * adsr(n, .001, .1, .95, .08); return s * .8
    if inst == "acc":         # akordeon: trzy glosy lekko rozstrojone, oddech miecha
        s = sum(np.sign(np.sin(2 * np.pi * f * dt * x + i)) * .4 + saw(f * dt, x, i) * .5 for i, dt in enumerate((1, 1.0065, .9945))); s = flt(s, 3600) + .4 * flt(s, (900, 1800), "band"); return s * adsr(n, .025, .1, .85, .07) * (.92 + .08 * np.sin(2 * np.pi * 5.2 * x)) * .4
    if inst == "clar":
        vb = 1 + .004 * np.sin(2 * np.pi * 5.3 * x) * np.minimum(1, x * 3); ph = 2 * np.pi * np.cumsum(f * vb) / SR; s = sum(np.sin(k * ph) / k ** 1.15 for k in (1, 3, 5, 7, 9)) + .06 * flt(R.normal(size=n), (1500, 5000), "band"); return s * adsr(n, .03, .05, .9, .06) * .7
    if inst in ("lead", "sq"):
        vb = 1 + .005 * np.sin(2 * np.pi * 5.6 * x) * np.clip(x * 4 - .5, 0, 1); ph = np.cumsum(f * vb) / SR
        s = 2 * (ph % 1) - 1 + .8 * (2 * ((ph * 1.006) % 1) - 1) if inst == "lead" else np.sign(np.sin(2 * np.pi * ph)) * .8
        return flt(s, 3800 if inst == "lead" else 2600) * adsr(n, .01, .15, .75, .1) * .5
    if inst == "pluck":
        s = saw(f, x) + saw(f * 1.007, x, 2); return (flt(s, 4500) * np.exp(-x * 9) + flt(s, 900) * np.exp(-x * 5)) * adsr(n, .002, .1, 1, .05) * .7
    if inst == "ep":          # pianino elektryczne (FM)
        s = np.sin(2 * np.pi * f * x + 1.5 * v * np.exp(-x * 6) * np.sin(2 * np.pi * f * x)) + .22 * np.sin(2 * np.pi * f * 14 * x) * np.exp(-x * 26) * v; return s * np.exp(-x * 1.7) * adsr(n, .003, .1, 1, .3) * (1 + .14 * np.sin(2 * np.pi * 4.6 * x)) * .8
    if inst == "vib":
        s = np.sin(2 * np.pi * f * x) + .25 * np.sin(2 * np.pi * f * 4 * x) * np.exp(-x * 9); return s * np.exp(-x * 2.1) * (1 + .22 * np.sin(2 * np.pi * 5 * x)) * adsr(n, .002, .1, 1, .5) * .8
    if inst == "pad":
        s = sum(saw(f * dt, x, i * 2.1) for i, dt in enumerate((.994, 1, 1.006))); return flt(s, 1100) * adsr(n, .35, .3, .85, .5) * .45
    if inst == "brass":
        b = np.minimum(1, x / .06); s = saw(f, x) + .7 * saw(f * 1.004, x, 1); return (flt(s, 900) * (1 - b * .5) + flt(s, 3200) * b * .7) * adsr(n, .025, .12, .8, .08) * .65
    if inst == "choir":
        s = sum(saw(f * dt * (1 + .003 * np.sin(2 * np.pi * (4.5 + i) * x)), x, i) for i, dt in enumerate((.997, 1.004))); return (flt(s, (450, 900), "band") + .6 * flt(s, (1000, 1500), "band")) * adsr(n, .2, .2, .9, .5) * .8
    if inst == "whis":
        vb = 1 + .008 * np.sin(2 * np.pi * 5.8 * x) * np.clip(x * 5, 0, 1); return (np.sin(2 * np.pi * np.cumsum(f * vb) / SR) + .05 * flt(R.normal(size=n), (f * .9, min(f * 1.4, 15000)), "band")) * adsr(n, .05, .05, .95, .08) * .6
    raise KeyError(inst)


def nz(d):
    return R.normal(size=int(SR * d)) * .4


def swp(a, b, d, k):
    x = T(d); return np.sin(2 * np.pi * np.cumsum(b + (a - b) * np.exp(-x * k)) / SR)


DR = {
    "k": lambda: swp(170, 46, .34, 30) * np.exp(-T(.34) * 9) + flt(nz(.34), 3000, "high") * np.exp(-T(.34) * 220) * .4,
    "k8": lambda: np.tanh(1.8 * swp(120, 43, .7, 26) * np.exp(-T(.7) * 4)),
    "kj": lambda: swp(105, 55, .22, 28) * np.exp(-T(.22) * 14) * .7,
    "s": lambda: (flt(nz(.24), (1200, 9000), "band") * np.exp(-T(.24) * 20) * 1.6 + swp(240, 180, .24, 20) * np.exp(-T(.24) * 26) * .7),
    "cl": lambda: sum(np.pad(flt(nz(.2), (900, 4500), "band") * np.exp(-T(.2) * 26), (int(SR * o), 0))[:int(SR * .2)] for o in (0, .011, .023)) * 1.1,
    "rim": lambda: (np.sin(2 * np.pi * 1700 * T(.05)) + np.sin(2 * np.pi * 820 * T(.05))) * np.exp(-T(.05) * 90) * .6,
    "h": lambda: flt(nz(.06), 8000, "high") * np.exp(-T(.06) * 70),
    "o": lambda: flt(nz(.3), 7500, "high") * np.exp(-T(.3) * 13),
    "r": lambda: flt(nz(.7), (5200, 13000), "band") * np.exp(-T(.7) * 6) * .6 + sum(np.sin(2 * np.pi * q * T(.7)) for q in (3150, 4410, 5230)) * np.exp(-T(.7) * 9) * .05,
    "br": lambda: flt(nz(.22), (2200, 9500), "band") * np.sin(np.pi * T(.22) / .22) ** 2 * .7,
    "c": lambda: flt(nz(1.8), 4200, "high") * np.exp(-T(1.8) * 2.4),
    "t1": lambda: swp(210, 120, .3, 14) * np.exp(-T(.3) * 9), "t2": lambda: swp(150, 80, .35, 12) * np.exp(-T(.35) * 8),
    "sh": lambda: flt(nz(.08), 6000, "high") * np.sin(np.pi * T(.08) / .08) * .7,
    "tam": lambda: flt(nz(.16), (6000, 14000), "band") * np.exp(-T(.16) * 22) + sum(np.sin(2 * np.pi * q * T(.16)) for q in (6800, 8350, 9900)) * np.exp(-T(.16) * 26) * .06,
    "wood": lambda: np.sin(2 * np.pi * 950 * T(.07)) * np.exp(-T(.07) * 60),
}


class Song:
    def __init__(self, bpm, bars, key, scale, swing=0.0, rev=1.4):
        self.st = 60 / bpm / 4; self.key, self.sc, self.sw, self.bars = key, scale, swing, bars; self.n = int(SR * self.st * 16 * bars); self.tail = SR * 3
        self.bus = {}; self.kicks = []; self.rev = rev; self.cache = {}; self.dr = {k: f() for k, f in DR.items()}

    def at(self, bar, s):
        return (bar * 16 + s) * self.st + (self.sw * self.st if int(s) % 4 == 2 else self.sw * self.st * .5 if int(s) % 2 == 1 else 0)

    def put(self, bus, y, t, g, pan=0.0):
        b = self.bus.setdefault(bus, np.zeros((self.n + self.tail, 2), np.float32)); i = max(0, int(t * SR)); y = y[:len(b) - i]
        b[i:i + len(y), 0] += y * g * np.cos((pan + 1) * np.pi / 4) * 1.2; b[i:i + len(y), 1] += y * g * np.sin((pan + 1) * np.pi / 4) * 1.2

    def deg(self, d, base=0):
        return self.key + base + self.sc[d % 7] + 12 * (d // 7)

    def play(self, bus, inst, bar, s, m, ln, g=.2, pan=0.0, hum=.006):
        k = (inst, m, round(ln * self.st, 3))
        if k not in self.cache:
            self.cache[k] = note(inst, m, ln * self.st)
        self.put(bus, self.cache[k], self.at(bar, s) + abs(R.normal()) * hum, g * R.uniform(.86, 1.08), pan)

    def line(self, bus, inst, bar, txt, base=0, g=.2, pan=0.0, orn=0.0):
        """Melodia zapisana jako 'stopien:dlugosc ...' (szesnastki), '-' to pauza, '#' podnosi o pol tonu."""
        s = 0.0
        for tok in txt.split():
            d, ln = tok.split(":"); ln = float(ln)
            if d != "-":
                up = d.endswith("#"); m = self.deg(int(d.rstrip("#")), base) + (1 if up else 0)
                if orn and ln >= 3 and R.random() < orn:                # przednutka
                    self.play(bus, inst, bar + int(s // 16), s % 16 - .45, self.deg(int(d.rstrip("#")) + 1, base), .5, g * .7, pan)
                self.play(bus, inst, bar + int(s // 16), s % 16, m, ln * .96, g, pan)
            s += ln

    def chord(self, bus, inst, bar, s, root, ln, g=.1, kind=(0, 2, 4), base=0, spread=.5, strum=0.0):
        for i, q in enumerate(kind):
            k = (inst, self.deg(root + q, base), round(ln * self.st, 3))
            if k not in self.cache:
                self.cache[k] = note(*k)
            self.put(bus, self.cache[k], self.at(bar, s) + i * strum + abs(R.normal()) * .004, g, spread * (i / max(1, len(kind) - 1) * 2 - 1))

    def drums(self, bar, pats, g=1.0):
        for name, pat in pats.items():
            for s, c in enumerate(pat):
                if c != ".":
                    v = {"x": 1.0, "o": .6, "-": .3}[c] * R.uniform(.9, 1.06); t = self.at(bar, s * 16 / len(pat))
                    lvl = {"k": .75, "k8": .7, "kj": .5, "s": .42, "cl": .5, "h": .22, "o": .22, "r": .26, "br": .3, "c": .3, "rim": .3, "sh": .22, "tam": .3, "wood": .25}.get(name, .5)
                    self.put("drum", self.dr[name], t, v * g * lvl, {"h": .25, "o": .3, "r": -.35, "br": .15, "t1": -.4, "t2": .4, "tam": -.3, "sh": .4, "wood": -.4}.get(name, 0))
                    if name in ("k", "k8"):
                        self.kicks.append(t)

    def mix(self, wet, duck=(), drive=1.15, lo=0.0):
        N = self.n + self.tail; x = np.arange(int(SR * self.rev)) / SR; ir = np.stack([flt(R.normal(size=len(x)), 5200) * np.exp(-x * 5.2 / self.rev) for _ in (0, 1)], 1); ir[:int(SR * .012)] = 0; ir /= np.sqrt((ir ** 2).sum(0)) * 1.0
        d = np.ones(N, np.float32)
        for t in self.kicks:
            i = int(t * SR); m = int(SR * .26); q = .35 + .65 * np.linspace(0, 1, m) ** .7; e = min(N, i + m); d[i:e] = np.minimum(d[i:e], q[:e - i])
        out = np.zeros((N, 2)); snd = np.zeros((N, 2))
        for k, b in self.bus.items():
            b = b * d[:, None] if k in duck else b; out += b; snd += b * wet.get(k, .12)
        for c in (0, 1):
            out[:, c] += fftconvolve(snd[:, c], ir[:, c])[:N] * .9
        out[:self.tail] += out[self.n:]; out = out[:self.n]                         # ogon wraca na poczatek: petla bez szwu
        if lo:
            out = np.stack([flt(out[:, c], lo) for c in (0, 1)], 1)
        # mastering: lagodna korekcja pasm do wspolnego wzorca, zeby bas nie zjadal reszty (takze na glosniku telefonu)
        F = np.fft.rfft(out, axis=0); fr = np.fft.rfftfreq(len(out), 1 / SR); P = (np.abs(F) ** 2).sum(1); ed = [35, 120, 400, 1500, 5000, 15000]; want = [-5.5, -5.0, -5.5, -12.0, -17.5]; tot = P.sum()
        g = [np.clip(w - 10 * np.log10(P[(fr >= a) & (fr < b)].sum() / tot + 1e-9), -7, 6) * .8 for w, a, b in zip(want, ed, ed[1:])]
        cen = [np.sqrt(a * b) for a, b in zip(ed, ed[1:])]; cur = np.interp(np.log(np.maximum(fr, 1)), np.log(cen), g); F *= (10 ** (cur / 20) * np.clip(fr / 38, 0, 1) ** 2)[:, None]; out = np.fft.irfft(F, len(out), axis=0)
        out = out - out.mean(0); rms = np.sqrt((out ** 2).mean()); out = np.tanh(out / rms * .17 * drive * 1.25)
        return out / np.abs(out).max() * .89

    def save(self, name, wet, duck=(), q=3, **k):
        y = self.mix(wet, duck, **k); p = os.path.join(OUT, name)
        with wave.open(p + "_t.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", p + "_t.wav", "-c:a", "libvorbis", "-q:a", str(q), p + ".ogg"], check=True); os.remove(p + "_t.wav"); print(name, "%.0f s" % (self.n / SR), os.path.getsize(p + ".ogg") // 1024, "KB", flush=True)


def dist(y):
    return y


# ------------------------------------------------------------------ utwory
def rampa():
    """Radio Rampa: nocny synthwave."""
    S = Song(112, 32, 57, MIN); P = [0, 5, 2, 6]; A = "7:3 6:1 4:4 2:2 4:2 3:4 4:3 2:1 0:4 -:2 0:2 2:2 3:2 4:3 6:1 7:4 9:2 8:2 7:4 6:3 4:1 5:4 4:4 -:4"; B = "11:2 9:2 7:4 9:2 7:2 6:4 7:3 6:1 4:4 6:8 11:2 9:2 7:4 9:2 11:2 13:4 11:6 9:2 7:8"
    for b in range(32):
        r = P[(b // 2) % 4] if b < 24 else [3, 4, 5, 6][(b // 2) % 4]; full = 4 <= b < 16 or b >= 20
        S.chord("pad", "pad", b, 0, r, 15.5, .085, (0, 2, 4, 6), 0, .8)
        for s in range(16):
            if b >= 2 and (s % 4 or not full):
                S.play("bass", "sbass", b, s, S.deg(r, -24) + (12 if s % 4 == 2 else 0), .9, .22 if s % 2 == 0 else .15)
            if b >= 8 or b < 2:
                S.play("arp", "pluck", b, s, S.deg(r + [0, 2, 4, 7, 4, 2, 9, 7][s % 8], 12), .9, .06 + .03 * (s % 3 == 0), np.sin(s + b) * .7)
        if full:
            S.drums(b, {"k": "x...x...x...x...", "cl": "....x.......x..." , "h": "..x...x...x...x.", "sh": "x-x-x-x-x-x-x-x-", **({"t1": "............x.x.", "t2": ".............x.x"} if b % 8 == 7 else {})})
        elif b >= 16:
            S.drums(b, {"h": "x.-.x.-.x.-.x.-."})
        if b in (4, 12, 20, 24):
            S.drums(b, {"c": "x..............."})
    for b in (4, 12):
        S.line("lead", "lead", b, A, 12, .15)
    S.line("lead", "lead", 20, B, 0, .16); S.line("lead", "whis", 24, B, 12, .10, .3); S.line("lead", "lead", 24, B, 0, .12, -.3)
    S.save("m_rampa", {"pad": .3, "arp": .4, "lead": .35, "drum": .06, "bass": .02}, ("pad", "bass", "arp"))


def orzyca():
    """Fale Orzyca: oberek na akordeon, klarnet i skrzypcowe dwudzwieki, na 3/8 (12 szesnastek w takcie)."""
    S = Song(172, 40, 62, MIX, 0, 1.0); S.n = int(SR * S.st * 12 * 48); S.at = lambda bar, s: (bar * 12 + s) * S.st + (.012 if s % 12 == 4 else 0)
    H = [0, 0, 4, 0, 3, 0, 4, 0]; A = ["4:2 5:2 6:2 7:4 4:2", "6:2 5:2 4:2 2:6", "3:2 4:2 5:2 4:4 2:2", "2:4 1:2 0:6", "7:2 8:2 9:2 7:4 5:2", "6:2 5:2 4:2 5:6", "4:2 3:2 2:2 1:4 3:2", "2:4 1:2 0:6"]
    B = ["9:4 9:2 8:2 7:2 6:2", "7:4 4:2 4:6", "8:4 8:2 7:2 6:2 5:2", "6:4 2:2 2:6", "5:2 6:2 7:2 8:4 9:2", "7:2 6:2 5:2 4:6", "3:2 4:2 5:2 4:2 3:2 1:2", "0:6 0:4 -:2"]
    for b in range(48):
        r = H[b % 8] if (b // 8) % 3 != 2 else [3, 3, 0, 0, 4, 4, 0, 0][b % 8]
        S.play("bass", "ubass", b, 0, S.deg(r, -24), 4, .5); S.play("bass", "ubass", b, 8, S.deg(r + 4, -24), 3, .28)
        for s in (4, 8):
            S.chord("acc", "acc", b, s, r, 2.2, .05, (0, 2, 4), 0, .4)
        S.drums(b, {"kj": "x...........", "tam": "....x...o...", "wood": "....-...x..." if b % 4 == 3 else "............"}) if b >= 8 else None
        for q in S.bus.get("x", []):
            pass
        part = (b // 8) % 6; bar = (A if part in (0, 1, 3, 4) else B)[b % 8]; s = 0
        for tok in bar.split():
            d, ln = tok.split(":"); ln = float(ln)
            if d != "-":
                ins = "clar" if part in (1, 5) else "acc"; g = .13 if ins == "acc" else .17; t = S.deg(int(d), 12)
                if ln >= 4 and R.random() < .6:
                    S.play("mel", ins, b, s - .5, S.deg(int(d) + 1, 12), .6, g * .7, .15)
                S.play("mel", ins, b, s, t, ln * .92, g, .15)
                if part in (3, 4, 5):
                    S.play("mel2", "clar" if ins == "acc" else "acc", b, s, S.deg(int(d) - 2, 12), ln * .9, g * .55, -.4)
            s += ln
    S.drums = None; S.save("m_orzyca", {"mel": .22, "mel2": .25, "acc": .15, "drum": .15, "bass": .08})


def zalew():
    """Glos Zalewu: lo-fi hip-hop."""
    S = Song(78, 20, 53, DOR, .55, 1.2); P = [(1, (0, 2, 4, 6, 8)), (4, (0, 2, 4, 6)), (0, (0, 2, 4, 6, 8)), (5, (0, 2, 4, 6))]
    M = "8:3 6:1 4:4 -:2 3:2 4:4 6:2 4:2 1:4 -:8 8:3 9:1 8:4 6:2 4:2 3:2 1:2 0:6 -:2 1:2 3:2 -:4"
    for b in range(20):
        r, k = P[b % 4]; S.chord("keys", "ep", b, 0, r, 7, .13, k, 0, .5, .018); S.chord("keys", "ep", b, 10, r, 4, .08, k[1:4], 0, .5, .012)
        S.play("bass", "sub", b, 0, S.deg(r, -24), 5, .42); S.play("bass", "sub", b, 7, S.deg(r, -24), 2, .3); S.play("bass", "sub", b, 10, S.deg(r + (2 if b % 2 else 4), -24), 4, .34)
        if b >= 2:
            S.drums(b, {"k8": "x......x..x....." if b % 2 else "x.........x..x..", "s": "....x..-....x...", "h": "x-x-x-xox-x-x-x-", "rim": "...........o...." if b % 4 == 1 else "................"}, .85)
    S.line("mel", "vib", 4, M, 12, .16, .25); S.line("mel", "nyl", 12, M, 12, .3, -.2); S.line("mel", "vib", 16, "4:6 3:2 1:8 6:6 4:2 3:8 8:4 6:4 4:4 3:4 1:12 -:4", 12, .13, .3)
    v = flt(R.normal(size=S.n), (1500, 6500), "band") * .010; v[R.integers(0, S.n, 260)] += R.uniform(-.5, .5, 260) * .5; S.put("vinyl", v, 0, 1)
    S.save("m_zalew", {"keys": .22, "mel": .35, "drum": .1, "vinyl": 0}, ("keys",), lo=9500)


def remiza():
    """Remiza FM: taneczny przeboj z remizy (wlasna melodia)."""
    S = Song(132, 40, 60, MAJ); P = [5, 3, 0, 4]; Z = "4:2 4:2 5:2 4:2 2:4 0:4 3:2 3:2 4:2 3:2 1:8 2:2 2:2 3:2 2:2 0:4 2:4 1:2 2:2 1:2 -1:2 1:8"; F = "7:3 7:1 6:2 5:2 4:4 5:4 5:3 5:1 4:2 3:2 5:8 4:3 4:1 5:2 6:2 7:4 4:4 6:3 5:1 4:2 6:2 8:8"
    for b in range(40):
        r = P[b % 4]; ref = 12 <= b < 20 or b >= 28; on = b >= 4 and not 24 <= b < 28
        for s in (2, 6, 10, 14):
            S.play("bass", "sbass", b, s, S.deg(r, -24), 1.6, .34); S.chord("stab", "pluck", b, s, r, 1.5, .09, (0, 2, 4), 12, .6)
        if ref:
            S.chord("pad", "pad", b, 0, r, 15.5, .07, (0, 2, 4, 7), 0, .9)
            for s in range(0, 16, 2):
                S.play("arp", "sq", b, s, S.deg(r + [0, 4, 2, 7][s // 2 % 4], 12), 1.4, .045, .5 * (-1) ** (s // 2))
        if on:
            S.drums(b, {"k": "x...x...x...x...", "cl": "....x.......x...", "o": "..x...x...x...x.", "h": "x.-.x.-.x.-.x.-.", "tam": "x-x-x-x-x-x-x-x-" if ref else "................", **({"s": "........x.x.xxxx"} if b % 8 == 3 else {})})
        else:
            S.drums(b, {"cl": "....x.......x..."})
        if b in (4, 12, 20, 28, 36):
            S.drums(b, {"c": "x..............."})
    S.line("mel", "acc", 0, Z, 12, .16, .1, .5); S.line("mel", "lead", 4, Z, 12, .13); S.line("mel", "lead", 8, Z, 12, .13); S.line("m2", "acc", 8, Z, 12, .10, .4)
    for b in (12, 16, 28, 32):
        S.line("mel", "lead", b, F, 12, .15); S.line("m2", "brass", b, F, 0, .10, -.35)
    S.line("mel", "acc", 20, Z, 12, .18, 0, .6); S.line("mel", "whis", 24, Z, 24, .13); S.line("mel", "acc", 36, "7:4 4:4 2:4 4:4 5:4 3:4 1:8 0:2 2:2 4:2 7:2 9:4 7:4 8:4 6:4 7:8", 12, .17, 0, .4)
    S.save("m_remiza", {"mel": .28, "m2": .3, "pad": .25, "arp": .4, "stab": .2, "drum": .08}, ("pad", "stab", "arp", "bass"))


def beton():
    """Radio Beton: garazowy rock."""
    S = Song(146, 40, 52, MIN, 0, .9); r_ = {"A": [0, 0, 5, 6], "B": [3, 5, 0, 6]}
    for b in range(40):
        sec = "B" if 12 <= b < 20 or 28 <= b < 36 else "A"; r = r_[sec][b % 4]; pat = [0, 2, 3, 6, 8, 10, 11, 14] if sec == "A" else list(range(0, 16, 2))
        if b >= 2:
            for s in pat:
                for pan in (-.85, .85):
                    for iv in (0, 7, 12):
                        S.play("g%d" % (pan > 0), "dist", b, s, S.deg(r, -12) + iv, 3.4 if sec == "B" or s in (0, 8) else 1.2, .3, pan, .009)
        for s in range(0, 16, 2):
            S.play("bass", "sbass", b, s, S.deg(r, -24), 1.8, .3)
        S.drums(b, {"k": "x.....x.x.x....." if sec == "A" else "x...x...x.x...x.", "s": "....x.......x...", "h" if sec == "A" else "r": "x.x.x.x.x.x.x.x.", **({"t1": "........xx......", "t2": "..........xx.xxx"} if b % 8 == 7 else {})} if b >= 1 else {"h": "x...x...x...x..."})
        if b in (2, 12, 20, 28, 36):
            S.drums(b, {"c": "x..............."})
    for g in ("g0", "g1"):                                       # przester i glosnik
        S.bus[g] = np.stack([flt(flt(np.tanh(S.bus[g][:, c] * 9), 4300), 110, "high") * .30 for c in (0, 1)], 1).astype(np.float32)
    L = "7:2 9:2 10:4 9:2 7:2 6:4 4:2 6:2 7:8 -:4 7:2 9:2 11:4 10:2 9:2 7:4 6:2 4:2 7:12 -:4"
    for b in (12, 28):
        S.line("solo", "dist", b, L, 12, .7); S.line("solo", "dist", b + 4, L, 12, .7)
    S.line("solo", "dist", 20, "14:3 13:1 11:4 10:2 9:2 7:4 9:2 10:2 11:4 13:8 14:2 16:2 14:4 13:2 11:2 10:4 9:2 7:2 6:4 7:8", 0, .7)
    S.bus["solo"] = np.stack([flt(np.tanh(S.bus["solo"][:, c] * 6), 3600) * .26 for c in (0, 1)], 1).astype(np.float32)
    S.save("m_beton", {"solo": .3, "drum": .16, "g0": .08, "g1": .08})


def jazz():
    """Klub Pod Zegarem: nocny jazz (kontrabas kroczacy, miotelki, wibrafon, pianino)."""
    S = Song(118, 32, 58, MAJ, .62, 1.6); P = [1, 4, 0, 5, 1, 4, 2, 5]; W = [[0, 2, 4, 5], [0, 4, 2, 1], [0, 1, 2, 4], [0, 2, 1, -1]]
    M1 = "8:3 6:1 4:4 3:2 4:2 -:4 6:3 4:1 2:4 1:2 2:2 -:4 4:2 5:2 6:2 8:2 9:4 8:4 6:6 4:2 -:8"; M2 = "11:2 10:2 9:2 8:2 6:4 -:4 8:2 9:2 8:2 6:2 4:4 -:4 3:2 4:2 6:2 8:2 10:2 9:2 8:2 6:2 4:8 -:8"
    for b in range(32):
        r = P[b % 8]
        for q in range(4):
            S.play("bass", "ubass", b, q * 4, S.deg(r + W[(b + b // 8) % 4][q], -24), 3.7, .55)
        for s in ((0, 7) if b % 2 else (3, 10)):
            S.chord("ep", "ep", b, s, r, 3, .085, (2, 4, 6, 8), 0, .4, .01)
        S.drums(b, {"r": "x...x.-.x...x.-.", "br": "....x.......x...", "h": "....o.......o...", "kj": "-.......-......." if b % 4 != 3 else "-.....o...o....."}, .8)
    for b, i in ((2, "vib"), (6, "vib"), (18, "clar"), (26, "vib")):
        S.line("mel", i, b, M1, 12, .17 if i == "vib" else .13, .25, .3)
    for b, i in ((10, "ep"), (14, "clar"), (22, "vib")):
        S.line("mel", i, b, M2, 12, .16 if i != "clar" else .12, -.2, .3)
    S.save("m_jazz", {"mel": .3, "ep": .25, "drum": .2, "bass": .1})


def menu():
    """Motyw glowny: powolne noir z gitara i trabka."""
    S = Song(86, 24, 50, HAR, .15, 2.2); P = [0, 0, 5, 4, 0, 3, 4, 0]; M = "4:6 5:1 4:1 2:4 0:4 1:6 2:2 -1:8 2:6 3:1 2:1 0:4 5:4 4:12 -:4 7:6 6:2 4:4 5:4 3:4 2:4 0:8 1:4 2:2 1:2 -1:4 1:4 0:12 -:4"
    for b in range(24):
        r = P[b % 8]; S.chord("pad", "pad", b, 0, r, 15.5, .06, (0, 2, 4), 0, .9); S.play("bass", "ubass", b, 0, S.deg(r, -12), 7, .5); S.play("bass", "ubass", b, 10, S.deg(r + 4, -24), 5, .36)
        for i, s in enumerate((0, 3, 6, 8, 11, 14)):
            S.play("gtr", "nyl", b, s, S.deg(r + [0, 4, 7, 9, 7, 4][i], 0), 4, .24, -.35 + .1 * i)
        if b >= 8:
            S.drums(b, {"kj": "x.........o.....", "rim": "....x.......x...", "br": "x...x...x...x...", "sh": "..-...-...-...-."}, .8)
    S.line("mel", "whis", 0, M, 24, .15, .2); S.line("mel", "brass", 8, M, 12, .15, -.1); S.line("mel", "brass", 16, M, 12, .14, -.1); S.line("m2", "whis", 16, M, 24, .08, .4)
    S.save("m_menu", {"mel": .5, "m2": .5, "gtr": .3, "pad": .4, "drum": .3, "bass": .1})


def chase():
    """Poscig: napiety bas i bebny, syrenowe zagrywki."""
    S = Song(158, 32, 52, MIN); 
    for b in range(32):
        r = [0, 0, 0, 0, 5, 5, 6, 6][b % 8]
        for s in range(16):
            S.play("bass", "sbass", b, s, S.deg(r, -24) + [0, 0, 12, 0, 0, 10, 0, 12, 0, 0, 12, 0, 7, 0, 10, 12][s], .85, .27 if s % 4 == 0 else .19)
        S.drums(b, {"k": "x..x..x...x..x.." if b % 2 else "x...x..x..x...x.", "s": "....x..-.-..x...", "h": "xoxoxoxoxoxoxoxo", **({"t1": "x.x.....x.......", "t2": "...x.xx...x.x.xx"} if b % 8 == 7 else {})})
        if b % 8 == 0:
            S.drums(b, {"c": "x..............."})
        if b % 4 == 3:
            S.chord("br", "brass", b, 8, r, 2, .13, (0, 2, 4), 12); S.chord("br", "brass", b, 11, r + 1, 4, .13, (0, 2, 4), 12)
        if b >= 8:
            S.chord("pad", "pad", b, 0, r, 15.5, .06, (0, 4, 7), 0, .9)
    for b in (8, 16, 24):
        S.line("mel", "sq" if b != 16 else "lead", b, "7:1 7:1 -:2 9:2 7:2 10:2 9:2 7:4 7:1 7:1 -:2 6:2 4:2 6:8 7:1 7:1 -:2 9:2 7:2 12:2 11:2 9:4 10:3 9:3 7:2 6:8", 12, .11, .2)
    S.save("m_chase", {"mel": .3, "br": .35, "pad": .3, "drum": .1}, ("pad",))


def office():
    """Muzyka z infolinii: bossa, ktora nie ma konca."""
    S = Song(124, 24, 60, MAJ, .1, 1.3); P = [0, 0, 1, 4, 2, 5, 1, 4]; M = "4:3 4:3 5:2 4:4 2:4 -:2 3:3 3:3 4:2 3:4 1:4 -:2 -:0 2:3 4:3 6:2 8:4 7:4 6:3 5:3 4:2 2:4 1:4 0:8"
    for b in range(24):
        r = P[b % 8]
        for s in (0, 3, 6, 10, 13):
            S.chord("gtr", "nyl", b, s, r, 2.4, .13, (2, 4, 6, 8), 0, .5, .008)
        for s, d in ((0, 0), (6, 4), (8, 4), (14, 0)):
            S.play("bass", "ubass", b, s, S.deg(r + d, -24), 3, .42)
        S.drums(b, {"rim": "x..x..x...x..x..", "sh": "xoxoxoxoxoxoxoxo", "kj": "x.....x.x.....x."}, .7); S.chord("pad", "pad", b, 0, r, 15.5, .035, (0, 2, 4, 6), 12, .9)
    for b, i in ((0, "whis"), (8, "vib"), (16, "whis")):
        S.line("mel", i, b, M, 12, .15, .1)
    S.line("m2", "clar", 16, M, 0, .08, -.4); S.save("m_office", {"mel": .4, "gtr": .2, "pad": .4, "drum": .15}, lo=7000)


def ride():
    """Trasa: pogodna droga, gitara akustyczna i klaskanie."""
    S = Song(120, 24, 55, MAJ, .08, 1.2); P = [0, 4, 5, 3]; M = "4:2 5:2 7:4 5:2 4:2 2:4 4:2 5:2 7:2 8:2 9:8 7:2 5:2 4:4 5:2 4:2 2:4 3:2 2:2 1:2 2:2 0:8"
    for b in range(24):
        r = P[b % 4]
        for s, g in ((0, .16), (4, .11), (6, .12), (10, .13), (12, .11), (14, .12)):
            S.chord("gtr", "gtr", b, s, r, 3, g, (0, 2, 4, 7), 0, .6, .009 if s % 4 == 0 else .006)
        S.play("bass", "ubass", b, 0, S.deg(r, -24), 6, .5); S.play("bass", "ubass", b, 8, S.deg(r + 4, -24), 6, .4)
        if b >= 4:
            S.drums(b, {"k": "x.......x.o.....", "cl": "....x.......x...", "tam": "x-x-x-x-x-x-x-x-"}, .8)
    S.line("mel", "whis", 4, M, 24, .15); S.line("mel", "acc", 8, M, 12, .11, .2, .4); S.line("mel", "whis", 16, M, 24, .15); S.line("m2", "acc", 16, M, 12, .08, -.3); S.line("mel", "vib", 12, M, 12, .15); S.line("mel", "acc", 20, M, 12, .11, .2, .4)
    S.save("m_ride", {"mel": .3, "m2": .3, "gtr": .15, "drum": .1})


def brass():
    """Orkiestra dęta OSP: festyn i jarmark, polka."""
    S = Song(116, 32, 58, MAJ, 0, 1.0); P = [0, 0, 4, 4, 4, 4, 0, 0, 3, 3, 0, 0, 4, 4, 0, 0]
    M = ["4:2 3:2 4:2 5:2 7:4 4:4", "7:2 6:2 5:2 4:2 2:8", "1:2 0:2 1:2 2:2 4:4 1:4", "4:2 3:2 2:2 1:2 0:8", "5:2 4:2 5:2 7:2 9:4 7:4", "7:2 5:2 4:2 2:2 4:8", "3:2 4:2 3:2 1:2 -1:4 1:4", "2:2 1:2 0:2 -1:2 0:8"]
    for b in range(32):
        r = P[b % 16]
        for i, s in enumerate((0, 8)):
            S.play("tuba", "brass", b, s, S.deg(r + 4 * i, -24), 3, .32)
        for s in (4, 12):
            S.chord("horn", "brass", b, s, r, 1.6, .075, (0, 2, 4), 0, .7)
        S.drums(b, {"kj": "x.......x.......", "s": "....x..-....x.x." if b % 4 == 3 else "....x.......x...", "tam": "....x.......x..."}, .8)
        if b % 8 == 0:
            S.drums(b, {"c": "x..............."}, .7)
        S.line("mel", "brass" if b < 16 else "clar", b, M[(b // 2 * 2 % 8 + b % 2) % 8], 12, .14 if b < 16 else .15, .1)
        if b >= 8:
            S.line("m2", "clar" if b < 16 else "brass", b, " ".join("%d:%s" % (int(q.split(":")[0]) - 2, q.split(":")[1]) for q in M[(b // 2 * 2 % 8 + b % 2) % 8].split()), 12, .07, -.4)
    S.save("m_brass", {"mel": .25, "m2": .3, "horn": .25, "drum": .2, "tuba": .12})


ALL = [rampa, orzyca, zalew, remiza, beton, jazz, menu, chase, office, ride, brass]
if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
