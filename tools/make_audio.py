#!/usr/bin/env python3
"""Synteza wszystkich efektow dzwiekowych gry (numpy). Oryginalne, bez probek. Muzyke robi make_music.py.
Uzycie: python3 tools/make_audio.py   ->  audio/*.wav"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(SR * d)) / SR


def noise(n):
    return rng.uniform(-1, 1, n)


def lp(x, fc):
    F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(F / np.sqrt(1 + (f / fc) ** 4), len(x))


def bp(x, a, b):
    return lp(x, b) - lp(x, a)


def sweep(f0, f1, d):
    x = t(d); f = f0 * (f1 / f0) ** (x / d)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def save(name, x, peak=0.85):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def env(x, a, k):
    e = np.exp(-np.arange(len(x)) / SR * k)
    n = max(1, int(SR * a)); e[:n] *= np.linspace(0, 1, n)
    return x * e


def loopify(x, ov=0.08):
    n = int(SR * ov); w = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = y[:n] * w + x[-n:] * (1 - w)
    return y


def fx():
    save("shot", env(lp(noise(int(SR * .25)), 5200), .001, 26) + env(sweep(240, 60, .25), .001, 22) * .8)
    save("boom", env(lp(noise(int(SR * 1.3)), 900), .002, 3.6) + env(sweep(110, 28, 1.3), .002, 3.2) * 1.1)
    save("crash", env(bp(noise(int(SR * .4)), 700, 6500), .001, 13) + env(sum(np.sin(2 * np.pi * f * t(.4)) for f in (613, 971, 1487, 2210)), .001, 17) * .22)
    x = t(.38); save("horn", np.tanh(2 * (np.sin(2 * np.pi * 415 * x) + np.sin(2 * np.pi * 523 * x))) * np.minimum(1, np.minimum(x / .01, (.38 - x) / .03)), .6)
    save("hit", env(lp(noise(int(SR * .13)), 1800), .001, 38) + env(sweep(190, 70, .13), .001, 30))
    save("swing", env(bp(noise(int(SR * .18)), 900, 3000), .05, 20), .4)
    save("thud", env(sweep(130, 45, .22), .001, 18) + env(lp(noise(int(SR * .22)), 700), .001, 25))
    save("ko", env(sweep(520, 140, .32), .002, 9) * .7 + env(lp(noise(int(SR * .32)), 900), .15, 14))
    save("plop", env(sweep(320, 820, .09), .002, 26), .6)
    save("splat", env(lp(noise(int(SR * .2)), 1200), .001, 22) + env(sweep(400, 120, .2), .001, 28), .6)
    x = t(.45); save("zap", env(np.sign(np.sin(2 * np.pi * 97 * x + 5 * np.sin(2 * np.pi * 61 * x))) * (0.4 + .6 * np.abs(noise(len(x)))), .001, 8), .55)
    x = t(.55); save("coo", np.sin(2 * np.pi * (430 + 55 * np.sin(2 * np.pi * 8 * x)) * x) * np.sin(np.pi * x / .55) ** 2 * (0.6 + .4 * np.sin(2 * np.pi * 21 * x)), .5)
    x = t(.42); v = np.sign(np.sin(2 * np.pi * 165 * x)); save("shout", env(bp(v + .3 * noise(len(x)), 600, 2600), .01, 5), .7)
    save("rocket", env(bp(noise(int(SR * .9)), 500, 5000), .02, 3.5) + env(sweep(500, 1500, .9), .02, 4) * .2, .7)
    save("engine_start", np.concatenate([env(np.sign(np.sin(2 * np.pi * 34 * t(.12))), .001, 14) for _ in range(3)] + [env(lp(np.sign(np.sin(2 * np.pi * 62 * t(.5))), 900), .02, 4)]), .6)
    save("camera", np.concatenate([env(noise(int(SR * .03)), .001, 120), np.zeros(700), env(sweep(2600, 3400, .18), .002, 18)]), .6)
    save("whoosh", bp(noise(int(SR * .5)), 300, 1800) * np.sin(np.pi * t(.5) / .5) ** 2, .7)
    save("door", np.concatenate([env(lp(noise(int(SR * .08)), 1500), .001, 50), np.zeros(1200), env(sweep(150, 60, .14), .001, 30) + env(lp(noise(int(SR * .14)), 900), .001, 40)]), .7)
    save("spray", bp(noise(int(SR * .9)), 2500, 8000) * np.minimum(1, t(.9) / .05) * (np.sin(2 * np.pi * 2.3 * t(.9)) > -.6), .4)
    save("bus", np.concatenate([env(bp(noise(int(SR * .7)), 1500, 6000), .01, 5), env(lp(np.sign(np.sin(2 * np.pi * 46 * t(.7))), 400), .1, 3)]), .5)

    def tune(name, notes, d=.11, k=11, wave_=0, pk=.5):
        o = []
        for n in notes:
            x = t(d); f = 440 * 2 ** (n / 12)
            s = np.sin(2 * np.pi * f * x) + .35 * np.sin(4 * np.pi * f * x) if wave_ == 0 else np.sign(np.sin(2 * np.pi * f * x)) * .5
            o.append(env(s, .004, k))
        save(name, np.concatenate(o), pk)
    tune("coin", [15, 22], .07, 18); tune("pick", [3, 10, 15], .07, 14); tune("cash", [12, 19, 24, 19, 24], .06, 14); tune("click", [8], .04, 60, 0, .3)
    tune("deny", [-10, -14], .13, 10, 1, .4); tune("alert", [5, 0, 5, 0], .11, 9, 1, .4); tune("notify", [0, 7, 12], .12, 8)
    tune("win", [0, 4, 7, 12, 7, 12, 16], .13, 7); tune("fail", [3, 0, -4, -9], .2, 6, 1, .4); tune("down", [-5, -6, -7, -12], .3, 4, 1, .45)
    # petle
    x = t(1.0); e = sum(np.sin(2 * np.pi * 55 * k * x + k) / k ** .8 for k in (1, 2, 3, 4, 5, 6, 8)); save("engine", loopify(np.tanh(e * (1 + .25 * np.sin(2 * np.pi * 27.5 * x))) + .06 * noise(len(x)), .02), .6)
    x = t(2.0); f = 720 + 270 * np.sin(2 * np.pi * .5 * x * 2); save("siren", np.tanh(1.5 * np.sin(2 * np.pi * np.cumsum(f) / SR)), .5)
    save("flame", loopify(lp(noise(int(SR * 1.0)), 1100) * (1 + .4 * lp(noise(int(SR * 1.0)), 12) * 8)), .7)
    x = t(1.0); save("blower", loopify(bp(noise(len(x)), 400, 3500) * .8 + .5 * np.tanh(2 * np.sin(2 * np.pi * 140 * x)) + .2 * np.sin(2 * np.pi * 910 * x)), .5)
    x = t(1.0); save("hum", np.sin(2 * np.pi * 70 * x) + .6 * np.sin(2 * np.pi * 140 * x) + .3 * np.sin(2 * np.pi * 212 * x) * np.sin(2 * np.pi * 5 * x), .5)
    save("foam", loopify(bp(noise(int(SR * 1.0)), 1200, 6000)), .45)
    save("rain", loopify(bp(noise(int(SR * 2.0)), 900, 7000) * .7 + lp(noise(int(SR * 2.0)), 500)), .5)


def mumble(name, f0, seed, n=5, bright=1.0):
    """Mamrotanie: glos z formantow, bez slow. Kazda osoba w grze mowi nim w innym tempie i wysokosci."""
    r = np.random.default_rng(seed); V = [(730, 1090), (530, 1840), (270, 2290), (570, 840), (300, 870), (490, 1350)]; out = []
    for i in range(n):
        d = r.uniform(.07, .15); x = t(d); f = f0 * r.uniform(.88, 1.16) * (1 + .10 * np.sin(np.pi * x / d)) * (1 - .12 * i / n); ph = np.cumsum(f) / SR
        g = np.maximum(0, np.sin(2 * np.pi * ph)) ** 3 + .04 * noise(len(x)); a, b = V[r.integers(0, len(V))]
        y = bp(g, a * .8, a * 1.25) * 1.5 + bp(g, b * .85, b * 1.15) * 1.1 * bright + lp(g, 260) * .4; out.append(y * np.sin(np.pi * x / d) ** .6)
        if r.random() < .55:
            out.append(env(bp(noise(int(SR * .03)), 1800, 6000), .003, 60) * .12)
        out.append(np.zeros(int(SR * r.uniform(.005, .05))))
    save(name, np.concatenate(out), .6)


def fx2():
    """Odglosy codziennosci: kroki, urzedy, sklepy, drogowka, roboty, ulica i natura."""
    N = lambda d: noise(int(SR * d))                                       # noqa: E731
    sil = lambda d: np.zeros(int(SR * d))                                  # noqa: E731
    def tone(f, d, k=0.0, a=.004):
        x = t(d); y = np.sin(2 * np.pi * f * x) * np.exp(-x * k); m = max(1, int(SR * a)); y[:m] *= np.linspace(0, 1, m); y[-m:] *= np.linspace(1, 0, m); return y
    def lay(d, *parts):
        o = np.zeros(int(SR * d))
        for at, y, g in parts:
            i = int(at * SR); y = y[:len(o) - i]; o[i:i + len(y)] += y * g
        return o
    for i in range(3):                                                     # kroki: bruk, trawa, mokro
        save("step_a%d" % i, env(bp(N(.09), 500 + 150 * i, 3200), .001, 60) + env(sweep(150 - 12 * i, 70, .09), .001, 45) * .8, .5)
        save("step_g%d" % i, env(bp(N(.13), 900, 5200), .02, 34) * (1 + .6 * lp(N(.13), 90)), .32)
        save("step_w%d" % i, env(bp(N(.14), 700, 6500), .004, 26) + env(sweep(420 + 90 * i, 900, .14), .01, 30) * .3, .4)
    save("pant", np.concatenate([bp(N(.22), 700, 2600) * np.sin(np.pi * t(.22) / .22) ** 2, sil(.10), bp(N(.26), 400, 1700) * np.sin(np.pi * t(.26) / .26) ** 2 * .8]), .3)
    save("gulp", lay(.55, (0, env(sweep(260, 130, .10), .01, 16), 1), (.17, env(sweep(290, 120, .11), .01, 16), 1), (.36, env(sweep(240, 110, .13), .01, 14), 1)), .6)
    save("burp", lp(np.sign(np.sin(2 * np.pi * np.cumsum(70 + 22 * np.sin(2 * np.pi * 17 * t(.5))) / SR)) + .4 * N(.5), 620) * np.sin(np.pi * t(.5) / .5) ** .5, .5)
    save("bottle", lay(.7, (0, tone(1870, .3, 12) + .6 * tone(3120, .3, 16) + .4 * tone(4470, .3, 20), 1), (.16, tone(2010, .3, 14) + .6 * tone(3390, .3, 18), .6), (.27, tone(1900, .3, 16), .35)), .5)
    save("chew", lay(.7, *[(k * .16, env(bp(N(.07), 900, 4200), .004, 40), 1) for k in range(4)]), .35)
    save("pour", bp(N(1.0), 1500, 6500) * (.5 + .5 * lp(N(1.0), 25) * 6) * np.minimum(1, t(1.0) / .1) * np.minimum(1, (1.0 - t(1.0)) / .2), .3)
    save("stamp", lay(.42, (0, env(lp(N(.06), 1400), .001, 60), .6), (.10, env(sweep(170, 55, .2), .001, 22) + env(lp(N(.2), 1100), .001, 40), 1.2)), .8)
    save("paper", bp(N(.4), 2200, 9000) * (np.abs(lp(N(.4), 30)) * 9) * np.sin(np.pi * t(.4) / .4), .4)
    save("queue", lay(1.1, (0, tone(784, .6, 4), 1), (.28, tone(622, .8, 4), 1)), .5)
    save("printer", np.concatenate([np.sign(np.sin(2 * np.pi * f * t(.055))) * .4 * np.sin(np.pi * t(.055) / .055) for f in (310, 420, 310, 520, 420, 310, 470, 310)] + [bp(N(.3), 900, 5000) * .5]), .3)
    save("scan", tone(1980, .11), .4); save("till", lay(.6, (0, env(bp(N(.05), 1500, 7000), .001, 60), 1), (.09, tone(2640, .5, 7) + .5 * tone(5270, .5, 11), .8), (.12, env(lp(N(.12), 900), .001, 30), .7)), .6)
    save("doorbell", lay(.9, (0, tone(988, .6, 5), 1), (.20, tone(784, .7, 5), 1)), .35); save("slide", bp(N(.7), 300, 2200) * np.sin(np.pi * t(.7) / .7) ** 1.5 + .2 * tone(118, .7), .3)
    save("beep", tone(1000, .16), .4); save("breath", np.concatenate([bp(N(1.2), 500, 3000) * np.minimum(1, t(1.2) / .15), tone(1320, .09), sil(.05), tone(1320, .09)]), .4)
    save("radio_on", np.concatenate([bp(N(.14), 900, 3500) * .7, tone(1250, .06), bp(N(.10), 900, 3500) * .5]), .4); save("whistle", np.sin(2 * np.pi * np.cumsum(2900 + 160 * np.sign(np.sin(2 * np.pi * 34 * t(.5)))) / SR) * np.sin(np.pi * t(.5) / .5) ** .4, .4)
    save("flash", np.concatenate([env(bp(N(.05), 2000, 9000), .001, 80), env(sweep(900, 7000, .35), .2, 6) * .4]), .5)
    save("ticket", np.concatenate([bp(N(.05), 1500, 7000) * (np.arange(int(SR * .05)) % 60 < 30) for _ in range(7)]), .35)
    save("cone", env(lp(N(.12), 1600), .001, 40) + env(sweep(330, 160, .12), .001, 34), .5); save("barrier", lay(.5, (0, env(bp(N(.3), 400, 4000), .001, 18), 1), (0, tone(337, .5, 9) + tone(811, .5, 12), .5)), .7)
    save("steal", lay(.35, (0, bp(N(.16), 1200, 6000) * np.sin(np.pi * t(.16) / .16), .7), (.17, tone(1760, .16, 16), .6)), .4)
    save("sniff", np.concatenate([bp(N(.14), 1800, 7000) * np.linspace(0, 1, int(SR * .14)) ** 1.5, sil(.05), bp(N(.18), 1800, 7000) * np.linspace(0, 1, int(SR * .18)) ** 1.5]), .35)
    save("heart", lay(.8, (0, env(sweep(75, 42, .16), .004, 18), 1), (.22, env(sweep(64, 38, .18), .004, 18), .8)), .8); save("bell_bike", lay(.7, (0, tone(2350, .5, 8) + .6 * tone(3140, .5, 9), 1), (.11, tone(2350, .5, 8) + .6 * tone(3140, .5, 9), .9)), .4)
    save("heal", np.concatenate([env(tone(f, .16), .01, 6) for f in (523, 659, 784, 1047)]), .4); save("bribe", lay(.6, (0, bp(N(.35), 2500, 9000) * np.abs(lp(N(.35), 24)) * 8, .8), (.35, tone(1319, .22, 12), .5)), .4)
    save("glass", lay(.8, (0, env(bp(N(.25), 2500, 10000), .001, 20), 1), *[(.02 + .05 * k, tone(2300 + 517 * k % 2900, .3, 16), .3) for k in range(8)]), .7); save("clap", lay(1.6, *[(rng.uniform(0, 1.3), env(bp(N(.05), 900, 5200), .001, 60), rng.uniform(.4, 1)) for _ in range(70)]), .5)
    save("cheer", bp(N(2.0), 500, 2600) * np.sin(np.pi * t(2.0) / 2.0) ** .7 + sum(np.sin(2 * np.pi * np.cumsum(f * (1 + .06 * np.sin(2 * np.pi * 3 * t(2.0) + f))) / SR) for f in (310, 392, 455, 520, 610)) * .10 * np.sin(np.pi * t(2.0) / 2.0), .5)
    save("dog", lay(.7, *[(o, lp(np.sign(np.sin(2 * np.pi * np.cumsum(330 * np.exp(-t(.13) * 5) + 60) / SR)) + .7 * N(.13), 1900) * np.sin(np.pi * t(.13) / .13), 1) for o in (0, .3)]), .5)
    save("cat", np.sin(2 * np.pi * np.cumsum(560 + 260 * np.sin(np.pi * t(.6) / .6)) / SR) * np.sin(np.pi * t(.6) / .6) + .4 * np.sin(4 * np.pi * np.cumsum(560 + 260 * np.sin(np.pi * t(.6) / .6)) / SR) * np.sin(np.pi * t(.6) / .6), .35)
    save("rooster", np.concatenate([np.sin(2 * np.pi * np.cumsum(np.linspace(a, b, int(SR * d))) / SR) * np.sin(np.pi * t(d) / d) ** .5 for a, b, d in ((620, 760, .16), (780, 820, .14), (980, 1080, .5), (900, 560, .4))]), .35)
    save("churchbell", sum(tone(196 * k, 3.6, q) * g for k, q, g in ((.5, .8, .5), (1, 1.0, 1), (1.19, 1.3, .7), (1.5, 1.6, .5), (2, 1.9, .6), (2.7, 2.8, .3), (4.1, 4, .2))), .6)
    save("schoolbell", np.sign(np.sin(2 * np.pi * 22 * t(1.6))) * 0 + (tone(1980, 1.6) + .7 * tone(2710, 1.6) + .4 * tone(4200, 1.6)) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 21 * t(1.6)))), .3)
    save("train", np.concatenate([np.tanh(1.5 * sum(np.sin(2 * np.pi * f * t(1.1)) for f in (311, 370, 466))) * np.sin(np.pi * t(1.1) / 1.1) ** .3]), .4); save("moo", lp(np.sign(np.sin(2 * np.pi * np.cumsum(118 + 26 * np.sin(np.pi * t(1.4) / 1.4)) / SR)), 700) * np.sin(np.pi * t(1.4) / 1.4) ** .6, .45)
    save("thunder", lp(N(3.2), 170) * np.exp(-t(3.2) * 1.1) * (1 + 2 * np.abs(lp(N(3.2), 5)) * 9), .8); save("hammer", lay(.3, (0, tone(1240, .3, 16) + .7 * tone(2870, .3, 22), .7), (0, env(lp(N(.08), 2500), .001, 50), 1)), .5)
    save("scooter_on", np.concatenate([env(tone(f, .1), .004, 9) for f in (660, 880, 1320)]), .35); save("splash", env(bp(N(.6), 600, 6500), .01, 7) * (1 + .6 * lp(N(.6), 40) * 6), .5); save("pigeon_fly", np.concatenate([bp(N(.05), 700, 3600) * np.sin(np.pi * t(.05) / .05) for _ in range(9)]), .35)
    # petle otoczenia
    save("amb_city", loopify(lp(N(6.0), 260) * 1.6 + bp(N(6.0), 500, 1500) * .10 * (1 + 3 * np.abs(lp(N(6.0), .6)) * 20), .5), .35)
    b = lp(N(8.0), 400) * .05
    for _ in range(46):
        i = int(rng.uniform(0, 7.4) * SR); f = rng.uniform(2300, 5200); d = rng.uniform(.05, .16); x = t(d); y = np.sin(2 * np.pi * np.cumsum(f * (1 + rng.uniform(-.25, .25) * x / d + .05 * np.sin(2 * np.pi * 38 * x))) / SR) * np.sin(np.pi * x / d) * rng.uniform(.1, .6); b[i:i + len(y)] += y
    save("amb_birds", loopify(b, .4), .35)
    x = t(5.0); save("amb_crickets", loopify(sum(np.sin(2 * np.pi * f * x) * (np.sin(2 * np.pi * r * x + p) > .2) * (np.sin(2 * np.pi * .9 * x + p) > -.4) for f, r, p in ((4300, 26, 0), (4700, 23, 1.7), (3950, 29, 3.1))) * .3 + lp(noise(len(x)), 300) * .5, .4), .22)
    save("amb_crowd", loopify(sum(bp(N(5.0), a, c) * (1 + 2.5 * np.abs(lp(N(5.0), 3.5)) * 9) for a, c in ((250, 700), (600, 1300), (1200, 2400))) , .5), .35)
    save("amb_wind", loopify(bp(N(6.0), 180, 900) * (1 + 3 * np.abs(lp(N(6.0), .5)) * 22), .6), .3); x = t(1.2); save("jackhammer", loopify(lp((np.sin(2 * np.pi * 17 * x) > 0) * noise(len(x)), 3200) + np.sign(np.sin(2 * np.pi * 17 * x)) * .3, .03), .5)
    x = t(1.0); save("escooter", loopify(np.sin(2 * np.pi * 420 * x) * .5 + .3 * np.sin(2 * np.pi * 843 * x) + .25 * bp(noise(len(x)), 800, 3000), .04), .4); x = t(1.0); save("bike", loopify((np.sin(2 * np.pi * 12 * x) > .93) * bp(noise(len(x)), 2500, 7000) * 2 + .08 * noise(len(x)), .02), .35); x = t(1.5); save("fridge", loopify(sum(np.sin(2 * np.pi * 50 * k * x) / k for k in (1, 2, 3, 4)) + .15 * noise(len(x)), .05), .2)
    for i, (f, sd, br) in enumerate(((108, 3, .8), (122, 8, 1), (94, 15, .7), (205, 21, 1.2), (226, 30, 1.3), (188, 44, 1.1))):
        mumble("voice%d" % i, f, sd, 5, br); mumble("vlong%d" % i, f, sd + 100, 11, br)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    fx()
    fx2()
