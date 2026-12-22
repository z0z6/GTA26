#!/usr/bin/env python3
"""Synteza wszystkich dzwiekow i muzyki gry (numpy + ffmpeg do OGG). Oryginalne, bez probek.
Uzycie: python3 tools/make_audio.py   ->  audio/*.wav, audio/radio*.ogg"""
import os
import subprocess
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


def song(name, bpm, prog, scale, lead_style, bars, seed, bass_pat, kick_pat, swing=0.0):
    """Generator melodii: bas, akordy, prowadzacy, perkusja. Melodia losowana z motywu, wiec jest wlasna."""
    r = np.random.default_rng(seed)
    st = 60 / bpm / 4
    N = int(SR * st * 16 * bars) + SR
    mix = np.zeros(N)

    def add(s, at, g):
        i = int(at * SR); s = s[:max(0, N - i)]; mix[i:i + len(s)] += s * g

    def nt(m, d, kind):
        x = t(d); f = 440 * 2 ** ((m - 69) / 12)
        if kind == "bass":
            return env(np.tanh(1.6 * (np.sin(2 * np.pi * f * x) + .4 * np.sin(4 * np.pi * f * x))), .004, 5)
        if kind == "acc":      # akordeonowe
            v = 1 + .004 * np.sin(2 * np.pi * 5.5 * x)
            s = sum(np.sin(2 * np.pi * f * k * v * x) / k for k in (1, 2, 3, 4, 6))
            return s * np.minimum(1, np.minimum(x / .02, (d - x) / .04)) * .6
        if kind == "saw":
            return env(lp(2 * ((f * x) % 1) - 1, 2600), .005, 3.2)
        if kind == "pluck":
            return env(np.sin(2 * np.pi * f * x) + .5 * np.sin(6 * np.pi * f * x) * np.exp(-x * 20), .002, 7)
        return env(np.sin(2 * np.pi * f * x), .01, 3)
    motif = [(int(r.integers(0, 7)), int(r.choice([2, 2, 3, 4]))) for _ in range(7)]
    for b in range(bars):
        root, minor = prog[b % len(prog)]
        T0 = b * 16 * st
        ch = [0, 3 if minor else 4, 7]
        for s, off in bass_pat:
            add(nt(root - 24 + off, st * 2.2, "bass"), T0 + s * st, .30)
        for s in (4, 12) if lead_style != "saw" else (2, 6, 10, 14):
            for c in ch:
                add(nt(root - 12 + 12 + c - 12, st * 1.8, "acc" if lead_style == "acc" else "pluck"), T0 + s * st, .055)
        s = 0
        k = 0
        while s < 16:
            deg, ln = motif[(k + (b // 2) % 2 * 2) % len(motif)]
            if b % 4 == 3 and s > 8:
                deg += 2
            if r.random() < .86:
                m = root + 0 + scale[deg % len(scale)] + 12 * (deg // len(scale))
                add(nt(m + (12 if lead_style != "acc" else 0), st * ln * .95, lead_style), T0 + s * st + (swing * st if s % 4 == 2 else 0), .115)
            s += ln; k += 1
        for s in range(16):
            sw = swing * st if s % 4 == 2 else 0
            if s in kick_pat:
                add(env(sweep(130, 42, .2), .001, 14), T0 + s * st + sw, .5)
            if s in (4, 12):
                add(env(bp(noise(int(SR * .16)), 900, 6000), .001, 24), T0 + s * st, .22)
            if s % 2 == 0:
                add(env(bp(noise(int(SR * .05)), 5000, 9800), .001, 70), T0 + s * st + sw, .09 if s % 4 else .05)
    L = int(SR * st * 16 * bars)
    mix[:N - L] += mix[L:]
    mix = np.tanh(mix[:L] * 1.3)
    p = os.path.join(OUT, name)
    save(name + "_tmp", mix, .8)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", p + "_tmp.wav", "-c:a", "libvorbis", "-q:a", "2", p + ".ogg"], check=True)
    os.remove(p + "_tmp.wav")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    fx()
    MAJ, MIN, DOR = [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 8, 10], [0, 2, 3, 5, 7, 9, 10]
    song("radio1", 128, [(57, 1), (53, 0), (60, 0), (55, 0)], MIN, "saw", 16, 11, [(0, 0), (2, 12), (4, 0), (6, 12), (8, 0), (10, 12), (12, 0), (14, 12)], (0, 4, 8, 12))
    song("radio2", 96, [(55, 0), (60, 0), (62, 0), (55, 0)], MAJ, "acc", 12, 23, [(0, 0), (4, 7), (8, 0), (12, 7)], (0, 8), .35)
    song("radio3", 84, [(50, 1), (57, 1), (55, 0), (57, 1)], DOR, "pluck", 12, 5, [(0, 0), (6, 0), (8, 7), (14, 5)], (0, 7, 10), .2)
