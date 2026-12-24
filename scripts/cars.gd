extends RefCounted
## Samochody: typy (LIST), zmyslone marki (BRANDS) i proceduralne nadwozia. Nowy typ = jeden wiersz w LIST i galaz w build().
## Model = typ + marka: ta sama para ma zawsze te sama nazwe, proporcje, przod, swiatla i osiagi (_design).
## Egzemplarze roznia sie lakierem, dachem, dodatkami i stanem blacharki.
## Konwencja: auto patrzy w kierunku -Z, poczatek ukladu na ziemi, jednostka = kafel (przed skala do realnej dlugosci).

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")

## n nazwa, c klasa (os osobowe, dos dostawcze, cie ciezkie, rol rolnicze, slu sluzby, jed jednoslady),
## d [dlugosc, szerokosc, maska, kabina], m realna dlugosc w metrach, p cena w warsztacie, w czestosc w ruchu,
## s [predkosc maks., przyspieszenie, przyczepnosc, skret, wytrzymalosc, masa, teren (0 = asfalt, 1 = pole)]
const LIST := [
	{"n": "Mikrus", "c": "os", "d": [1.10, 0.56, 0.26, 0.50], "m": 3.1, "p": 260, "w": 8, "s": [8.0, 4.2, 6.5, 3.2, 60, 0.6, 0.0]},
	{"n": "Hatchback", "c": "os", "d": [1.25, 0.62, 0.30, 0.62], "m": 3.9, "p": 420, "w": 17, "s": [10.5, 5.4, 7.0, 3.0, 80, 0.9, 0.0]},
	{"n": "Sedan", "c": "os", "d": [1.55, 0.66, 0.38, 0.62], "m": 4.6, "p": 560, "w": 16, "s": [12.0, 6.0, 7.0, 2.8, 90, 1.0, 0.0]},
	{"n": "Kombi", "c": "os", "d": [1.62, 0.66, 0.36, 0.86], "m": 4.7, "p": 520, "w": 14, "s": [11.0, 5.4, 6.8, 2.7, 95, 1.1, 0.0]},
	{"n": "Terenówka", "c": "os", "d": [1.50, 0.72, 0.34, 0.80], "m": 4.5, "p": 760, "w": 7, "s": [11.0, 6.0, 7.0, 2.7, 130, 1.4, 0.8]},
	{"n": "Furgon", "c": "dos", "d": [1.70, 0.70, 0.28, 1.10], "m": 5.4, "p": 620, "w": 7, "s": [9.5, 4.4, 6.0, 2.4, 140, 1.7, 0.1]},
	{"n": "Pickup", "c": "dos", "d": [1.65, 0.70, 0.36, 0.44], "m": 5.3, "p": 600, "w": 6, "s": [10.5, 5.2, 6.2, 2.6, 120, 1.4, 0.5]},
	{"n": "Ciężarówka", "c": "cie", "d": [2.30, 0.76, 0.40, 0.34], "m": 8.5, "p": 900, "w": 4, "s": [8.0, 3.0, 5.5, 1.9, 230, 3.4, 0.0]},
	{"n": "Autobus", "c": "cie", "d": [2.90, 0.80, 0.0, 0.0], "m": 12.0, "p": 1100, "w": 3, "s": [7.8, 2.7, 5.5, 1.6, 260, 4.0, 0.0]},
	{"n": "Traktor", "c": "rol", "d": [1.30, 0.66, 0.5, 0.4], "m": 4.2, "p": 700, "w": 0, "s": [5.8, 4.2, 8.0, 2.8, 220, 2.4, 1.0]},
	{"n": "Radiowóz", "c": "slu", "d": [1.55, 0.66, 0.38, 0.62], "m": 4.7, "p": 300, "w": 0, "s": [13.0, 7.2, 8.0, 3.1, 130, 1.1, 0.1]},
	{"n": "Wóz straży", "c": "slu", "d": [1.25, 0.62, 0.30, 0.62], "m": 4.0, "p": 260, "w": 0, "s": [10.5, 5.8, 7.0, 3.1, 90, 0.8, 0.0]},
	{"n": "Opancerzony", "c": "slu", "d": [2.0, 0.86, 0.4, 0.6], "m": 6.6, "p": 1500, "w": 0, "s": [10.0, 5.0, 7.0, 2.2, 300, 3.0, 0.7]},
	{"n": "Hulajnoga", "c": "jed", "d": [0.42, 0.16, 0.1, 0.1], "m": 1.25, "p": 120, "w": 0, "s": [6.4, 5.6, 9.0, 4.0, 34, 0.25, 0.1]},
	{"n": "Rower", "c": "jed", "d": [0.56, 0.16, 0.1, 0.1], "m": 1.75, "p": 130, "w": 0, "s": [4.6, 3.0, 9.0, 4.0, 30, 0.2, 0.55]},
	# --- 15 i dalej: nowsza czesc floty
	{"n": "Kabriolet", "c": "os", "d": [1.42, 0.63, 0.42, 0.56], "m": 4.2, "p": 1150, "w": 2, "s": [11.8, 6.2, 7.4, 3.0, 75, 0.9, 0.0]},
	{"n": "Coupé", "c": "os", "d": [1.48, 0.67, 0.50, 0.58], "m": 4.4, "p": 1400, "w": 2, "s": [14.0, 8.0, 8.2, 3.2, 80, 1.0, 0.0]},
	{"n": "Limuzyna", "c": "os", "d": [2.20, 0.67, 0.42, 1.30], "m": 6.6, "p": 1700, "w": 1, "s": [11.0, 4.6, 6.2, 2.0, 150, 1.9, 0.0]},
	{"n": "Elektryk miejski", "c": "os", "d": [0.95, 0.55, 0.14, 0.66], "m": 2.7, "p": 480, "w": 4, "s": [7.4, 5.0, 7.5, 3.7, 45, 0.5, 0.0]},
	{"n": "Minivan", "c": "os", "d": [1.55, 0.67, 0.24, 1.08], "m": 4.6, "p": 540, "w": 7, "s": [10.6, 5.0, 6.6, 2.6, 110, 1.3, 0.05]},
	{"n": "SUV", "c": "os", "d": [1.52, 0.70, 0.36, 0.92], "m": 4.6, "p": 880, "w": 13, "s": [11.4, 5.8, 7.0, 2.7, 125, 1.4, 0.6]},
	{"n": "Wielki SUV", "c": "os", "d": [1.75, 0.76, 0.42, 1.04], "m": 5.2, "p": 1600, "w": 3, "s": [12.6, 6.8, 7.0, 2.6, 165, 1.8, 0.6]},
	{"n": "Klasyk", "c": "os", "d": [1.50, 0.61, 0.40, 0.58], "m": 4.4, "p": 820, "w": 4, "s": [9.6, 4.4, 5.4, 2.6, 105, 1.1, 0.05]},
	{"n": "Tuningowany gruz", "c": "os", "d": [1.36, 0.65, 0.34, 0.62], "m": 4.0, "p": 390, "w": 5, "s": [12.4, 6.8, 7.6, 3.2, 60, 0.8, 0.0]},
	{"n": "Taksówka", "c": "os", "d": [1.58, 0.66, 0.38, 0.64], "m": 4.7, "p": 500, "w": 5, "s": [11.8, 5.8, 7.0, 2.8, 95, 1.1, 0.0]},
	{"n": "Kurier", "c": "dos", "d": [1.95, 0.72, 0.30, 0.34], "m": 5.9, "p": 700, "w": 5, "s": [10.2, 5.0, 6.0, 2.4, 130, 1.7, 0.1]},
	{"n": "Chłodnia", "c": "dos", "d": [2.05, 0.74, 0.28, 0.36], "m": 6.2, "p": 780, "w": 2, "s": [9.0, 3.8, 5.6, 2.2, 160, 2.2, 0.0]},
	{"n": "Kamper", "c": "dos", "d": [2.20, 0.78, 0.26, 0.40], "m": 6.8, "p": 1300, "w": 2, "s": [8.6, 3.4, 5.0, 2.0, 130, 2.2, 0.05]},
	{"n": "Laweta", "c": "dos", "d": [2.35, 0.76, 0.28, 0.36], "m": 7.2, "p": 950, "w": 2, "s": [8.8, 3.4, 5.6, 2.0, 200, 2.6, 0.1]},
	{"n": "Wywrotka", "c": "cie", "d": [2.40, 0.82, 0.0, 0.46], "m": 7.6, "p": 1000, "w": 2, "s": [7.8, 3.0, 5.5, 1.9, 260, 3.8, 0.4]},
	{"n": "Śmieciarka", "c": "cie", "d": [2.75, 0.82, 0.0, 0.46], "m": 8.8, "p": 850, "w": 2, "s": [7.2, 2.8, 5.6, 1.8, 270, 4.0, 0.0]},
	{"n": "Betoniarka", "c": "cie", "d": [2.70, 0.82, 0.0, 0.46], "m": 8.6, "p": 1050, "w": 2, "s": [7.4, 2.7, 5.2, 1.8, 270, 4.2, 0.1]},
	{"n": "Cysterna", "c": "cie", "d": [2.80, 0.82, 0.0, 0.46], "m": 9.0, "p": 1000, "w": 2, "s": [7.6, 2.8, 5.0, 1.7, 220, 3.9, 0.0]},
	{"n": "Karetka", "c": "slu", "d": [1.90, 0.72, 0.28, 0.36], "m": 5.8, "p": 650, "w": 2, "s": [12.4, 6.0, 7.0, 2.6, 140, 1.8, 0.2]},
	{"n": "Gimbus", "c": "cie", "d": [2.40, 0.78, 0.0, 0.0], "m": 7.6, "p": 800, "w": 3, "s": [8.0, 3.0, 5.5, 1.9, 220, 3.2, 0.0]},
	{"n": "Wóz wyborczy", "c": "dos", "d": [1.70, 0.70, 0.28, 1.10], "m": 5.2, "p": 560, "w": 0, "s": [9.0, 4.2, 5.8, 2.4, 120, 1.7, 0.1]},
	{"n": "Food truck", "c": "dos", "d": [1.95, 0.77, 0.0, 0.0], "m": 6.0, "p": 900, "w": 1, "s": [7.6, 3.2, 5.4, 2.1, 150, 2.3, 0.0]},
	{"n": "Kombajn", "c": "rol", "d": [2.30, 1.02, 0.0, 0.0], "m": 7.5, "p": 1800, "w": 0, "s": [4.6, 3.2, 8.0, 2.2, 300, 4.2, 1.0]},
	{"n": "Karawan", "c": "os", "d": [1.82, 0.66, 0.38, 1.12], "m": 5.4, "p": 640, "w": 1, "s": [10.2, 4.4, 6.4, 2.4, 110, 1.5, 0.0]},
	{"n": "Plandeka", "c": "dos", "d": [2.10, 0.74, 0.28, 0.36], "m": 6.5, "p": 740, "w": 4, "s": [9.2, 3.9, 5.8, 2.2, 160, 2.3, 0.1]},
]

