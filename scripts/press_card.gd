extends RefCounted
## Rysuje notke prasowa na HUD-zie: portal, konto spolecznosciowe, zdjecie z hasztagami albo wycinek z gazety.
## full: widok w archiwum (cala tresc i komentarz), bez full: karta w czasie gry.

const FONT_D: Font = preload("res://fonts/Anton-Regular.ttf")
const HEROES_TEX: Texture2D = preload("res://textures/heroes.webp")
const PHOTO := Vector2(116, 87)
const PAPER := Color("#efe6d0")
const INK := Color("#1a1a1c")


## Uklad: rozmiary czcionek, linie i wysokosc karty o szerokosci w.
static func layout(hud, s: Dictionary, w: float, full := false) -> Dictionary:
	var k := 1.25 if full else 1.0
	var ph := PHOTO * k
	if s["m"] == "ig":
		ph = Vector2(92, 92) * k
	var tw := w - ph.x - 40.0
	var fh := int((22 if s["m"] != "gaz" else 24) * k)
	var ft := int(14 * k)
	var H: PackedStringArray = _wrap(s["h"], fh, tw, FONT_D if s["m"] == "gaz" else hud.font)
	var T: PackedStringArray = _wrap(s["t"], ft, tw, hud.font)
	var top := 27.0 * k
	var body := maxf(ph.y, H.size() * fh * 1.18 + T.size() * ft * 1.28 + 4.0)
	var X: PackedStringArray = _wrap(foot(s), int(13 * k), w - 28.0, hud.font)
	if not full and X.size() > 1:
		X = PackedStringArray([_cut(foot(s), int(13 * k), w - 28.0, hud.font)])
	return {"k": k, "ph": ph, "fh": fh, "ft": ft, "H": H, "T": T, "X": X, "top": top, "h": top + 8.0 + body + 6.0 + X.size() * 17.0 * k + 8.0, "body": body}


static func foot(s: Dictionary) -> String:
	match s["m"]:
		"ig": return s["x"]
		"gaz": return "W numerze: " + String(s["x"])
	return "%s: %s" % [s["nick"], s["x"]]


static func _wrap(t: String, fs: int, w: float, f: Font) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in t.split(" "):
		var q := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out.append(line)
			line = word
		else:
			line = q
	out.append(line)
	return out


static func _cut(t: String, fs: int, w: float, f: Font) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 4 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.left(-1)
	return t.strip_edges() + "…"


static func draw(hud, s: Dictionary, p: Vector2, w: float, full := false, hint := "") -> void:
	var L := layout(hud, s, w, full)
	var r := Rect2(p, Vector2(w, L["h"]))
	var shot: Texture2D = hud.game.press.shots.get(int(s.get("nr", -1)))
	match s["m"]:
		"www": _www(hud, s, r, L, shot, hint)
		"fb": _fb(hud, s, r, L, shot, hint)
		"ig": _ig(hud, s, r, L, shot, hint)
		"gaz": _gaz(hud, s, r, L, shot, hint)


static func _text(hud, L: Dictionary, x: float, y: float, ch: Color, ct: Color, f: Font) -> void:
	for l in L["H"]:
		y += L["fh"] * 1.18
		hud._t(l, Vector2(x, y - L["fh"] * 0.22), L["fh"], ch, 0, f)
	y += 3.0
	for l in L["T"]:
		y += L["ft"] * 1.28
		hud._t(l, Vector2(x, y - 3.0), L["ft"], ct)


static func _foot(hud, L: Dictionary, r: Rect2, c: Color, line := Color(0, 0, 0, 0.12)) -> void:
	var y: float = r.end.y - 8.0 - L["X"].size() * 17.0 * L["k"]
	hud.draw_line(Vector2(r.position.x + 12, y), Vector2(r.end.x - 12, y), line, 1.0)
	for i in L["X"].size():
		hud._t(L["X"][i], Vector2(r.position.x + 14, y + (i + 1) * 17.0 * L["k"] - 2.0), int(13 * L["k"]), c)


