#!/usr/bin/env python3
"""Zmyslone nazwy miejscowosci: kazda rozni sie od nazwy z mapy dokladnie jedna litera. Zmiana dotyczy pierwszego slowa, ktore
nie jest ogolne (Stary, Kolonia, Nowa...), wiec ta sama miejscowosc zawsze ma te sama nazwe, takze jako gmina i w odmianie.

  python3 tools/nazwy.py     przerabia data/regions/*.bin (build_world.py robi to sam, przy zapisie obszaru)"""
import glob, json, re, struct, sys, zlib  # noqa: E401

# miasta, do ktorych jezdzi autobus: ten sam rdzen we wszystkich odmianach, ulicach i nazwach powiatow
STEMS = [("Mak[oó]w", "Mak", "Mąk"), ("Pułtu[sś]", "Puł", "Buł"), ("Przasny", "Prz", "Krz"), ("Ciechan[oó]w", "Cie", "Pie"), ("Róża[nń]", "Róż", "Ruż"),
         ("Ostrołę[kcg]", "Ost", "Ust"), ("Mław", "Mła", "Bła"), ("Seroc", "Ser", "Sor")]
GENERIC = set("""Stary Stara Stare Nowy Nowa Nowe Kolonia Osada Wielki Wielka Wielkie Mały Mała Małe Duży Duża Duże Górny Górna Górne Dolny Dolna Dolne
Kościelny Kościelna Kościelne Szlachecki Szlachecka Szlacheckie Włościański Włościańska Włościańskie Pierwszy Pierwsza Drugi Druga Święty Święta Święte
Dwór Wieś Osiedle Folwark Leśniczówka Gajówka Budy Wólka Wola Góra Góry Las Stacja Dębe Rządowy Rządowa Rządowe Polski Polska Polskie""".split())
FIX = {"Ciaki": "Siaki", "Cieciórki": "Pieciórki", "Ciemniewo": "Siemniewo", "Cisie": "Lisie", "Działy": "Dziady", "Dzielin": "Dzielik", "Dźwierznia": "Dźwierżnia", "Glinki": "Glonki", "Izbica": "Izbina", "Kliczki": "Klaczki", "Klimki": "Klemki", "Klin": "Klon", "Księstwo": "Księstko", "Księży": "Książy", "Niedźwiedzice": "Niedźwiednice", "Zblicha": "Oblicha", "Sielc": "Wielc", "Śmiecin": "Kmiecin", "Siarki": "Miarki", "Siedliska": "Siodliska", "Skierki": "Skiorki", "Szla": "Szlo", "Trzciana": "Trzciona", "Trzcianka": "Trzcionka", "Trzciniec": "Krzciniec", "Trzpioły": "Trzpiały", "Żbiki": "Żbuki", "Ławy": "Wawy"}                                             # wyjatki wpisane recznie: {slowo: nowe slowo}
PLAIN = {"Nowa", "Zielona", "Kolonia", "Górki", "Nowiny", "Zacisze", "Brzeziny", "Zalesie", "Rybaki", "Piaski", "Cegielnia", "Zarzecze", "Leszno", "Ostatni Grosz",
         "Nowolipie", "Zarośle", "Polnych Maków", "Makowa", "Różana"}                        # zwykle nazwy ulic, przypadkiem takie jak nazwa wsi
VOW = "aąeęioóuy"
BAD = re.compile("ch[uó]j|hu[ji]|kur[wv]|pi[zź]d|jeb|pierd|dup|cip|kuta|g[oó]wn|sra|sr[ay]|żyd|cyc|fiut|szma|rucha|pedał|trup|gwał|bzdz|murz|hitl|ssm|sik|wag|dziw|wank|gej|dyma|nowotw", re.I)
SWAP = {"b": "dgm", "c": "", "d": "bmt", "f": "wb", "g": "bd", "j": "wl", "k": "tbp", "l": "rmn", "m": "nbl", "n": "ml", "p": "bkt", "r": "lm", "s": "tk", "t": "kpd", "w": "bmg", "z": "", "ł": "wm",
        "a": "ou", "o": "au", "e": "ao", "u": "oa", "y": "", "ó": "", "ą": "ę", "ę": "ą"}