## Zmyslone marki: [nazwa, predkosc, przyspieszenie, przyczepnosc, wytrzymalosc, cena, przod 0-4, swiatla 0-3, linie maski 0-4, nos 0-2]
const BRANDS := [
	["Kormoran", 1.00, 1.00, 1.00, 1.00, 1.00, 0, 1, 0, 0], ["Zefir", 1.06, 1.05, 1.02, 0.90, 1.05, 1, 2, 3, 1], ["Bursztyn", 1.03, 0.98, 1.05, 1.08, 1.30, 2, 2, 1, 0],
	["Mazur", 0.93, 0.95, 0.96, 1.18, 0.85, 0, 0, 0, 2], ["Orlik", 1.02, 1.08, 1.04, 0.88, 0.95, 3, 0, 2, 1], ["Żmija", 1.10, 1.14, 1.08, 0.86, 1.35, 4, 3, 3, 1],
	["Bałtyk", 0.98, 0.96, 1.00, 1.06, 0.95, 1, 1, 4, 0], ["Jantar", 1.05, 1.02, 1.04, 1.00, 1.20, 2, 3, 1, 0], ["Wiarus", 0.92, 0.94, 0.94, 1.25, 0.80, 0, 0, 0, 2],
	["Kaszub", 0.96, 1.00, 0.98, 1.10, 0.90, 3, 1, 4, 0], ["Perkoz", 0.95, 0.96, 1.02, 0.95, 0.80, 1, 0, 4, 1], ["Grzmot", 1.08, 1.12, 0.96, 1.00, 1.15, 4, 1, 2, 2],
	["Kurpik", 0.94, 0.98, 1.00, 1.05, 0.78, 3, 0, 0, 1], ["Halny", 1.04, 1.06, 1.06, 0.96, 1.10, 1, 3, 3, 1], ["Dzięcioł", 0.97, 0.92, 0.98, 1.02, 0.75, 0, 2, 4, 0],
	["Lawina", 1.07, 1.08, 0.92, 1.04, 1.12, 2, 1, 2, 2],
]
const LINES := {
	"os": ["Pestka", "Wicher", "Rosa", "Prestiż", "Iskra", "Gracja", "Zorza", "Junior", "Komfort", "Rarytas", "Pokusa", "Sprint", "Perła", "Tango", "Awans", "Kaprys"],
	"dos": ["Tragarz", "Mrówka", "Pakunek", "Towar", "Osiłek", "Dostawa", "Kufer", "Wół"],
	"cie": ["Mocarz", "Atlas", "Tur", "Ładunek", "Goliat", "Kolos"],
	"rol": ["Skiba", "Rżysko", "Bruzda", "Snopek"],
}
const COLORS := ["#c43c3c", "#3c6ec4", "#e0c33a", "#d8d8d0", "#2b2f33", "#7a7d80", "#3caa6a", "#8a4a2a", "#e8761f", "#5a3b8a", "#9fb4c4", "#a8a090", "#6b1f2a",
	"#f2f2ee", "#17191c", "#b9bec4", "#1d3a6b", "#0f5a4a", "#c9b48a", "#7fc4c9", "#d98aa6", "#4a5a2f", "#a33b1c", "#5f7f9a"]
const COMMON := [3, 4, 5, 10, 13, 14, 15, 16]          # nudne lakiery: polowa parkingu
const RETRO := ["#e6d9b8", "#b5482e", "#5c8f8a", "#d8b04a", "#6f8f5a", "#8c2f2f", "#a9c4d2", "#7a5a3a"]
const FLASH := ["#f4f4f2", "#101113", "#c9a227", "#b0122a", "#3a1a5a", "#1fd0c0"]
const RUST := ["#7a4526", "#93552c", "#5e3a26"]


static func two_wheels(b: int) -> bool:
	return b == 13 or b == 14


## Zwykle auto z ulicy: da sie je zaparkowac pod blokiem i kupic od wlasciciela.
static func common(b: int) -> bool:
	return LIST[b]["c"] == "os" or b == 5 or b == 6 or b == 25


## Auta, na ktore leca blachary i ktore kupuja nuworysze.
static func classy(b: int) -> bool:
	return b in [2, 3, 4, 6, 15, 16, 17, 20, 21, 22]


static func info(b: int) -> Dictionary:
	return LIST[b]


## Losowy typ do ruchu ulicznego. Pora i okolica maja znaczenie: smieciarka rano, gimbus przed dzwonkiem, kombajn za miastem.
static func pick(rng: RandomNumberGenerator, hour := 12.0, weekday := 2, rural := false, rain := 0.0) -> int:
	var ws := PackedFloat32Array()
	var tot := 0.0
	var work := weekday < 6 and hour > 5.5 and hour < 18.0
	for i in LIST.size():
		var w := float(LIST[i]["w"])
		match i:
			15:
				w *= 0.0 if rain > 0.3 else 1.0
			24:
				w *= 0.3 if rural else 1.0 if hour > 6.0 and hour < 20.0 else 2.5
			25, 26, 39:
				w *= 1.0 if work else 0.2
			28, 29, 31:
				w *= 1.0 if work else 0.0
			30:
				w *= 3.0 if weekday < 6 and hour > 5.0 and hour < 10.0 else 0.0
			34:
				w *= 3.0 if weekday < 5 and (hour > 6.4 and hour < 8.4 or hour > 13.0 and hour < 16.0) else 0.0
			36:
				w *= 1.0 if hour > 9.0 and hour < 22.0 and not rural else 0.0
			7, 8:
				w *= 1.0 if hour > 4.5 and hour < 22.5 else 0.3
		ws.append(w)
		tot += w
	var r := rng.randf() * tot
	for i in ws.size():
		r -= ws[i]
		if r < 0.0:
			return i
	return 1


## Zwykle auto do zaparkowania przy krawezniku.
static func pick_parked(rng: RandomNumberGenerator) -> int:
	for t in 12:
		var b := pick(rng)
		if common(b) and b != 17 and b != 38:
			return b
	return 1


# ------------------------------------------------------------------ pomocnicze
static func _c(h: String, a := 1.0) -> Color:
	var c := Color.html(h)
	c.a = a
	return c


static func _tone(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


## Plaski prostokat widoczny z gory.
static func _top(mb, x0: float, x1: float, z0: float, z1: float, y: float, c: Color) -> void:
	mb.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), c, Vector3.UP)


## Plaska kreska z punktu a do b (x, z) o szerokosci w.
static func _line(mb, a: Vector2, b: Vector2, w: float, y: float, c: Color) -> void:
	var n := (b - a).normalized().orthogonal() * w * 0.5
	mb.quad(Vector3(a.x - n.x, y, a.y - n.y), Vector3(b.x - n.x, y, b.y - n.y), Vector3(b.x + n.x, y, b.y + n.y), Vector3(a.x + n.x, y, a.y + n.y), c, Vector3.UP)


## Kanciasty klocek mimo zaokraglonych nadwozi (tanszy: 24 wierzcholki zamiast setki).
static func _hard(mb, p: Vector3, s: Vector3, c: Color) -> void:
	var k: float = mb.soft
	mb.soft = 0.0
	mb.box(p, s, c)
	mb.soft = k


## Cechy modelu: zawsze te same dla pary typ + marka.
static func _design(b: int, brand: int) -> Dictionary:
	var B: Array = BRANDS[brand]
	var r := RandomNumberGenerator.new()
	r.seed = b * 977 + brand * 7919 + 13
	var c: String = LIST[b]["c"]
	var own: bool = c != "slu" and c != "jed"
	var nm: String = LIST[b]["n"]
	if own:
		var L: Array = LINES[c]
		nm = "%s %s %s" % [nm, B[0], L[(brand * 5 + b * 3) % L.size()]]
	elif c == "slu":
		nm = "%s %s" % [nm, B[0]]
	return {"name": nm, "own": own, "grille": B[6], "lights": B[7], "hood": B[8], "nose": B[9],
		"len": r.randf_range(0.95, 1.06) if own else 1.0, "wid": r.randf_range(0.97, 1.03) if own else 1.0,
		"cab": r.randf_range(-0.035, 0.035) if own else 0.0, "fs": r.randf_range(0.07, 0.15), "rs": r.randf_range(-0.03, 0.05), "inset": r.randf_range(0.065, 0.095)}


static func _paint(b: int, rng: RandomNumberGenerator, flash: bool) -> Color:
	var pal := COLORS
	match b:
		8: pal = ["#e8e4da", "#d9d4c8", "#c43c3c", "#3c6ec4", "#e0a43a", "#3d8b5a"]
		9: pal = ["#c0392b", "#3f7a35", "#2f6fb5", "#e0a43a"]
		10: pal = ["#dfe3e8"]
		11: pal = ["#e9e7dc"]
		12: pal = ["#55603a"]
		22: pal = RETRO
		23: pal = ["#e8d21f", "#e8761f", "#3fd03a", "#8a2fc0", "#1f6fe8", "#17191c", "#e8509a"]
		24: pal = ["#f2c200", "#f4f4f0", "#f2c200", "#2b2f33"]
		25: pal = ["#5a3420", "#f2c200", "#d8322c", "#e8e4da", "#3d8b5a", "#e8761f"]
		26, 27: pal = ["#f2f2ee", "#e6e2d6", "#dfe6ea"]
		28: pal = ["#f2b200", "#e8761f", "#f2f2ee", "#c43c3c"]
		29, 31, 32: pal = ["#e8761f", "#c43c3c", "#f2f2ee", "#2f6fb5", "#3f7a35", "#f2c200"]
		30: pal = ["#e8761f", "#3f7a35", "#f2f2ee"]
		33: pal = ["#f2d21f", "#f4f4f0"]
		34: pal = ["#ee7a1a"]
		36: pal = ["#d8452e", "#e8b93a", "#3f9a9a", "#d98aa6", "#4a5a78"]
		37: pal = ["#3f7a35", "#c0392b", "#e0b43a"]
		38: pal = ["#101113", "#17191c", "#3a3a40"]
		_:
			if flash:
				pal = FLASH
			elif rng.randf() < 0.5:
				return _c(COLORS[COMMON[rng.randi() % COMMON.size()]])
	return _c(pal[rng.randi() % pal.size()])