## Portal: kolorowy pasek z nazwa, zdjecie, tytul, zajawka i komentarz.
static func _www(hud, s: Dictionary, r: Rect2, L: Dictionary, shot: Texture2D, hint: String) -> void:
	var k: float = L["k"]
	hud._plate(r, Color("#fbfbf9"), 9, Color(INK, 0.9), 2)
	var bar := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, L["top"] - 2))
	hud.draw_rect(bar, Color(s["col"]))
	hud._t(s["out"], bar.position + Vector2(12, 19 * k), int(16 * k), Color.WHITE, 0, FONT_D)
	var tag: String = {"wybuch": "NA SYGNALE", "poscig": "NA ŻYWO", "nokaut": "KRONIKA", "nokaut_sluzby": "KRONIKA", "kradziez": "KRONIKA", "gol": "SPORT", "mecz": "SPORT", "wybory": "PILNE", "bezdlugu": "PILNE", "manifa": "UTRUDNIENIA"}.get(s["kind"], "Z OSTATNIEJ CHWILI")
	var x: float = bar.position.x + 24 + hud._w(s["out"], int(16 * k), FONT_D)
	hud._plate(Rect2(x, bar.position.y + 5 * k, hud._w(tag, int(11 * k)) + 12, 16 * k), Color(1, 1, 1, 0.22), 3)
	hud._t(tag, Vector2(x + 6, bar.position.y + 17 * k), int(11 * k), Color.WHITE)
	hud._t(hint if hint != "" else "dodano %d min temu" % s["ago"], Vector2(bar.end.x - 10, bar.position.y + 17 * k), int(12 * k), Color(1, 1, 1, 0.9), 2)
	var pr := Rect2(r.position + Vector2(12, L["top"] + 8), L["ph"])
	picture(hud, s, pr, shot)
	_text(hud, L, pr.end.x + 14, pr.position.y - 4, INK, Color("#4a4d52"), hud.font)
	_foot(hud, L, r, Color("#3f5a7a"))


## Wpis na tablicy: awatar, nazwa strony, tresc, reakcje i najlepszy komentarz.
static func _fb(hud, s: Dictionary, r: Rect2, L: Dictionary, shot: Texture2D, hint: String) -> void:
	var k: float = L["k"]
	hud._plate(r, Color("#f2f4f8"), 12, Color("#3a5a94"), 3)
	var c := r.position + Vector2(25 * k, 19 * k)
	hud.draw_circle(c, 12.5 * k, Color(s["col"]))
	hud._t(String(s["out"]).left(1), c + Vector2(0, 6 * k), int(16 * k), Color.WHITE, 1, FONT_D)
	hud._t(s["out"], c + Vector2(19 * k, 5 * k), int(15 * k), Color("#22406f"))
	var x: float = c.x + 29 * k + hud._w(s["out"], int(15 * k))
	hud._t("%d min  ·  publiczne" % s["ago"], Vector2(x, c.y + 5 * k), int(12 * k), Color("#6a7486"))
	if hint != "":
		hud._t(hint, Vector2(r.end.x - 12, c.y + 5 * k), int(12 * k), Color("#6a7486"), 2)
	var pr := Rect2(Vector2(r.end.x - L["ph"].x - 12, r.position.y + L["top"] + 8), L["ph"])
	picture(hud, s, pr, shot)
	_text(hud, L, r.position.x + 14, pr.position.y - 4, INK, Color("#3f444c"), hud.font)
	# reakcje przyklejone do rogu zdjecia
	var q := Vector2(pr.end.x - 8 * k, pr.end.y - 9 * k)
	var lab := str(int(s["n1"]))
	var lw: float = hud._w(lab, int(12 * k)) + 44 * k
	hud._plate(Rect2(q.x - lw, q.y - 10 * k, lw + 6, 20 * k), Color(1, 1, 1, 0.94), 10)
	for i in 3:
		var o := q + Vector2(-lw + (11 + i * 10) * k, 0)
		hud.draw_circle(o, 7.0 * k, Color.WHITE)
		hud.draw_circle(o, 6.0 * k, [Color("#e8b93a"), Color("#d8452e"), Color("#3f7fd9")][i])
		if i == 1:
			_heart(hud, o, 3.4 * k, Color.WHITE)
		else:                                                    # usmiech i kciuk w uproszczeniu
			hud.draw_arc(o + Vector2(0, -0.5), 3.0 * k, 0.3, PI - 0.3, 8, INK if i == 0 else Color.WHITE, 1.4)
	hud._t(lab, Vector2(q.x, q.y + 4 * k), int(12 * k), Color("#3f444c"), 2)
	_foot(hud, L, r, Color("#22406f"))