def word(w):
    """Slowo z jedna zmieniona litera, latwe do wymowienia."""
    for rx, a, b in STEMS:
        if re.match(rx, w):
            return b + w[len(a):]
    if w in FIX:
        return FIX[w]
    lo, out = w.lower(), []
    end = max(2, len(w) - 3)                         # koncowka zostaje, zeby dzialala odmiana
    for i, c in enumerate(lo[:end]):
        prev, nxt = lo[i - 1] if i else "", lo[i + 1] if i + 1 < len(lo) else ""
        if c in VOW:
            if prev == "i" or nxt in VOW or (i == 0 and c in "ąęó"):
                continue
        elif (prev and prev not in VOW) or nxt not in VOW or nxt == "" or (nxt == "i" and i + 2 < len(lo) and lo[i + 2] in VOW and c in "szcnd"):
            continue                                 # tylko spolgloski stojace przed samogloska, poza zbitkami
        for s in SWAP.get(c, ""):
            if c in VOW and s in "eę" and prev in "kg":
                continue
            if c not in VOW and ((nxt == "y" and s in "kgl") or (nxt in "eę" and s in "kg") or (nxt == "i" and s in "tdr")):
                continue
            q = w[:i] + (s.upper() if w[i].isupper() else s) + w[i + 1:]
            if not BAD.search(q):
                out.append((0 if i == 0 else 1, q))
    if not out:                                      # np. Szczuki: pierwsza samogloska, a w ostatecznosci pierwsza litera
        for i, c in enumerate(lo[:-1]):
            if c in VOW and i and lo[i - 1] == "i":
                continue
            for s in {"a": "o", "o": "a", "u": "o", "e": "a", "y": "e", "ó": "a", "ę": "ą", "ą": "ę"}.get(c, ""):
                q = w[:i] + (s.upper() if w[i].isupper() else s) + w[i + 1:]
                if not BAD.search(q):
                    return q
        return "!" + w[1:]
    out.sort(key=lambda t: (t[0], zlib.crc32(t[1].encode())))
    return out[0][1]


def place(n):
    ps = re.split(r"([ \-/]+)", n)
    for i, p in enumerate(ps):
        if len(p) > 2 and p not in GENERIC and p[0].isupper():
            ps[i] = word(p); return "".join(ps)
    i = max(range(0, len(ps), 2), key=lambda i: len(ps[i]))
    ps[i] = word(ps[i]) if len(ps[i]) > 2 else ps[i]
    return "".join(ps)


def powiat(a):
    return word(a) if a[:1].isupper() else word(a[:1].upper() + a[1:]).lower() if a else a


def street(n, known=()):
    """Ulica od nazwy miasta (Ciechanowska) idzie za miastem, a droga nazwana jak wies za wsia. Pozostale ulice bez zmian."""
    if n in PLAIN:
        return n
    if n in known:
        return place(n)
    return re.sub(r"\w+", lambda m: next((b + m[0][len(a):] for rx, a, b in STEMS if re.match(rx, m[0])), m[0]), n)


def rename(meta):
    known = {p[0] for p in meta["places"]}
    for k in ("name", "gen", "loc"):
        meta[k] = place(meta[k])
    meta["places"] = [[place(p[0])] + p[1:] for p in meta["places"]]
    meta["gminas"] = [g if not g else [place(g[0]), powiat(g[1])] for g in meta["gminas"]]
    osiedle = lambda n: "Osiedle " + place(n[8:]) if n.startswith("Osiedle ") and n[8:] in known else place(n) if n.split("-")[0] in known else street(n, known)  # noqa: E731
    meta["labels"] = [[osiedle(l[0])] + l[1:] for l in meta["labels"]]
    meta["names"] = [street(n, known) for n in meta["names"]]
    for q in (meta["poi"].get("office", []) if isinstance(meta["poi"], dict) else [q for q in meta["poi"] if q[0] == "office"]):
        if isinstance(q[-1], str):                   # nazwy prawdziwych urzedow nie sa potrzebne
            q[-1] = ""
    meta["fict"] = 1
    return meta


if __name__ == "__main__":
    for f in sorted(glob.glob("data/regions/*.bin")):
        b = open(f, "rb").read(); n = struct.unpack("<I", b[4:8])[0]; h = json.loads(b[8:8 + n])
        if h.get("fict"):
            print(f, "juz przerobione"); continue
        j = json.dumps(rename(h), ensure_ascii=False, separators=(",", ":")).encode()
        if "--dry" not in sys.argv:
            open(f, "wb").write(b[:4] + struct.pack("<I", len(j)) + j + b[8 + n:])
        print(f, h["name"], len(h["places"]))