# ------------------------------------------------------------------ budowa
## opt: brand (numer marki), flash (auto na pokaz: zloto, chrom, krzykliwy lakier). Zwraca {mesh, length, width, scale, name, brand, spec}.
static func build(b: int, rng: RandomNumberGenerator, paint := Color(0, 0, 0, 0), opt := {}) -> Dictionary:
	var brand: int = opt.get("brand", rng.randi() % BRANDS.size())
	var flash: bool = opt.get("flash", false)
	var D := _design(b, brand)
	var d: Array = LIST[b]["d"]
	var L: float = d[0] * D["len"]
	var W: float = d[1] * D["wid"]
	var col := _paint(b, rng, flash)
	if paint.a > 0.0 and not b in [10, 11, 12, 33]:
		col = paint
	var mb := MeshBuilder.new()
	if two_wheels(b):
		_two(mb, b, rng, L)
	else:
		mb.soft = 0.17
		if b != 9 and b != 37:                                 # kola: ciezkie maja z tylu dwie osie
			var heavy: bool = LIST[b]["c"] == "cie"
			var ax := [-L * 0.30, L * 0.30] if not heavy else [-L * 0.36, L * 0.22, L * 0.34]
			for sx in [-1.0, 1.0]:
				for zz in ax:
					mb.box(Vector3(sx * (W * 0.5 - 0.02), 0.085, zz), Vector3(0.10, 0.17, 0.21), _c("#17181a"))
		match b:
			5, 35: _van(mb, b, rng, D, L, W, col)
			6: _pickup(mb, rng, D, L, W, d, col)
			7, 25, 26, 27, 28, 33, 39: _box_truck(mb, b, rng, D, L, W, col)
			8, 34: _bus(mb, b, rng, L, W, col)
			9: _tractor(mb, L, W, col)
			12: _armour(mb, L, W, col)
			29, 30, 31, 32: _lorry(mb, b, rng, L, W, col)
			36: _food(mb, rng, L, W, col)
			37: _combine(mb, L, W, col)
			_: _car(mb, b, rng, D, L, W, d, col, flash)
		if b != 37:
			_ends(mb, b, D, L, W)
	var k := 1.0
	if ScaleCfg.REAL_CARS:
		k = ScaleCfg.m(float(LIST[b]["m"]) * D["len"]) / L
	return {"mesh": mb.to_mesh(), "length": L * k, "width": W * k, "scale": k, "name": D["name"], "brand": brand, "spec": spec(b, brand)}


## Osiagi modelu: baza typu razy charakter marki.
static func spec(b: int, brand: int) -> Array:
	var s: Array = (LIST[b]["s"] as Array).duplicate()
	if brand >= 0 and _own(b):
		var B: Array = BRANDS[brand]
		s[0] *= B[1]
		s[1] *= B[2]
		s[2] *= B[3]
		s[4] *= B[4]
	return s


static func _own(b: int) -> bool:
	return LIST[b]["c"] != "slu" and LIST[b]["c"] != "jed"


static func price(b: int, brand: int) -> float:
	return float(LIST[b]["p"]) * (float(BRANDS[brand][5]) if brand >= 0 and _own(b) else 1.0)


## Swiatla, zderzaki, tablice.
static func _ends(mb, b: int, D: Dictionary, L: float, W: float) -> void:
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var lamp := _c("#fff2b0", 0.5)
	for sx in [-1.0, 1.0]:
		match D["lights"]:
			0:                                                  # okragle
				mb.sphere(Vector3(sx * (hw - 0.10), 0.27, zf + 0.005), Vector3(0.045, 0.045, 0.03), lamp, 0.0, 7, 4)
			2:                                                  # dlugie, zachodzace na blotnik
				_hard(mb, Vector3(sx * (hw - 0.12), 0.28, zf - 0.004), Vector3(0.18, 0.035, 0.02), lamp)
				_hard(mb, Vector3(sx * (hw - 0.012), 0.28, zf + 0.09), Vector3(0.03, 0.035, 0.10), lamp)
			3:                                                  # listwa przez caly przod
				_hard(mb, Vector3(sx * hw * 0.44, 0.30, zf - 0.004), Vector3(hw * 0.80, 0.024, 0.02), lamp)
			_:
				_hard(mb, Vector3(sx * (hw - 0.11), 0.26, zf - 0.004), Vector3(0.10, 0.05, 0.02), lamp)
		_hard(mb, Vector3(sx * (hw - 0.10), 0.27, zb + 0.004), Vector3(0.10, 0.05, 0.02), _c("#d02020", 0.5))
	var chrome: bool = b == 22 or b == 38
	mb.box(Vector3(0, 0.15, zf - 0.01), Vector3(W + 0.01, 0.07, 0.04), _c("#c9ced4") if chrome else dark)
	mb.box(Vector3(0, 0.15, zb + 0.01), Vector3(W + 0.01, 0.07, 0.04), _c("#c9ced4") if chrome else dark)
	_hard(mb, Vector3(0, 0.17, zb + 0.032), Vector3(0.16, 0.045, 0.006), _c("#eeeeea"))


static func _mirrors(mb, hw: float, z: float, c: Color, y := 0.36) -> void:
	for sx in [-1.0, 1.0]:
		_hard(mb, Vector3(sx * (hw + 0.035), y, z), Vector3(0.07, 0.045, 0.05), c)


# ------------------------------------------------------------------ osobowe
static func _car(mb, b: int, rng: RandomNumberGenerator, D: Dictionary, L: float, W: float, d: Array, col: Color, flash: bool) -> void:
	var glass := _c("#26333f", 0.88)       # alfa 0,88 = szyba (object.gdshader)
	var dark := _c("#17181a")
	var chrome := _c("#e0c25a") if flash else _c("#c9ced4")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var tall: bool = b in [4, 20, 21]
	var bh := 0.32 if tall else 0.23 if b in [15, 16] else 0.26
	var yb := 0.13 + bh                                      # gora maski
	var hood: float = float(d[2]) + D["cab"]
	var z0 := zf + hood
	var z1: float = z0 + float(d[3]) * D["len"]
	if b in [3, 18, 19, 38]:                                  # nadwozia dwubrylowe: dach siega tylu
		z1 = zb - 0.05
	elif b in [1, 4, 20, 21, 23]:
		z1 = zb - 0.09
	else:
		z1 = minf(z1, zb - 0.16)
	# kadlub: nos prosty, zwezony albo z poszerzonymi nadkolami
	if D["nose"] == 1 and b != 22:
		mb.box(Vector3(0, 0.13 + bh * 0.5, 0.05), Vector3(W, bh, L - 0.10), col)
		mb.box(Vector3(0, 0.13 + bh * 0.46, zf + 0.14), Vector3(W * 0.86, bh * 0.92, 0.28), col)
	else:
		mb.box(Vector3(0, 0.13 + bh * 0.5, 0), Vector3(W, bh, L), col)
	if D["nose"] == 2 or tall or b == 23:
		var fc := _tone(col, 0.86) if b != 4 and b != 20 else _c("#2a2c2f")
		for sx in [-1.0, 1.0]:
			for zz in [-L * 0.30, L * 0.30]:
				_hard(mb, Vector3(sx * hw, 0.22, zz), Vector3(0.05, 0.16, 0.30), fc)
	var yr := 0.62 if b == 4 else 0.60 if b == 20 else 0.65 if b in [21, 19] else 0.60 if b in [18, 38] else 0.52 if b == 16 else 0.57
	var ins: float = D["inset"]
	var fs: float = D["fs"]
	var rs: float = 0.10 + D["rs"] if b in [1, 23] else 0.05 + D["rs"] if b in [3, 4, 18, 19, 20, 21, 38] else 0.16 + D["rs"]
	if b == 16:
		fs += 0.06
		rs = 0.24
	elif b == 22:
		fs = 0.06
		rs = 0.07
	elif b == 0:
		rs = 0.05
	var roofc := col
	var cen: float = (z0 + fs + z1 - rs) * 0.5
	var rl: float = z1 - rs - z0 - fs                                # dlugosc dachu
	var rw := W - ins * 2.0
	if b == 15:
		_cabrio(mb, rng, W, z0, z1, yb, col, glass)
	else:
		var r := rng.randf()
		if b == 22 and r < 0.35 or b == 16 and r < 0.3 or b != 22 and r < 0.10:
			roofc = dark if b != 22 else _c("#f2eee2")
		elif r < 0.24:
			roofc = _tone(col, 0.82)
		elif r < 0.29:
			roofc = _c("#f2f2ee")
		mb.frustum(yb - 0.03, yr, [-hw + 0.03, hw - 0.03, z0, z1], [-hw + ins, hw - ins, z0 + fs, z1 - rs], glass if b != 38 else _c("#101215", 0.88), roofc)
		_roof(mb, b, rng, col, roofc, cen, rl, rw, yr, flash)
	# maska, przod, klapa
	var line := _tone(col, 0.62)
	var y := yb + 0.0035
	var hz0 := zf + 0.06
	match D["hood"]:
		1:
			_line(mb, Vector2(0, hz0), Vector2(0, z0), 0.012, y, line)
			_line(mb, Vector2(-hw * 0.74, hz0), Vector2(-hw * 0.80, z0), 0.008, y, line)
			_line(mb, Vector2(hw * 0.74, hz0), Vector2(hw * 0.80, z0), 0.008, y, line)
		2:
			for sx in [-0.32, 0.32]:
				_top(mb, hw * sx - 0.022, hw * sx + 0.022, zf + hood * 0.42, zf + hood * 0.72, y, _tone(col, 0.35))
			_line(mb, Vector2(-hw * 0.78, hz0), Vector2(-hw * 0.78, z0), 0.008, y, line)
			_line(mb, Vector2(hw * 0.78, hz0), Vector2(hw * 0.78, z0), 0.008, y, line)
		3:
			_line(mb, Vector2(-hw * 0.24, hz0), Vector2(-hw * 0.66, z0), 0.010, y, line)
			_line(mb, Vector2(hw * 0.24, hz0), Vector2(hw * 0.66, z0), 0.010, y, line)
		4:
			_line(mb, Vector2(-hw * 0.82, zf + 0.09), Vector2(hw * 0.82, zf + 0.09), 0.008, y, line)
		_:
			for sx in [-1.0, 1.0]:
				_line(mb, Vector2(sx * hw * 0.70, hz0), Vector2(sx * hw * 0.80, z0), 0.008, y, line)
	match D["grille"]:
		1: _hard(mb, Vector3(0, 0.25, zf - 0.006), Vector3(W * 0.30, 0.09, 0.02), dark)
		2:
			_hard(mb, Vector3(0, 0.27, zf - 0.008), Vector3(W * 0.36, 0.12, 0.024), chrome)
			_hard(mb, Vector3(0, 0.27, zf - 0.012), Vector3(W * 0.28, 0.09, 0.024), dark)
		3:
			for sx in [-0.09, 0.09]:
				_hard(mb, Vector3(sx, 0.25, zf - 0.006), Vector3(0.12, 0.08, 0.02), dark)
		4: _hard(mb, Vector3(0, 0.21, zf - 0.006), Vector3(W * 0.66, 0.07, 0.02), dark)
		_: _hard(mb, Vector3(0, 0.21, zf - 0.006), Vector3(W * 0.44, 0.06, 0.02), dark)
	if D["lights"] == 2 or D["lights"] == 0 and b != 22:       # reflektory widac tez z gory, w rogach maski
		for sx in [-1.0, 1.0]:
			_top(mb, minf(sx * (hw - 0.03), sx * (hw - 0.13)), maxf(sx * (hw - 0.03), sx * (hw - 0.13)), zf + 0.035, zf + 0.075, y, _c("#fff2b0", 0.5))
	if zb - z1 > 0.12:                                         # bagaznik
		_line(mb, Vector2(-hw * 0.80, z1 + 0.03), Vector2(hw * 0.80, z1 + 0.03), 0.008, y, line)
		_line(mb, Vector2(-hw * 0.80, z1 + 0.03), Vector2(-hw * 0.74, zb - 0.05), 0.008, y, line)
		_line(mb, Vector2(hw * 0.80, z1 + 0.03), Vector2(hw * 0.74, zb - 0.05), 0.008, y, line)
	_mirrors(mb, hw, z0 + 0.10, dark if rng.randf() < 0.55 else col)
	_extras(mb, b, rng, col, chrome, flash, W, L, z0, z1, yb, yr, rl, cen, rw)
	if b != 24 and b != 38 and not flash and b < 10 or b in [18, 19, 20, 22, 23]:
		_wear(mb, rng, col, W, L, z0, z1, y, 0.30 if b in [0, 22, 23] else 0.16)