## Kwadratowe zdjecie z lewej, podpis i hasztagi na ciemnym tle.
static func _ig(hud, s: Dictionary, r: Rect2, L: Dictionary, shot: Texture2D, hint: String) -> void:
	var k: float = L["k"]
	hud._plate(r, Color("#141518"), 12, Color(s["col"]), 3)
	var pr := Rect2(r.position + Vector2(12, L["top"] + 8), L["ph"])
	var c := r.position + Vector2(25 * k, 19 * k)
	for i in 3:                                                # pierscien relacji
		hud.draw_arc(c, 12.0 * k, TAU * i / 3.0, TAU * (i + 1) / 3.0, 12, [Color("#f0a040"), Color("#e0508a"), Color("#8a5ae0")][i], 3.0, true)
	hud.draw_circle(c, 8.5 * k, Color(s["col"]).darkened(0.25))
	hud._t(String(s["out"]).left(1), c + Vector2(0, 5 * k), int(13 * k), Color.WHITE, 1, FONT_D)
	hud._t(s["out"], c + Vector2(19 * k, 5 * k), int(15 * k), Color.WHITE)
	hud._t(hint if hint != "" else "%d min" % s["ago"], Vector2(r.end.x - 12, c.y + 5 * k), int(12 * k), Color(1, 1, 1, 0.6), 2)
	picture(hud, s, pr, shot)
	_text(hud, L, pr.end.x + 14, pr.position.y - 4, Color.WHITE, Color(1, 1, 1, 0.78), hud.font)
	var y: float = pr.end.y - 8 * k
	_heart(hud, Vector2(pr.end.x + 22 * k, y), 7.0 * k, Color("#ff4a6a"))
	hud._t("%d polubień" % s["n1"], Vector2(pr.end.x + 36 * k, y + 5 * k), int(13 * k), Color.WHITE)
	_foot(hud, L, r, Color("#8fb8ff"), Color(1, 1, 1, 0.14))


## Wycinek z gazety: krzywo, z winieta, podwojna linia, szarym zdjeciem i postrzepionym dolem.
static func _gaz(hud, s: Dictionary, r: Rect2, L: Dictionary, shot: Texture2D, hint: String) -> void:
	var k: float = L["k"]
	var a := -0.012
	var ctr := r.get_center()
	hud.draw_set_transform(ctr - ctr.rotated(a), a)
	for pass_ in 2:                                            # cien i papier
		var o := Vector2(4, 5) if pass_ == 0 else Vector2.ZERO
		var pts := PackedVector2Array([r.position + o, Vector2(r.end.x, r.position.y) + o])
		var n := 30
		for i in n + 1:
			pts.append(Vector2(r.end.x - r.size.x * i / n, r.end.y - 2.0 + [0.0, 4.0, 1.0, 5.0, 2.0][(i * 7) % 5]) + o)
		hud.draw_colored_polygon(pts, Color(0, 0, 0, 0.45) if pass_ == 0 else PAPER)
	hud.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.52, 0), Vector2(1.5, r.size.y - 4)), Color(0.4, 0.35, 0.25, 0.10))
	var y: float = r.position.y + 21 * k
	hud._t(s["out"], Vector2(r.position.x + 14, y), int(20 * k), Color(s["col"]), 0, FONT_D)
	hud._t(hint if hint != "" else "nr %d  ·  cena 4,20 zł  ·  ukazuje się, gdy jest papier" % (300 + int(s["day"])), Vector2(r.end.x - 14, y - 2), int(12 * k), Color(INK, 0.75), 2)
	hud.draw_line(Vector2(r.position.x + 12, y + 5), Vector2(r.end.x - 12, y + 5), INK, 2.0)
	hud.draw_line(Vector2(r.position.x + 12, y + 8), Vector2(r.end.x - 12, y + 8), INK, 0.8)
	var pr := Rect2(Vector2(r.end.x - L["ph"].x - 14, r.position.y + L["top"] + 9), L["ph"])
	picture(hud, s, pr, shot, true)
	_text(hud, L, r.position.x + 14, pr.position.y - 4, INK, Color("#3a3630"), FONT_D)
	_foot(hud, L, r, Color("#5a2a1a"), Color(INK, 0.5))
	hud.draw_set_transform(Vector2.ZERO)