static func _cabrio(mb, rng: RandomNumberGenerator, W: float, z0: float, z1: float, yb: float, col: Color, glass: Color) -> void:
	var hw := W * 0.5
	var seat := _c(["#c9a27a", "#8a2a22", "#efe6d2", "#2a2c30", "#b0713a"][rng.randi() % 5])
	_top(mb, -hw + 0.07, hw - 0.07, z0 + 0.10, z1 - 0.02, yb + 0.004, _c("#1b1c1f"))
	_hard(mb, Vector3(0, yb + 0.05, z0 + 0.05), Vector3(W * 0.84, 0.10, 0.05), glass)
	_line(mb, Vector2(-hw * 0.84, z0 + 0.02), Vector2(hw * 0.84, z0 + 0.02), 0.014, yb + 0.105, _c("#c9ced4"))
	for sx in [-1.0, 1.0]:
		for q in [[0.24, 0.13], [0.45, 0.10]]:
			mb.box(Vector3(sx * hw * 0.42, yb + 0.02, z0 + q[0]), Vector3(hw * 0.62, 0.05, q[1]), seat)
			mb.box(Vector3(sx * hw * 0.42, yb + 0.05, z0 + q[0] + q[1] * 0.55), Vector3(hw * 0.58, 0.10, 0.045), _tone(seat, 0.85))
	mb.cylinder_y(Vector3(-hw * 0.42, yb + 0.055, z0 + 0.15), 0.05, 0.012, _c("#0c0d0f"), 0.0, 10)
	mb.box(Vector3(0, yb + 0.03, z1 + 0.02), Vector3(W * 0.82, 0.07, 0.10), _c("#23252a") if rng.randf() < 0.6 else _tone(col, 0.5))      # zlozony dach


## Dach: szyberdach, panorama, relingi, bagaznik z ladunkiem, box, „eLka”.
static func _roof(mb, b: int, rng: RandomNumberGenerator, col: Color, roofc: Color, cen: float, rl: float, rw: float, yr: float, flash: bool) -> void:
	var dark := _c("#17181a")
	var glass := _c("#26333f", 0.88)
	var y := yr + 0.004
	if b in [10, 11]:
		return
	if b == 24:
		mb.box(Vector3(0, yr + 0.03, cen), Vector3(0.20, 0.055, 0.09), _c("#ffe58a", 0.5))
		_hard(mb, Vector3(0, yr + 0.06, cen), Vector3(0.13, 0.004, 0.035), dark)
		return
	if b == 38:                                               # karawan: listwy i krzyzowka zaslonek
		for sx in [-1.0, 1.0]:
			_top(mb, sx * rw * 0.42 - 0.008, sx * rw * 0.42 + 0.008, cen - rl * 0.45, cen + rl * 0.45, y, _c("#c9ced4"))
		for k in 5:
			_top(mb, -rw * 0.36, rw * 0.36, cen + rl * (0.02 + k * 0.09), cen + rl * (0.05 + k * 0.09), y, _c("#2c2830"))
		return
	if b == 17:
		_top(mb, -rw * 0.30, rw * 0.30, cen - rl * 0.30, cen + rl * 0.12, y, glass)
		_top(mb, -0.01, 0.01, cen - rl * 0.48, cen + rl * 0.48, y + 0.001, _tone(col, 1.3))
		return
	var r := rng.randf()
	if flash or (b in [16, 20, 21] and r < 0.45) or r < 0.10:
		_top(mb, -rw * 0.38, rw * 0.38, cen - rl * 0.36, cen + rl * (0.30 if rl > 0.6 else 0.05), y, glass)
	elif r < 0.24:
		_top(mb, -rw * 0.26, rw * 0.26, cen - rl * 0.34, cen - rl * 0.05, y, glass)
		_line(mb, Vector2(-rw * 0.28, cen - rl * 0.03), Vector2(rw * 0.28, cen - rl * 0.03), 0.008, y, _tone(roofc, 0.6))
	if b in [3, 4, 19, 20, 21] and rng.randf() < 0.55:         # relingi
		var rc := _c("#c9ced4") if rng.randf() < 0.4 else dark
		for sx in [-1.0, 1.0]:
			_hard(mb, Vector3(sx * rw * 0.44, yr + 0.014, cen), Vector3(0.018, 0.022, rl * 0.86), rc)
	var q := rng.randf()
	var cargo: bool = b in [0, 1, 2, 3, 4, 19, 20, 22] and not flash
	if cargo and q < 0.06:                                     # box dachowy
		mb.box(Vector3(rw * 0.12, yr + 0.05, cen), Vector3(rw * 0.42, 0.08, minf(0.62, rl)), _c(["#1d1f22", "#e8e8e4", "#8a8d92"][rng.randi() % 3]))
	elif cargo and q < 0.14:                                   # bagaznik: walizki, drabina, dywan, rower, choinka
		for k in 2:
			_hard(mb, Vector3(0, yr + 0.02, cen + (k - 0.5) * rl * 0.55), Vector3(rw * 1.02, 0.016, 0.02), dark)
		match rng.randi() % 5:
			0:
				for k in 3:
					mb.box(Vector3((k % 2 - 0.5) * rw * 0.42, yr + 0.06, cen + (k - 1) * rl * 0.27), Vector3(rw * 0.40, 0.08, rl * 0.22), _c(["#8a4a2a", "#3a5a7a", "#a33b1c", "#5a5a3a"][rng.randi() % 4]))
			1:
				for sx in [-0.07, 0.07]:
					_hard(mb, Vector3(sx, yr + 0.04, cen), Vector3(0.018, 0.02, rl + 0.34), _c("#d8dce0"))
				for k in 7:
					_hard(mb, Vector3(0, yr + 0.04, cen + (k - 3) * (rl + 0.24) / 7.0), Vector3(0.14, 0.014, 0.014), _c("#d8dce0"))
			2:
				mb.box(Vector3(0.03, yr + 0.06, cen), Vector3(0.11, 0.09, rl + 0.22), _c(["#8a2a2a", "#7a6a3a", "#4a5a78"][rng.randi() % 3]))
				_top(mb, -0.02, 0.08, cen - 0.02, cen + 0.02, yr + 0.108, _c("#e8e4da"))
			3:
				for zz in [-0.16, 0.16]:
					mb.cylinder_y(Vector3(0.02, yr + 0.045, cen + zz), 0.10, 0.012, dark, 0.0, 12)
					mb.cylinder_y(Vector3(0.02, yr + 0.052, cen + zz), 0.075, 0.006, _tone(roofc, 0.95), 0.0, 12)
				_line(mb, Vector2(0.02, cen - 0.16), Vector2(0.06, cen + 0.02), 0.016, yr + 0.062, _c("#d8322c"))
				_line(mb, Vector2(0.06, cen + 0.02), Vector2(0.02, cen + 0.16), 0.016, yr + 0.062, _c("#d8322c"))
			4:
				mb.frustum(yr + 0.025, yr + 0.09, [-0.09, 0.09, cen - rl * 0.55, cen + rl * 0.5], [-0.03, 0.03, cen - rl * 0.5, cen + rl * 0.45], _c("#2f6a35"), _c("#3f8a45"))
				for k in 4:
					_line(mb, Vector2(-0.09, cen + (k - 1.6) * rl * 0.2), Vector2(0.0, cen + (k - 2.1) * rl * 0.2), 0.02, yr + 0.094, _c("#255a2c"))
					_line(mb, Vector2(0.09, cen + (k - 1.6) * rl * 0.2), Vector2(0.0, cen + (k - 2.1) * rl * 0.2), 0.02, yr + 0.094, _c("#255a2c"))
	elif b == 1 and q < 0.21:                                  # nauka jazdy
		mb.box(Vector3(0, yr + 0.045, cen), Vector3(0.15, 0.09, 0.15), _c("#1f55b5"))
		_top(mb, -0.035, -0.012, cen - 0.045, cen + 0.045, yr + 0.093, Color.WHITE)
		_top(mb, -0.035, 0.04, cen + 0.022, cen + 0.045, yr + 0.093, Color.WHITE)
	elif q > 0.72:                                             # antena
		_hard(mb, Vector3(0, yr + 0.018, cen + rl * 0.40), Vector3(0.02, 0.03, 0.05), dark)


## Paski, spojlery, kogut, zloto, tapicerka na wierzchu.
static func _extras(mb, b: int, rng: RandomNumberGenerator, col: Color, chrome: Color, flash: bool, W: float, L: float, z0: float, z1: float, yb: float, yr: float, rl: float, cen: float, rw: float) -> void:
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var y := yb + 0.005
	var dark := _c("#17181a")
	if b == 10 or b == 11:
		var stripe := _c("#1f55b5") if b == 10 else _c("#6d8f2f")
		for sx in [-1.0, 1.0]:
			_hard(mb, Vector3(sx * (hw + 0.003), 0.27, 0), Vector3(0.01, 0.08, L * 0.94), stripe)
		_top(mb, -W * 0.35, W * 0.35, zf + (z0 - zf) * 0.15, zf + (z0 - zf) * 0.85, y, stripe)
		if zb - z1 > 0.12:
			_top(mb, -W * 0.35, W * 0.35, z1 + 0.05, zb - 0.05, y, stripe)
		mb.box(Vector3(0, yr + 0.035, cen), Vector3(W * 0.62, 0.05, 0.10), _c("#2f6bff" if b == 10 else "#ffb020", 0.5))
		return
	if b == 24:                                                # taksowka: szachownica na masce
		for k in 8:
			_top(mb, -W * 0.36 + k * W * 0.09, -W * 0.36 + (k + 1) * W * 0.09, zf + 0.10 + (k % 2) * 0.03, zf + 0.13 + (k % 2) * 0.03, y, dark if col.get_luminance() > 0.35 else _c("#f2c200"))
		return
	if b == 38:
		_top(mb, -0.012, 0.012, zf + 0.05, z0 - 0.02, y, _c("#c9ced4"))
		return
	var con := _tone(col, 0.45) if col.get_luminance() > 0.35 else _c("#e8e4da")
	if flash:                                                  # zloto na wszystkim, czego nie da sie zjesc
		_top(mb, -0.010, 0.010, zf + 0.04, z0, y, chrome)
		for sx in [-1.0, 1.0]:
			_hard(mb, Vector3(sx * (hw + 0.004), 0.20, 0), Vector3(0.012, 0.022, L * 0.9), chrome)
			for zz in [-L * 0.30, L * 0.30]:
				_hard(mb, Vector3(sx * (hw + 0.034), 0.085, zz), Vector3(0.008, 0.11, 0.11), chrome)
		mb.sphere(Vector3(0, yb + 0.03, zf + 0.05), Vector3(0.022, 0.035, 0.022), chrome, 0.0, 6, 4)
	if b == 23:                                                # tuning z garazu: spojler, wloty, neon, naklejka na szybie
		for sx in [-1.0, 1.0]:
			_hard(mb, Vector3(sx * hw * 0.62, yr - 0.02, zb - 0.05), Vector3(0.02, 0.12, 0.05), dark)
			_top(mb, sx * hw * 0.34 - 0.035, sx * hw * 0.34 + 0.035, zf + 0.04, z0, y, con)
			_hard(mb, Vector3(sx * (hw + 0.012), 0.07, 0), Vector3(0.02, 0.02, L * 0.5), _c(["#3fd0ff", "#ff4fd0", "#6aff5a"][int(absf(col.h) * 2.99)], 0.5))
		mb.box(Vector3(0, yr + 0.05, zb - 0.04), Vector3(W * 0.98, 0.025, 0.12), dark if rng.randf() < 0.6 else con)
		mb.box(Vector3(0, yb + 0.02, z0 - 0.13), Vector3(0.15, 0.05, 0.13), dark)
		return
	if b == 16:
		_hard(mb, Vector3(0, yb + 0.03, zb - 0.04), Vector3(W * 0.88, 0.02, 0.07), dark if rng.randf() < 0.5 else col)
	elif b == 22:                                              # chromowane listwy i kolo zapasowe na klapie
		for sx in [-1.0, 1.0]:
			_top(mb, sx * (hw - 0.035) - 0.005, sx * (hw - 0.035) + 0.005, zf + 0.03, zb - 0.03, y, chrome)
		_top(mb, -0.006, 0.006, zf + 0.04, z0, y, chrome)
	elif b in [4, 20] and rng.randf() < 0.45:                  # kolo na tylnych drzwiach
		mb.box(Vector3(0, 0.34, zb + 0.035), Vector3(0.24, 0.24, 0.07), dark)
	var r := rng.randf()
	if r < 0.09 and b != 17:
		if rng.randf() < 0.5:
			_top(mb, -0.045, 0.045, zf + 0.03, z0, y, con)
			if zb - z1 > 0.12:
				_top(mb, -0.045, 0.045, z1 + 0.02, zb - 0.03, y, con)
			if b != 15 and rl > 0.2:
				_top(mb, -0.045, 0.045, cen - rl * 0.44, cen + rl * 0.44, yr + 0.003, con)
		else:
			_top(mb, hw * 0.34, hw * 0.52, zf + 0.03, z0, y, con)
	elif r < 0.14 and b in [1, 2, 16]:                         # maly spojler
		mb.box(Vector3(0, yb + 0.05 if zb - z1 > 0.12 else yr, zb - 0.05), Vector3(W * 0.82, 0.025, 0.08), dark)
	elif r < 0.19 and b in [0, 1, 2, 3, 19]:                   # zielony listek albo naklejka na masce
		mb.cylinder_y(Vector3(hw * 0.42, y, zf + (z0 - zf) * 0.5), 0.045, 0.004, _c("#3caa4a"), 0.0, 10)
		_line(mb, Vector2(hw * 0.42, zf + (z0 - zf) * 0.5 - 0.03), Vector2(hw * 0.42, zf + (z0 - zf) * 0.5 + 0.03), 0.010, y + 0.004, Color.WHITE)


## Stan blacharki: rdza, element w innym kolorze, folia zamiast szyby.
static func _wear(mb, rng: RandomNumberGenerator, col: Color, W: float, L: float, z0: float, z1: float, y: float, chance: float) -> void:
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var r := rng.randf()
	if r > chance * 2.0:
		return
	if r < chance * 0.35:                                      # maska z innego auta
		_top(mb, -hw * 0.80, hw * 0.80, zf + 0.07, z0 - 0.01, y - 0.001, _c(COLORS[rng.randi() % COLORS.size()]))
	elif r < chance * 0.55 and zb - z1 > 0.14:
		_top(mb, -hw * 0.78, hw * 0.78, z1 + 0.04, zb - 0.05, y - 0.001, _c(COLORS[rng.randi() % COLORS.size()]))
	elif r < chance * 0.70:                                    # folia i tasma na tylnej szybie
		_line(mb, Vector2(-hw * 0.55, z1 - 0.10), Vector2(hw * 0.5, z1 - 0.01), 0.022, y + 0.13, _c("#d8c27a"))
		_line(mb, Vector2(hw * 0.55, z1 - 0.10), Vector2(-hw * 0.5, z1 - 0.01), 0.022, y + 0.13, _c("#d8c27a"))
	if r < chance:
		for i in 3 + rng.randi() % 5:
			var c := _c(RUST[rng.randi() % 3])
			var sx := -1.0 if rng.randf() < 0.5 else 1.0
			var z := rng.randf_range(zf + 0.06, z0 - 0.06) if rng.randf() < 0.65 or zb - z1 < 0.14 else rng.randf_range(z1 + 0.05, zb - 0.05)
			var s := rng.randf_range(0.02, 0.055)
			var x := sx * rng.randf_range(hw * 0.35, hw * 0.88)
			mb.cylinder_y(Vector3(x, y + 0.0005 * i, z), s, 0.002, c.lerp(col, 0.15), 0.0, 6)
	else:                                                      # wgniecenie albo rysa
		_line(mb, Vector2(-hw * 0.5, zf + 0.12), Vector2(hw * rng.randf_range(0.1, 0.7), zf + rng.randf_range(0.12, 0.26)), 0.007, y + 0.001, _tone(col, 1.35))