static func _heart(hud, c: Vector2, r: float, col: Color) -> void:
	hud.draw_circle(c + Vector2(-r * 0.48, -r * 0.2), r * 0.55, col)
	hud.draw_circle(c + Vector2(r * 0.48, -r * 0.2), r * 0.55, col)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.98, 0), c + Vector2(r * 0.98, 0), c + Vector2(0, r * 1.05)]), col)


# ------------------------------------------------------------------ zdjecia
## Zdjecie z miejsca zdarzenia, portret z paskiem na oczach albo rysunek.
static func picture(hud, s: Dictionary, r: Rect2, shot: Texture2D, gray := false) -> void:
	hud.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.55))
	if shot != null:
		var sr := Rect2(Vector2.ZERO, shot.get_size())
		if r.size.x / r.size.y < 1.2:                            # kwadrat
			sr = Rect2(40, 0, 240, 240)
		hud.draw_texture_rect_region(shot, r, sr)
	elif s["pic"] == "gracz" and hud.game.HeroesScript.ORDER.has(s.get("hero", "")):
		var i: int = hud.game.HeroesScript.ORDER.find(s["hero"])
		var sh := 384.0 * r.size.y / r.size.x
		var src := Rect2((i % 5) * 384.0, (i / 5) * 480.0 + minf(60.0, 480.0 - sh), 384.0, sh)
		hud.draw_texture_rect_region(HEROES_TEX, r, src)
		var ey := r.position.y + (0.415 * 480.0 - minf(60.0, 480.0 - sh)) / sh * r.size.y
		hud.draw_rect(Rect2(r.position.x + r.size.x * 0.27, ey - r.size.y * 0.065, r.size.x * 0.46, r.size.y * 0.13), Color.BLACK)
	else:
		_drawing(hud, s["pic"], r)
	if gray:                                                   # druk: szarosc i raster
		hud.draw_rect(r, Color(0.62, 0.58, 0.48, 0.42))
		for j in int(r.size.y / 4.0):
			hud.draw_line(Vector2(r.position.x, r.position.y + j * 4.0), Vector2(r.end.x, r.position.y + j * 4.0), Color(0.1, 0.08, 0.05, 0.16), 1.0)
	var by: String = s["by"]
	var fs := int(9 * r.size.y / 87.0)
	hud.draw_rect(Rect2(r.position.x, r.end.y - fs * 1.5, r.size.x, fs * 1.5), Color(0, 0, 0, 0.6))
	hud._t(_cut(by, fs, r.size.x - 8.0, hud.font), Vector2(r.position.x + 4, r.end.y - fs * 0.4), fs, Color(1, 1, 1, 0.9))