# ------------------------------------------------------------------ dostawcze
static func _van(mb, b: int, rng: RandomNumberGenerator, D: Dictionary, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var roofc := col if rng.randf() > 0.3 else _tone(col, 0.86)
	mb.box(Vector3(0, 0.40, 0.03), Vector3(W, 0.46, L - 0.06), col, 0.0, roofc)
	if D["nose"] != 0:
		mb.box(Vector3(0, 0.24, zf + 0.10), Vector3(W * 0.94, 0.24, 0.20), col)
	mb.frustum(0.52, 0.64, [-hw + 0.01, hw - 0.01, zf + 0.03, zf + 0.34], [-hw + 0.03, hw - 0.03, zf + 0.12, zf + 0.32], glass, glass)
	for sx in [-1.0, 1.0]:
		_hard(mb, Vector3(sx * (hw + 0.002), 0.50, zf + 0.24), Vector3(0.012, 0.14, 0.3), glass)
	_mirrors(mb, hw, zf + 0.22, dark, 0.44)
	var y := 0.637
	for k in 4:                                                # przetloczenia dachu
		_line(mb, Vector2(-hw * 0.8, zf + 0.50 + k * (L - 0.7) / 4.0), Vector2(hw * 0.8, zf + 0.50 + k * (L - 0.7) / 4.0), 0.010, y, _tone(roofc, 0.86))
	if b == 35:                                                # woz wyborczy: billboard i szczekaczki
		mb.box(Vector3(0, 0.70, 0.16), Vector3(W * 0.98, 0.07, L * 0.60), _c("#f4f1e6"))
		_top(mb, -W * 0.46, W * 0.46, 0.16 - L * 0.27, 0.16 - L * 0.20, 0.739, col)
		_top(mb, -W * 0.46, W * 0.46, 0.16 + L * 0.20, 0.16 + L * 0.27, 0.739, col)
		for sx in [-0.16, 0.16]:
			mb.frustum(0.66, 0.76, [sx - 0.05, sx + 0.05, zf + 0.40, zf + 0.46], [sx - 0.075, sx + 0.075, zf + 0.36, zf + 0.44], _c("#8a8d92"), _c("#c9ced4"))
		return
	var r := rng.randf()
	if r < 0.22:                                               # drabina
		for sx in [-0.09, 0.09]:
			_hard(mb, Vector3(sx + 0.05, 0.675, 0.14), Vector3(0.02, 0.02, L * 0.72), _c("#d8a24a"))
		for k in 8:
			_hard(mb, Vector3(0.05, 0.675, -L * 0.18 + k * L * 0.09), Vector3(0.18, 0.014, 0.016), _c("#d8a24a"))
	elif r < 0.36:                                             # rury PCV
		for k in 4:
			_hard(mb, Vector3(-0.12 + k * 0.05, 0.665, 0.10), Vector3(0.034, 0.034, L * 0.78), _c("#e8761f") if k % 2 == 0 else _c("#c9ced4"))
	elif r < 0.52:                                             # logo zakladu
		mb.cylinder_y(Vector3(0, y, 0.12), 0.17, 0.004, _tone(col, 0.6) if col.get_luminance() > 0.4 else _c("#f2c200"), 0.0, 16)
		_line(mb, Vector2(-0.09, 0.12), Vector2(0.09, 0.12), 0.04, y + 0.005, Color.WHITE)
		_line(mb, Vector2(0, 0.04), Vector2(0, 0.20), 0.04, y + 0.005, Color.WHITE)
	elif r < 0.62:
		mb.cylinder_y(Vector3(0, 0.66, 0.2), 0.09, 0.05, _c("#c9ced4"), 0.0, 10)


static func _pickup(mb, rng: RandomNumberGenerator, D: Dictionary, L: float, W: float, d: Array, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var hood: float = float(d[2]) + D["cab"]
	var cab: float = float(d[3]) + (0.12 if rng.randf() < 0.35 else 0.0)
	mb.box(Vector3(0, 0.22, zf + L * 0.31), Vector3(W, 0.22, L * 0.62), col)
	mb.frustum(0.32, 0.58, [-hw + 0.03, hw - 0.03, zf + hood, zf + hood + cab + 0.1], [-hw + 0.08, hw - 0.08, zf + hood + 0.1, zf + hood + cab - 0.02], glass, col if rng.randf() > 0.2 else dark)
	var bz0 := zf + hood + cab + 0.12
	var bl := zb - bz0
	var bc := bz0 + bl * 0.5
	mb.box(Vector3(0, 0.27, bc), Vector3(W, 0.20, bl), _tone(col, 0.9))
	_top(mb, -hw + 0.07, hw - 0.07, bz0 + 0.05, zb - 0.06, 0.374, _c("#2a2724"))
	var line := _tone(col, 0.62)
	for sx in [-1.0, 1.0]:
		_line(mb, Vector2(sx * hw * 0.70, zf + 0.06), Vector2(sx * hw * 0.78, zf + hood), 0.008, 0.334, line)
	_hard(mb, Vector3(0, 0.22, zf - 0.006), Vector3(W * 0.5, 0.08, 0.02), dark)
	_mirrors(mb, hw, zf + hood + 0.10, dark)
	match rng.randi() % 8:
		0:                                                     # worki cementu
			for k in 5:
				mb.box(Vector3((k % 2 - 0.5) * 0.24, 0.41 + (0.05 if k == 4 else 0.0), bz0 + 0.14 + (k / 2) * 0.15), Vector3(0.21, 0.08, 0.13), _c("#c9c2ae"))
		1:                                                     # drewno
			for k in 6:
				_hard(mb, Vector3(-0.20 + k * 0.08, 0.40, bc), Vector3(0.06, 0.05, bl * 0.84), _c("#b5803f") if k % 2 == 0 else _c("#9a6a34"))
		2:                                                     # beczka i kanister
			mb.cylinder_y(Vector3(-0.10, 0.46, bc), 0.12, 0.20, _c("#2f62b8"), 0.0, 12)
			mb.box(Vector3(0.14, 0.42, bc), Vector3(0.12, 0.12, 0.08), _c("#4a5a2f"))
		3:                                                     # plandeka
			mb.box(Vector3(0, 0.385, bc), Vector3(W * 0.94, 0.05, bl * 0.92), _c("#23252a"))
		4:                                                     # buraki
			for k in 14:
				mb.sphere(Vector3(-0.20 + (k % 5) * 0.10, 0.42, bz0 + 0.12 + (k / 5) * 0.14), Vector3(0.05, 0.05, 0.05), _c("#b06a7a") if k % 3 else _c("#8a9a4a"), 0.0, 5, 3)
		5:                                                     # opony
			for q in [Vector2(-0.12, -0.08), Vector2(0.13, 0.05)]:
				mb.cylinder_y(Vector3(q.x, 0.42, bc + q.y), 0.12, 0.08, dark, 0.0, 12)
				mb.cylinder_y(Vector3(q.x, 0.463, bc + q.y), 0.06, 0.006, _c("#4a4d52"), 0.0, 10)


## Kabina z przodu i osobna zabudowa: ciezarowka, kurier, chlodnia, kamper, laweta, karetka, plandeka.
static func _box_truck(mb, b: int, rng: RandomNumberGenerator, D: Dictionary, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	var cz := 0.62 if b != 7 else 0.64                          # koniec kabiny od przodu
	var hood := 0.18 if b != 7 else 0.04
	mb.box(Vector3(0, 0.25, zf + cz * 0.5), Vector3(W * 0.97, 0.28, cz), col)
	mb.frustum(0.37, 0.64, [-hw + 0.03, hw - 0.03, zf + hood, zf + cz - 0.02], [-hw + 0.08, hw - 0.08, zf + hood + 0.12, zf + cz - 0.05], glass, col if rng.randf() > 0.2 else _tone(col, 0.84))
	mb.box(Vector3(0, 0.12, 0.2), Vector3(W * 0.7, 0.08, L * 0.84), dark)
	_mirrors(mb, hw, zf + hood + 0.10, dark, 0.42)
	if hood > 0.1:
		for sx in [-1.0, 1.0]:
			_line(mb, Vector2(sx * hw * 0.66, zf + 0.05), Vector2(sx * hw * 0.74, zf + hood), 0.008, 0.394, _tone(col, 0.62))
	var bl := L - cz - 0.03
	var bc := zb - bl * 0.5
	var y := 0.70
	match b:
		7:
			var cargo := _c(["#d9d4c8", "#e8e4da", "#8a9aa8", "#c9b27a", "#4a6a8a", "#a33b1c"][rng.randi() % 6])
			mb.box(Vector3(0, 0.46, bc), Vector3(W + 0.02, 0.62, bl), cargo, 0.0, _tone(cargo, 1.05))
			var st := rng.randi() % 4
			if st == 0:
				_top(mb, -hw * 0.9, hw * 0.9, bc - bl * 0.12, bc + bl * 0.12, 0.775, _tone(cargo, 0.6))
			elif st == 1:
				mb.box(Vector3(0, 0.70, zf + 0.34), Vector3(W * 0.7, 0.10, 0.26), col)              # owiewka
			elif st == 2:
				for k in 7:
					_line(mb, Vector2(-hw * 0.94, bc - bl * 0.42 + k * bl * 0.14), Vector2(hw * 0.94, bc - bl * 0.42 + k * bl * 0.14), 0.010, 0.774, _tone(cargo, 0.82))
		25:                                                      # kurier: pas i strzalka z paczka
			mb.box(Vector3(0, 0.42, bc), Vector3(W, 0.56, bl), col)
			var ac := _c("#f2c200") if col.get_luminance() < 0.4 else _c("#23272f")
			_top(mb, -hw * 0.94, hw * 0.94, bc + bl * 0.26, bc + bl * 0.38, y + 0.004, ac)
			mb.box(Vector3(0, y + 0.012, bc - bl * 0.08), Vector3(0.26, 0.022, 0.26), _c("#c99a5a"))
			_top(mb, -0.13, 0.13, bc - bl * 0.08 - 0.02, bc - bl * 0.08 + 0.02, y + 0.026, _c("#e8d9b0"))
			_top(mb, -0.02, 0.02, bc - bl * 0.08 - 0.13, bc - bl * 0.08 + 0.13, y + 0.026, _c("#e8d9b0"))
		26:                                                      # chlodnia: agregat nad kabina, sniezynka
			mb.box(Vector3(0, 0.44, bc), Vector3(W, 0.60, bl), _c("#f4f6f6"))
			mb.box(Vector3(0, 0.70, bc - bl * 0.5 - 0.06), Vector3(W * 0.62, 0.16, 0.16), _c("#8a9aa8"))
			for k in 3:
				var v := Vector2.from_angle(PI * k / 3.0) * 0.17
				_line(mb, Vector2(-v.x, bc - v.y), Vector2(v.x, bc + v.y), 0.028, 0.746, _c("#3f9ad0"))
		27:                                                      # kamper: alkowa, okna dachowe, solar, markiza, rowery
			mb.box(Vector3(0, 0.43, bc), Vector3(W, 0.58, bl), col)
			mb.box(Vector3(0, 0.62, zf + 0.42), Vector3(W * 0.96, 0.20, 0.50), col)
			_top(mb, -0.12, 0.12, bc - bl * 0.36, bc - bl * 0.18, 0.727, glass)
			_top(mb, -hw * 0.74, hw * 0.10, bc - bl * 0.05, bc + bl * 0.24, 0.727, _c("#1d2f55"))
			for k in 3:
				_line(mb, Vector2(-hw * 0.74 + (k + 1) * hw * 0.21, bc - bl * 0.05), Vector2(-hw * 0.74 + (k + 1) * hw * 0.21, bc + bl * 0.24), 0.006, 0.729, _c("#8fb0d8"))
			mb.box(Vector3(hw - 0.02, 0.70, bc), Vector3(0.07, 0.07, bl * 0.7), _c("#8a8d92"))
			_top(mb, -hw * 0.96, hw * 0.96, zf + 0.20, zf + 0.25, 0.727, _c(["#e8761f", "#3f7a9a", "#6d8f2f"][rng.randi() % 3]))
			_hard(mb, Vector3(0, 0.40, zb + 0.05), Vector3(W * 0.7, 0.03, 0.04), _c("#d8322c"))
		28:                                                      # laweta z wrakiem albo pusta
			mb.box(Vector3(0, 0.23, bc), Vector3(W, 0.07, bl), _c("#5a5f66"))
			for sx in [-1.0, 1.0]:
				_hard(mb, Vector3(sx * (hw - 0.03), 0.29, bc), Vector3(0.03, 0.05, bl), _c("#f2c200"))
				_top(mb, sx * hw * 0.5 - 0.07, sx * hw * 0.5 + 0.07, bc - bl * 0.48, bc + bl * 0.48, 0.2685, _c("#3a3d42"))
			mb.box(Vector3(0, 0.67, zf + 0.42), Vector3(W * 0.66, 0.05, 0.08), _c("#ffb020", 0.5))
			if rng.randf() < 0.65:
				var wc := _c(COLORS[rng.randi() % COLORS.size()])
				mb.box(Vector3(0, 0.40, bc + 0.03), Vector3(W * 0.72, 0.20, bl * 0.80), wc)
				mb.frustum(0.48, 0.64, [-hw * 0.64, hw * 0.64, bc - 0.20, bc + 0.32], [-hw * 0.52, hw * 0.52, bc - 0.08, bc + 0.22], glass, wc)
				_top(mb, -hw * 0.5, hw * 0.35, bc - bl * 0.34, bc - 0.24, 0.505, _tone(wc, 0.5))
		33:                                                      # karetka
			mb.box(Vector3(0, 0.43, bc), Vector3(W, 0.58, bl), col)
			var red := _c("#d8322c")
			_top(mb, -hw * 0.98, hw * 0.98, bc + bl * 0.34, bc + bl * 0.42, 0.727, red)
			_top(mb, -0.17, 0.17, bc - 0.05, bc + 0.05, 0.727, _c("#1f55b5"))
			_top(mb, -0.05, 0.05, bc - 0.17, bc + 0.17, 0.727, _c("#1f55b5"))
			for sx in [-1.0, 1.0]:
				_hard(mb, Vector3(sx * (hw + 0.004), 0.36, bc), Vector3(0.01, 0.07, bl), red)
				mb.box(Vector3(sx * hw * 0.62, 0.74, bc - bl * 0.5 + 0.05), Vector3(0.12, 0.05, 0.08), _c("#2f6bff", 0.5))
			mb.box(Vector3(0, 0.74, bc + bl * 0.47), Vector3(0.20, 0.04, 0.05), _c("#2f6bff", 0.5))
			_top(mb, -hw * 0.6, hw * 0.6, zf + 0.05, zf + 0.12, 0.394, red)
		39:                                                      # plandeka na palakach
			var tc := _c(["#3a5a7a", "#4a5a2f", "#8a2f2a", "#5a5f66", "#c98a2f"][rng.randi() % 5])
			mb.box(Vector3(0, 0.28, bc), Vector3(W, 0.14, bl), _c("#8a6a44"))
			mb.box(Vector3(0, 0.50, bc), Vector3(W * 0.98, 0.36, bl * 0.98), tc)
			for k in 5:
				var z := bc - bl * 0.42 + k * bl * 0.21
				_hard(mb, Vector3(0, 0.685, z), Vector3(W * 0.90, 0.016, 0.03), _tone(tc, 1.22))


static func _bus(mb, b: int, rng: RandomNumberGenerator, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var hw := W * 0.5
	var zf := -L * 0.5
	var roofc := col if b == 34 or rng.randf() > 0.35 else _c("#f2f2ee")
	mb.box(Vector3(0, 0.40, 0), Vector3(W, 0.52, L), col, 0.0, roofc)
	for sx in [-1.0, 1.0]:
		_hard(mb, Vector3(sx * (hw + 0.002), 0.50, 0.05), Vector3(0.012, 0.18, L * 0.86), glass)
	_hard(mb, Vector3(0, 0.50, zf - 0.002), Vector3(W * 0.88, 0.2, 0.012), glass)
	_mirrors(mb, hw + 0.01, zf + 0.06, _c("#17181a"), 0.56)
	mb.box(Vector3(0, 0.67, 0.2), Vector3(0.32, 0.06, 0.5), _tone(roofc, 0.85))
	_top(mb, -W * 0.40, W * 0.40, zf + 0.03, zf + 0.10, 0.665, _c("#ffb347", 0.6))      # wyswietlacz
	if b == 34:
		_top(mb, -W * 0.30, W * 0.30, -L * 0.30, -L * 0.12, 0.665, _c("#f4f1e6"))
		_line(mb, Vector2(-0.10, -L * 0.17), Vector2(-0.05, -L * 0.25), 0.03, 0.668, _c("#15181c"))      # dwoje uczniow ze znaku
		_line(mb, Vector2(0.10, -L * 0.17), Vector2(0.05, -L * 0.25), 0.03, 0.668, _c("#15181c"))
		mb.cylinder_y(Vector3(-0.05, 0.667, -L * 0.265), 0.028, 0.004, _c("#15181c"), 0.0, 8)
		mb.cylinder_y(Vector3(0.05, 0.667, -L * 0.265), 0.028, 0.004, _c("#15181c"), 0.0, 8)
		for sx in [-1.0, 1.0]:
			_hard(mb, Vector3(sx * hw * 0.7, 0.68, zf + 0.16), Vector3(0.08, 0.04, 0.06), _c("#ffb020", 0.5))
		return
	for k in 3:
		_top(mb, -0.12, 0.12, -L * 0.30 + k * L * 0.27, -L * 0.24 + k * L * 0.27, 0.6635, _tone(roofc, 0.72))      # wywietrzniki
	if rng.randf() < 0.5:
		_top(mb, -hw * 0.96, hw * 0.96, L * 0.36, L * 0.41, 0.6635, _tone(col, 0.55) if col.get_luminance() > 0.4 else _c("#f2c200"))


# ------------------------------------------------------------------ ciezkie: kabina nad silnikiem i zabudowa
static func _lorry(mb, b: int, rng: RandomNumberGenerator, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	mb.box(Vector3(0, 0.38, zf + 0.24), Vector3(W * 0.98, 0.48, 0.46), col)
	mb.frustum(0.44, 0.60, [-hw + 0.02, hw - 0.02, zf - 0.004, zf + 0.10], [-hw + 0.05, hw - 0.05, zf + 0.02, zf + 0.08], glass, glass)
	_top(mb, -hw * 0.84, hw * 0.84, zf + 0.03, zf + 0.10, 0.6235, glass)
	_mirrors(mb, hw + 0.01, zf + 0.06, dark, 0.52)
	mb.box(Vector3(0, 0.15, 0.12), Vector3(W * 0.62, 0.10, L * 0.86), dark)
	mb.box(Vector3(0, 0.655, zf + 0.26), Vector3(W * 0.5, 0.045, 0.06), _c("#ffb020", 0.5))
	var bl := L - 0.54
	var bc := zb - bl * 0.5
	match b:
		29:                                                      # wywrotka z ladunkiem
			var sk := _tone(col, 0.7) if rng.randf() < 0.5 else _c("#6a6f76")
			mb.box(Vector3(0, 0.38, bc), Vector3(W, 0.34, bl), sk)
			_top(mb, -hw + 0.05, hw - 0.05, bc - bl * 0.47, bc + bl * 0.47, 0.556, _tone(sk, 0.45))
			var lo: Array = [["#c9a86a", "#dcbf86"], ["#8f8a80", "#a8a297"], ["#1f2022", "#33353a"], ["#6a4a30", "#85603f"], ["#a85a44", "#c07a62"]][rng.randi() % 5]
			if rng.randf() < 0.85:
				mb.frustum(0.54, 0.72, [-hw + 0.06, hw - 0.06, bc - bl * 0.45, bc + bl * 0.45], [-0.10, 0.10, bc - bl * 0.20, bc + bl * 0.16], _c(lo[0]), _c(lo[1]))
				for k in 9:
					mb.sphere(Vector3(rng.randf_range(-0.24, 0.24), 0.62, bc + rng.randf_range(-0.38, 0.38) * bl), Vector3(0.035, 0.03, 0.035), _c(lo[1]), 0.0, 5, 3)
			for k in 4:
				for sx in [-1.0, 1.0]:
					_hard(mb, Vector3(sx * (hw + 0.012), 0.38, bc - bl * 0.36 + k * bl * 0.24), Vector3(0.03, 0.32, 0.04), _tone(sk, 0.8))
			mb.box(Vector3(0, 0.60, bc - bl * 0.5 + 0.02), Vector3(W * 0.96, 0.05, 0.16), sk)
		30:                                                      # smieciarka: prasa z tylu i pracownik na stopniu
			var gc := _c("#4a8a3f") if col.get_luminance() > 0.7 else _tone(col, 0.9)
			mb.box(Vector3(0, 0.45, bc - 0.16), Vector3(W, 0.58, bl - 0.34), gc)
			mb.frustum(0.20, 0.72, [-hw, hw, zb - 0.38, zb], [-hw + 0.02, hw - 0.02, zb - 0.40, zb - 0.16], _tone(gc, 0.8), _tone(gc, 0.8))
			_top(mb, -hw * 0.7, hw * 0.7, zb - 0.15, zb - 0.02, 0.50, dark)
			for k in 5:
				_line(mb, Vector2(-hw * 0.92, bc - bl * 0.42 + k * bl * 0.16), Vector2(hw * 0.92, bc - bl * 0.42 + k * bl * 0.16), 0.022, 0.744, _tone(gc, 0.82))
			for k in 6:
				_hard(mb, Vector3(-hw + (k + 0.5) * W / 6.0, 0.24, zb + 0.012), Vector3(W / 6.0, 0.05, 0.02), _c("#d8322c") if k % 2 == 0 else _c("#f4f4f0"))
			mb.sphere(Vector3(hw - 0.10, 0.52, zb + 0.02), Vector3(0.055, 0.06, 0.055), _c("#ff7a1a"), 0.0, 7, 5)
			mb.box(Vector3(hw - 0.10, 0.38, zb + 0.02), Vector3(0.15, 0.20, 0.09), _c("#ff7a1a"))
		31:                                                      # betoniarka: gruszka w pasy
			var dr := _c("#e8e4da") if rng.randf() < 0.6 else _tone(col, 1.1)
			_drum(mb, 0.46, bc - bl * 0.46, bl * 0.82, dr, _tone(col, 0.9) if col.get_luminance() < 0.7 else _c("#d8322c"))
			mb.frustum(0.46, 0.80, [-0.13, 0.13, zb - 0.22, zb - 0.02], [-0.17, 0.17, zb - 0.26, zb - 0.02], _c("#8a8d92"), dark)
			_hard(mb, Vector3(0.06, 0.34, zb + 0.06), Vector3(0.10, 0.03, 0.22), _c("#8a8d92"))
			for sx in [-1.0, 1.0]:
				_hard(mb, Vector3(sx * (hw - 0.04), 0.24, bc), Vector3(0.05, 0.05, bl * 0.9), dark)
		32:                                                      # cysterna: mleko, paliwo albo szambo
			var t: Array = [["#e8ecee", "#3f8fd9"], ["#c9ced4", "#d8322c"], ["#5f7a4a", "#e0c33a"], ["#e8e4da", "#3d8b5a"]][rng.randi() % 4]
			mb.soft = 0.42
			mb.box(Vector3(0, 0.44, bc), Vector3(W * 0.94, 0.50, bl), _c(t[0]))
			mb.soft = 0.17
			for k in 3:
				mb.cylinder_y(Vector3(0, 0.70, bc + (k - 1) * bl * 0.28), 0.075, 0.03, _c("#8a8d92"), 0.0, 12, _tone(_c(t[0]), 0.75))
				_line(mb, Vector2(-hw * 0.72, bc + (k - 1) * bl * 0.28 + 0.16), Vector2(hw * 0.72, bc + (k - 1) * bl * 0.28 + 0.16), 0.03, 0.693, _c(t[1]))
			for sx in [-0.12, 0.12]:
				_hard(mb, Vector3(sx, 0.715, bc), Vector3(0.012, 0.012, bl * 0.86), _c("#4a4d52"))


## Gruszka betoniarki: bryla obrotowa wzdluz osi Z ze spiralnym pasem.
static func _drum(mb, y: float, z0: float, len: float, c1: Color, c2: Color) -> void:
	var prof := [0.13, 0.22, 0.285, 0.325, 0.34, 0.335, 0.31, 0.27, 0.22, 0.17, 0.13]
	var m := prof.size() - 1
	const SEG := 14
	for i in m:
		for k in SEG:
			var a0 := PI * k / SEG
			var a1 := PI * (k + 1) / SEG
			var za := z0 + len * i / m
			var zc := z0 + len * (i + 1) / m
			var r0: float = prof[i]
			var r1: float = prof[i + 1]
			var am := (a0 + a1) * 0.5
			var n := Vector3(cos(am), sin(am), (r0 - r1) / (len / m)).normalized()
			mb.quad(Vector3(cos(a0) * r0, y + sin(a0) * r0 * 0.9, za), Vector3(cos(a1) * r0, y + sin(a1) * r0 * 0.9, za), Vector3(cos(a1) * r1, y + sin(a1) * r1 * 0.9, zc),
				Vector3(cos(a0) * r1, y + sin(a0) * r1 * 0.9, zc), c2 if (k + i * 3) % 12 < 3 else c1, n)


static func _food(mb, rng: RandomNumberGenerator, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var hw := W * 0.5
	var zf := -L * 0.5
	mb.box(Vector3(0, 0.42, 0), Vector3(W, 0.56, L), col)
	mb.frustum(0.46, 0.62, [-hw + 0.02, hw - 0.02, zf - 0.004, zf + 0.08], [-hw + 0.05, hw - 0.05, zf + 0.03, zf + 0.07], glass, glass)
	_top(mb, -hw * 0.82, hw * 0.82, zf + 0.04, zf + 0.12, 0.7045, glass)
	_mirrors(mb, hw, zf + 0.08, _c("#17181a"), 0.5)
	for k in 7:                                                # markiza nad okienkiem
		_hard(mb, Vector3(hw + 0.075, 0.60, -L * 0.20 + k * L * 0.085), Vector3(0.15, 0.02, L * 0.085), _c("#f4f1e6") if k % 2 == 0 else _tone(col, 0.8))
	_hard(mb, Vector3(hw + 0.005, 0.46, L * 0.055), Vector3(0.012, 0.16, L * 0.52), _c("#ffe9a8", 0.5))
	if rng.randf() < 0.5:                                      # wielka zapiekanka na dachu
		mb.soft = 0.4
		mb.box(Vector3(-0.04, 0.74, 0.12), Vector3(0.20, 0.09, 0.86), _c("#d9a25a"))
		mb.soft = 0.17
		_top(mb, -0.11, 0.03, -0.24, 0.48, 0.789, _c("#f0c84a"))
		for k in 6:
			_line(mb, Vector2(-0.10, -0.20 + k * 0.12), Vector2(0.02, -0.14 + k * 0.12), 0.022, 0.792, _c("#c0392b"))
	else:                                                      # paczek z lukrem
		for k in 12:
			var a := TAU * k / 12.0
			mb.sphere(Vector3(cos(a) * 0.17, 0.75, 0.12 + sin(a) * 0.17), Vector3(0.075, 0.055, 0.075), _c("#d98aa6"), 0.0, 6, 4)
			_top(mb, cos(a) * 0.19 - 0.012, cos(a) * 0.19 + 0.012, 0.12 + sin(a) * 0.19 - 0.012, 0.12 + sin(a) * 0.19 + 0.012, 0.806, _c(["#fff2b0", "#7fc4c9", "#f4f1e6"][k % 3]))
	mb.cylinder_y(Vector3(-hw * 0.5, 0.75, L * 0.40), 0.05, 0.10, _c("#8a8d92"), 0.0, 8)


# ------------------------------------------------------------------ rolnicze i sluzby
static func _tractor(mb, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	mb.box(Vector3(0, 0.30, zf + 0.36), Vector3(W * 0.42, 0.22, 0.72), col)
	mb.box(Vector3(0, 0.26, zb - 0.32), Vector3(W * 0.55, 0.26, 0.55), col)
	mb.frustum(0.40, 0.74, [-0.21, 0.21, zb - 0.58, zb - 0.10], [-0.18, 0.18, zb - 0.54, zb - 0.14], glass, _tone(col, 1.1))
	mb.cylinder_y(Vector3(0.09, 0.50, zf + 0.34), 0.022, 0.26, dark, 0.0, 6)
	for sx in [-1.0, 1.0]:
		mb.box(Vector3(sx * (hw - 0.03), 0.10, zf + 0.26), Vector3(0.10, 0.20, 0.24), dark)
		mb.box(Vector3(sx * (hw - 0.06), 0.19, zb - 0.30), Vector3(0.13, 0.38, 0.42), dark)
		mb.box(Vector3(sx * (hw - 0.06), 0.19, zb - 0.30), Vector3(0.135, 0.14, 0.16), _c("#e0c33a"))


static func _combine(mb, L: float, W: float, col: Color) -> void:
	var glass := _c("#26333f", 0.88)
	var dark := _c("#17181a")
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	mb.box(Vector3(0, 0.12, zf + 0.16), Vector3(W, 0.16, 0.30), _tone(col, 0.85))                     # heder z nagarniaczem
	for k in 9:
		_hard(mb, Vector3(-hw + (k + 0.5) * W / 9.0, 0.21, zf + 0.12), Vector3(0.02, 0.03, 0.22), _c("#e0c33a"))
	for zz in [0.05, 0.12, 0.19]:
		_hard(mb, Vector3(0, 0.23, zf + zz), Vector3(W * 0.96, 0.02, 0.02), _c("#c9ced4"))
	mb.box(Vector3(0, 0.22, zf + 0.44), Vector3(W * 0.30, 0.18, 0.34), _tone(col, 0.7))
	mb.box(Vector3(0, 0.42, 0.22), Vector3(W * 0.66, 0.46, L * 0.66), col)
	mb.frustum(0.46, 0.84, [-0.26, 0.26, zf + 0.44, zf + 0.84], [-0.22, 0.22, zf + 0.50, zf + 0.82], glass, _c("#f2f2ee"))
	_top(mb, -W * 0.27, W * 0.27, 0.02, 0.48, 0.655, _c("#d8b04a"))                                       # zbiornik z ziarnem
	for k in 5:
		_line(mb, Vector2(-W * 0.24, 0.07 + k * 0.09), Vector2(W * 0.24, 0.10 + k * 0.09), 0.018, 0.658, _c("#c29a3a"))
	_hard(mb, Vector3(-W * 0.36, 0.60, 0.40), Vector3(0.07, 0.07, L * 0.56), _c("#e0c33a"))              # rura wysypowa
	mb.box(Vector3(0, 0.66, zb - 0.22), Vector3(W * 0.40, 0.08, 0.24), dark)
	for sx in [-1.0, 1.0]:
		mb.box(Vector3(sx * W * 0.38, 0.22, -0.18), Vector3(0.18, 0.44, 0.48), dark)
		mb.box(Vector3(sx * W * 0.38, 0.22, -0.18), Vector3(0.19, 0.16, 0.18), _c("#e0c33a"))
		mb.box(Vector3(sx * W * 0.32, 0.12, zb - 0.26), Vector3(0.11, 0.24, 0.26), dark)
		_hard(mb, Vector3(sx * 0.18, 0.86, zf + 0.52), Vector3(0.06, 0.04, 0.03), _c("#fff2b0", 0.5))
		_hard(mb, Vector3(sx * W * 0.28, 0.40, 0.225 + L * 0.33), Vector3(0.08, 0.05, 0.02), _c("#d02020", 0.5))
	mb.sphere(Vector3(0.20, 0.88, zf + 0.76), Vector3(0.035, 0.04, 0.035), _c("#ffb020", 0.5), 0.0, 6, 4)


static func _armour(mb, L: float, W: float, col: Color) -> void:
	var hw := W * 0.5
	var zf := -L * 0.5
	var zb := L * 0.5
	mb.box(Vector3(0, 0.32, 0), Vector3(W, 0.36, L), col)
	mb.frustum(0.50, 0.72, [-hw + 0.04, hw - 0.04, zf + 0.35, zb - 0.25], [-hw + 0.12, hw - 0.12, zf + 0.5, zb - 0.35], _tone(col, 0.85), _tone(col, 1.12))
	mb.box(Vector3(0, 0.55, zf + 0.40), Vector3(W * 0.62, 0.09, 0.03), _c("#26333f", 0.88))
	mb.cylinder_y(Vector3(0, 0.78, 0.1), 0.15, 0.10, _tone(col, 0.7), 0.0, 10)
	mb.box(Vector3(0, 0.79, -0.2), Vector3(0.05, 0.05, 0.4), _c("#17181a"))


## Hulajnoga i rower: kolo, rama, kierownica.
static func _two(mb, b: int, rng: RandomNumberGenerator, L: float) -> void:
	var dark := _c("#17181a")
	var zf := -L * 0.5
	var zb := L * 0.5
	var fr := _c("#23272f") if b == 13 else _c(["#c43c3c", "#2f6fb5", "#3d8b5a", "#e0a43a"][rng.randi() % 4])
	var wr := 0.055 if b == 13 else 0.12
	for zz in [zf + wr, zb - wr]:
		mb.box(Vector3(0, wr, zz), Vector3(0.025, wr * 2.0, wr * 1.4), dark)
		mb.box(Vector3(0, wr, zz), Vector3(0.028, wr * 1.4, wr * 2.0), dark)
	mb.box(Vector3(0, 0.07 if b == 13 else 0.20, 0.01), Vector3(0.09 if b == 13 else 0.03, 0.025, L * 0.66), fr)
	if b == 13:
		mb.box(Vector3(0, 0.086, 0.01), Vector3(0.07, 0.006, L * 0.5), _c("#d6f03a"))
	else:
		mb.box(Vector3(0, 0.30, zb - 0.18), Vector3(0.07, 0.03, 0.12), dark)
		mb.box(Vector3(0, 0.25, zb - 0.18), Vector3(0.025, 0.1, 0.025), fr)
	mb.box(Vector3(0, 0.22, zf + 0.05), Vector3(0.022, 0.32, 0.022), fr)
	mb.box(Vector3(0, 0.37, zf + 0.06), Vector3(0.24, 0.025, 0.025), dark)
	mb.box(Vector3(0, 0.34, zf + 0.03), Vector3(0.05, 0.04, 0.03), _c("#fff2b0", 0.5))
	mb.box(Vector3(0, 0.12, zb - 0.01), Vector3(0.05, 0.03, 0.02), _c("#d02020", 0.5))