static func _drawing(hud, pic: String, r: Rect2) -> void:
	var c := r.get_center() + Vector2(0, -4)
	var u := r.size.y / 100.0
	var bg: Color = {"ogien": Color("#3a1a14"), "noc": Color("#101a30"), "deszcz": Color("#5a6a78"), "radar": Color("#7fa8c0"), "kasa": Color("#2f5a3f"), "pilka": Color("#3f7a35"), "tlum": Color("#b8a888"), "wykres": Color("#f0ede2"), "stempel": Color("#e4ddc8")}.get(pic, Color("#8fa3ad"))
	hud.draw_rect(r, bg)
	match pic:
		"auto":                                                  # pusty obrys na parkingu
			hud.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color("#5a5f66"))
			hud._plate(Rect2(c + Vector2(-40, 0) * u, Vector2(80, 22) * u), Color("#c43c3c"), int(6 * u))
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 1) * u, c + Vector2(-16, -16) * u, c + Vector2(14, -16) * u, c + Vector2(26, 1) * u]), Color("#26333f"))
			for x in [-23, 23]:
				hud.draw_circle(c + Vector2(x, 23) * u, 9 * u, Color("#15181c"))
				hud.draw_circle(c + Vector2(x, 23) * u, 4 * u, Color("#9aa0a8"))
			hud._t("?", c + Vector2(0, -20) * u, int(26 * u), Color.WHITE, 1, FONT_D, 4)
		"ogien":
			for q in [[34, "#d8452e"], [24, "#f08a2a"], [14, "#ffe066"]]:
				var h: float = q[0]
				hud.draw_circle(c + Vector2(0, 30 - h * 0.7) * u, h * 0.8 * u, Color(q[1]))
				hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.7, 26 - h * 0.7) * u, c + Vector2(h * 0.7, 26 - h * 0.7) * u, c + Vector2(h * 0.15, 20 - h * 2.0) * u]), Color(q[1]))
		"radar":
			hud.draw_rect(Rect2(c + Vector2(-4, 0) * u, Vector2(8, 53) * u), Color("#6a7078"))
			hud._plate(Rect2(c + Vector2(-20, -34) * u, Vector2(40, 46) * u), Color("#f2c200"), int(4 * u))
			hud.draw_circle(c + Vector2(0, -16) * u, 12 * u, Color("#15181c"))
			hud.draw_circle(c + Vector2(4, -20) * u, 3.5 * u, Color.WHITE)
		"kasa":
			for i in 3:
				hud._plate(Rect2(c + Vector2(-36 + i * 5, -14 - i * 9) * u, Vector2(66, 34) * u), Color("#a8c8a0").darkened(0.12 * (2 - i)), int(3 * u), Color("#4a6a4a"), 1)
			hud._t("zł", c + Vector2(6, -4) * u, int(24 * u), Color("#2f5a3f"), 1, FONT_D)
		"wykres":
			var p := PackedVector2Array()
			for i in 7:
				p.append(c + Vector2(-48 + i * 16, 30 - pow(i, 1.9) * 2.1) * u)
			hud.draw_polyline(p, Color("#d8322c"), 4.0 * u)
			hud.draw_line(c + Vector2(-54, 36) * u, c + Vector2(56, 36) * u, Color("#15181c"), 2.0)
			hud._t("DŁUG", c + Vector2(-28, -16) * u, int(18 * u), Color("#15181c"), 1, FONT_D)
		"tlum":
			for i in 11:
				var q := c + Vector2(-56 + (i * 11.2), 26 + (i % 3) * 7) * u
				hud.draw_circle(q + Vector2(0, -16) * u, 7 * u, Color("#e0b088").darkened(0.08 * (i % 3)))
				hud._plate(Rect2(q + Vector2(-9, -10) * u, Vector2(18, 40) * u), [Color("#c0392b"), Color("#2f6fb5"), Color("#3d8b5a"), Color("#7a4aa0")][i % 4], int(5 * u))
			hud._plate(Rect2(c + Vector2(-34, -38) * u, Vector2(68, 24) * u), Color("#f4f1e6"), int(2 * u), Color("#15181c"), 2)
			hud._t("NIE!", c + Vector2(0, -20) * u, int(17 * u), Color("#d8322c"), 1, FONT_D)
		"roboty":
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -40) * u, c + Vector2(46, 34) * u, c + Vector2(-46, 34) * u]), Color("#d8322c"))
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -26) * u, c + Vector2(34, 27) * u, c + Vector2(-34, 27) * u]), Color("#ffc20e"))
			hud.draw_circle(c + Vector2(4, -6) * u, 5 * u, Color("#15181c"))
			hud.draw_line(c + Vector2(2, 0) * u, c + Vector2(-6, 22) * u, Color("#15181c"), 6 * u)
			hud.draw_line(c + Vector2(4, 2) * u, c + Vector2(20, 18) * u, Color("#15181c"), 4 * u)
		"deszcz":
			hud.draw_circle(c + Vector2(-16, -14) * u, 18 * u, Color("#c9d2d8"))
			hud.draw_circle(c + Vector2(12, -18) * u, 22 * u, Color("#dfe6ea"))
			for i in 9:
				var q := c + Vector2(-44 + i * 11, 12 + (i % 3) * 9) * u
				hud.draw_line(q, q + Vector2(-4, 12) * u, Color("#8fc3ff"), 2.4 * u)
		"noc":
			hud.draw_circle(c + Vector2(28, -22) * u, 13 * u, Color("#f4e8b0"))
			hud.draw_circle(c + Vector2(34, -26) * u, 11 * u, Color("#101a30"))
			for i in 5:
				var h := [34, 48, 28, 42, 36][i] as int
				hud.draw_rect(Rect2(c + Vector2(-66 + i * 27, 50 - h) * u, Vector2(24, h) * u), Color("#23304a"))
				hud.draw_rect(Rect2(c + Vector2(-60 + i * 27, 58 - h) * u, Vector2(5, 6) * u), Color("#ffe08a"))
		"kubek":
			hud._plate(Rect2(c + Vector2(-22, -14) * u, Vector2(40, 44) * u), Color("#f4f1e6"), int(5 * u))
			hud.draw_arc(c + Vector2(20, 6) * u, 11 * u, -PI * 0.5, PI * 0.5, 14, Color("#f4f1e6"), 5 * u)
			for x in [-12, 0, 12]:
				hud.draw_arc(c + Vector2(x, -24) * u, 6 * u, PI * 0.5, PI * 1.5, 8, Color(1, 1, 1, 0.75), 2.4 * u)
		"pilka":
			hud.draw_circle(c, 30 * u, Color("#f8f8f4"))
			for i in 6:
				hud.draw_circle(c + (Vector2.ZERO if i == 5 else Vector2.from_angle(TAU * i / 5.0 - PI * 0.5) * 24 * u), (9.0 if i == 5 else 6.0) * u, Color("#15181c"))
		"stempel":
			hud.draw_arc(c, 34 * u, 0, TAU, 40, Color("#c8372d"), 4 * u, true)
			hud.draw_arc(c, 27 * u, 0, TAU, 40, Color("#c8372d"), 1.5 * u, true)
			hud._t("ZAŁATWIONE", c + Vector2(0, 6) * u, int(15 * u), Color("#c8372d"), 1, FONT_D)
		"golab":
			hud.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.78), Vector2(r.size.x, r.size.y * 0.22)), Color("#a09a8c"))
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-46, 2) * u, c + Vector2(-20, -8) * u, c + Vector2(-16, 14) * u]), Color("#5a6478"))
			hud.draw_circle(c + Vector2(-4, 6) * u, 20 * u, Color("#8f9ab0"))
			hud.draw_circle(c + Vector2(16, -14) * u, 11 * u, Color("#5a7a72"))
			hud.draw_circle(c + Vector2(19, -16) * u, 2.6 * u, Color("#ff9a3a"))
			hud.draw_colored_polygon(PackedVector2Array([c + Vector2(26, -16) * u, c + Vector2(37, -12) * u, c + Vector2(26, -9) * u]), Color("#e8a03a"))
			for x in [-6, 4]:
				hud.draw_line(c + Vector2(x, 24) * u, c + Vector2(x, 36) * u, Color("#d8705a"), 2.6 * u)
		_:                                                       # nieznany sprawca
			hud.draw_circle(c + Vector2(0, -10) * u, 18 * u, Color("#3a4048"))
			hud._plate(Rect2(c + Vector2(-30, 10) * u, Vector2(60, 43) * u), Color("#3a4048"), int(14 * u))
			hud.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), bg)
			hud._t("?", c + Vector2(0, -1) * u, int(26 * u), Color.WHITE, 1, FONT_D)
