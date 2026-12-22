extends RefCounted
## Proceduralne modele: ludzie (z animowanymi konczynami), samochody, drzewa, latarnie, przedmioty.
## Konwencja: model patrzy w kierunku -Z, poczatek ukladu na ziemi, jednostka = kafel.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")

const SKINS := ["#f0c8a0", "#e6b48c", "#d49a72", "#b87a56", "#8a5a3c", "#f4d6b8"]
const HAIRS := ["#1d1a17", "#3a2a1e", "#5a3a22", "#8a6a3a", "#b8a070", "#8c8c8c", "#c9c2b0"]
const TOPS := ["#c0392b", "#2f6fb5", "#3d8b5a", "#e0b43a", "#7a4aa0", "#d9d4c8", "#4a5560", "#e08a3a", "#2c3e50", "#b05a7a"]
const BOTTOMS := ["#2b3a55", "#3a3a3d", "#5a4a3a", "#6b7078", "#2f4a3a", "#8a8070"]
const CAR_COLORS := ["#c43c3c", "#3c6ec4", "#e0c33a", "#d8d8d0", "#2b2f33", "#7a7d80", "#3caa6a",
	"#8a4a2a", "#e8761f", "#5a3b8a", "#9fb4c4", "#a8a090", "#6b1f2a"]
const BRANDS := ["Kormoran", "Zefir", "Bursztyn", "Mazur", "Orlik", "Żmija", "Bałtyk", "Jantar", "Wiarus", "Kaszub"]
const BODY_NAMES := ["Mikrus", "Hatchback", "Sedan", "Kombi", "Terenówka", "Furgon", "Pickup", "Ciężarówka", "Autobus", "Traktor", "Radiowóz", "Wóz straży", "Opancerzony", "Hulajnoga", "Rower"]
## Wyglad czlonkow frakcji: gora, dol, stroj (0 kurtka, 2 garnitur, 3 szata), czapka, dodatek, skala, szerokosc, kolor akcentu.
## Bohaterowie: skora, wlosy, gora, dol, stroj, wlosy/czapka, kolor czapki, dodatek, skala, szerokosc, okulary.
const HEROES := {
	"dilerek": [0, "#2a1c14", "#23272f", "#1c1d20", 0, 3, "#c43c3c", 3, 1.0, 0.94, false], "zasilki": [1, "#5a3a22", "#7a5a9a", "#6b7078", 0, 0, "#5a3a22", 1, 1.0, 1.1, false],
	"gruz": [1, "#2a1c14", "#4a3226", "#2b3a55", 0, 3, "#6a6f58", 0, 1.0, 1.16, false], "obszczymurek": [2, "#6a5a4a", "#5f6b4a", "#4a4438", 0, 3, "#3a5a7a", 7, 0.98, 1.02, false],
	"krysztal": [0, "#8a6a3a", "#c8d23a", "#2b3a55", 0, 0, "#8a6a3a", 0, 1.02, 0.86, false], "blachara": [5, "#ffd34d", "#e8b04a", "#2a1c14", 1, 1, "#ffd34d", 2, 0.98, 0.92, false],
	"rencista": [0, "#f6f2e6", "#8a6a4a", "#4a4438", 0, 3, "#4a5568", 4, 0.95, 1.02, true], "kukiryniarz": [0, "#4a2f1a", "#1d2129", "#23272f", 0, 6, "#d6f03a", 3, 1.0, 1.0, false],
	"wariatuncio": [5, "#e6e0d2", "#3f9a9a", "#f0c0d0", 1, 14, "#c9d2d8", 0, 1.0, 1.0, false], "jumkarz": [1, "#23272f", "#1c1f26", "#1c1d20", 0, 3, "#23272f", 3, 1.0, 1.0, false]}
## czapki: 4 kaptur-bagietka, 5 slomkowy kapelusz, 6 kask, 7 szpiczasta czapa krasnala, 8 dysk "rondo", 9 cewka, 10 nauszniki, 11 kaptur sztormiaka, 12 czapka sluzbowa, 13 berecik
const LOOKS := {
	"ferajna": ["#2a2c31", "#1c1d20", 0, 6, 0, 1.03, 1.12, "#d9a21b"],
	"widlaki": ["#8a3a2c", "#3b4f74", 0, 5, 8, 1.06, 1.14, "#d8b65a"],
	"bractwo": ["#d9713a", "#d9713a", 3, 4, 0, 1.0, 1.05, "#f0c46a"],
	"zakon": ["#24507a", "#24507a", 3, 9, 0, 1.0, 1.0, "#8fd0ff"],
	"pss": ["#8a93a0", "#6d7480", 2, 10, 9, 0.98, 1.0, "#e8e4da"],
	"rrr": ["#ee6a1c", "#2b3038", 0, 8, 0, 1.0, 1.02, "#f4f0c0"],
	"kok": ["#e6cf2a", "#3d6d8a", 3, 11, 0, 0.98, 1.05, "#3d6d8a"],
	"krasnale": ["#2f6fb5", "#5a3b24", 0, 7, 0, 0.62, 1.25, "#cf2f3a"],
	"lokalsi": ["#3a4a6a", "#2a2c31", 0, 3, 0, 1.03, 1.1, "#e8e4da"],
	"straz": ["#5f7f3a", "#2c3324", 0, 12, 0, 1.0, 1.08, "#e8e060"],
	"policja": ["#1f3557", "#16243c", 0, 12, 0, 1.04, 1.08, "#d9dde2"],
	"prewencja": ["#22262c", "#1a1d22", 0, 6, 10, 1.08, 1.25, "#4f7dff"],
	"wor": ["#55603a", "#434b2e", 0, 13, 3, 1.08, 1.18, "#8a2a2a"],
}
# dlugosc, szerokosc, dlugosc maski, dlugosc kabiny (w kaflach)
const CAR_DIMS := [
	[1.10, 0.56, 0.26, 0.50], [1.25, 0.62, 0.30, 0.62], [1.55, 0.66, 0.38, 0.62], [1.62, 0.66, 0.36, 0.86],
	[1.50, 0.72, 0.34, 0.80], [1.70, 0.70, 0.28, 1.10], [1.65, 0.70, 0.36, 0.44], [2.30, 0.76, 0.40, 0.34],
	[2.90, 0.80, 0.0, 0.0], [1.30, 0.66, 0.5, 0.4], [1.55, 0.66, 0.38, 0.62], [1.25, 0.62, 0.30, 0.62], [2.0, 0.86, 0.4, 0.6], [0.42, 0.16, 0.1, 0.1], [0.56, 0.16, 0.1, 0.1],
]
# realna dlugosc nadwozia w metrach (Mikrus jak Maluch, osobowe jak typowe kompakty, autobus miejski 12 m);
# model jest skalowany jednolicie, zeby miec te dlugosc (scale_cfg.gd → REAL_CARS)
const CAR_REAL_M := [3.1, 3.9, 4.6, 4.7, 4.5, 5.4, 5.3, 8.5, 12.0, 4.2, 4.7, 4.0, 6.6, 1.25, 1.75]


static func _c(h: String, a: float = 1.0) -> Color:
	var c := Color.html(h)
	c.a = a
	return c


static func _tone(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


# ---------------------------------------------------------------- ludzie
## kind: player, wind, chw, kon, kom, npc. Zwraca {mesh, scale, name}.
static func person(kind: String, rng: RandomNumberGenerator, boss := false) -> Dictionary:
	var mb := MeshBuilder.new()
	mb.soft = 0.36
	var skin := _c(SKINS[rng.randi() % SKINS.size()])
	var hair := _c(HAIRS[rng.randi() % HAIRS.size()])
	var top := _c(TOPS[rng.randi() % TOPS.size()])
	var bottom := _c(BOTTOMS[rng.randi() % BOTTOMS.size()])
	var shoes := _c("#222222")
	var hair_style := rng.randi() % 4        # 0 krotkie, 1 dlugie, 2 lysy, 3 czapka
	var outfit := 0                          # 0 kurtka, 1 sukienka, 2 garnitur
	var accessory := 0                       # 1 teczka, 2 torba, 3 plecak, 4 laska, 5 kapec, 6 pieczatka, 7 siatka
	var sc := rng.randf_range(0.92, 1.08)
	var width := 1.0
	var cap_col := _c(TOPS[rng.randi() % TOPS.size()])
	var glasses := false
	var tie := Color(0, 0, 0, 0)
	var nm := "Przechodzień"
	var accent := _c("#ffffff")
	if LOOKS.has(kind):
		var L: Array = LOOKS[kind]
		top = _c(L[0]); bottom = _c(L[1]); outfit = L[2]; hair_style = L[3]; accessory = L[4]
		sc = L[5] * rng.randf_range(0.97, 1.03) * (1.28 if boss else 1.0); width = L[6]; accent = _c(L[7])
		if kind == "krasnale":
			hair = _c("#f2f0ea")
	if HEROES.has(kind):
		var H: Array = HEROES[kind]
		skin = _c(SKINS[H[0]]); hair = _c(H[1]); top = _c(H[2]); bottom = _c(H[3]); outfit = H[4]; hair_style = H[5]; cap_col = _c(H[6]); accent = cap_col
		accessory = H[7]; sc = H[8]; width = H[9]; glasses = H[10]; nm = "Gracz"
	match kind:
		"player":
			skin = _c(SKINS[0]); hair = _c("#2a1e16"); top = _c("#2f6fb5"); bottom = _c("#2b3a55")
			hair_style = 3; cap_col = _c("#e8761f"); accessory = 3; sc = 1.0; nm = "Gracz"
		"wind":
			top = _c("#25272b"); bottom = _c("#25272b"); outfit = 2; accessory = 1; hair_style = 0
			hair = _c("#1d1a17"); tie = _c("#b02a2a"); sc = 1.02; nm = "Windykator"
		"chw":
			top = _c("#6b2d8a"); bottom = _c("#3a2a4a"); outfit = 2; hair_style = 0; hair = _c("#14110f")
			glasses = true; tie = _c("#e8d34a"); sc = 1.0; nm = "Pan z chwilówki"
		"kon":
			top = _c("#e8e4da"); bottom = _c("#4a5a78"); shoes = _c("#8a5a3a"); accessory = 5
			hair_style = rng.randi() % 3; width = 1.18; sc = 1.04; nm = "Konkubent"
		"kom":
			top = _c("#2f5a35"); bottom = _c("#27402c"); outfit = 2; accessory = 6; hair_style = 3
			cap_col = _c("#2f5a35"); sc = 1.14; width = 1.12; tie = _c("#b02a2a"); nm = "Komornik"
		"kid":
			sc = rng.randf_range(0.70, 0.80); hair_style = rng.randi() % 3; accessory = 3; nm = "Uczeń"
		"med":
			top = _c("#f2f4f4"); bottom = _c("#7fb0a8"); outfit = 1 if rng.randf() < 0.5 else 0; hair_style = rng.randi() % 2; nm = "Personel"
		"fanA", "plA":
			top = _c("#c8372d"); bottom = _c("#f0eee6"); hair_style = 3 if kind == "fanA" else rng.randi() % 3; cap_col = top; nm = "Kibic"; sc = 1.0
		"fanB", "plB":
			top = _c("#2f62b8"); bottom = _c("#1d2f55"); hair_style = 3 if kind == "fanB" else rng.randi() % 3; cap_col = top; nm = "Kibic"; sc = 1.0
		"worker":
			top = _c("#ff7a1a"); bottom = _c("#ff7a1a"); hair_style = 6; accent = _c("#f2c200"); top = _c("#ff7a1a"); sc = 1.0; width = 1.08; nm = "Drogowiec"
		"ref":
			top = _c("#17181b"); bottom = _c("#17181b"); hair_style = 0; sc = 1.0; nm = "Sędzia"
		"npc":
			var r := rng.randf()
			if r < 0.12:
				sc = rng.randf_range(0.70, 0.80)         # dziecko
				hair_style = rng.randi() % 3
				nm = "Dziecko"
			elif r < 0.45:
				outfit = 1                               # sukienka / kobieta
				hair_style = 1 if rng.randf() < 0.7 else 0
				nm = "Przechodzień"
			elif r < 0.60:
				hair = _c("#a8a8a8"); accessory = 4; sc *= 0.96; nm = "Senior"
			if kind == "npc" and accessory == 0:
				var a := rng.randf()
				if a < 0.15: accessory = 2
				elif a < 0.27: accessory = 3
				elif a < 0.35: accessory = 7
	var hw := 0.14 * width
	# nogi (limb 1,2)
	for side in [-1.0, 1.0]:
		var limb := 1.0 if side < 0 else 2.0
		mb.box(Vector3(side * 0.07 * width, 0.155, 0.0), Vector3(0.105, 0.31, 0.115), bottom, limb)
		mb.box(Vector3(side * 0.07 * width, 0.03, -0.02), Vector3(0.11, 0.06, 0.17), shoes, limb)
	# korpus
	if outfit == 3:
		mb.frustum(0.05, 0.53, [-0.19 * width, 0.19 * width, -0.15, 0.15], [-0.13 * width, 0.13 * width, -0.085, 0.085], top, top)
		mb.box(Vector3(0, 0.36, 0), Vector3(0.31 * width, 0.03, 0.22), accent)
	elif outfit == 1:
		mb.frustum(0.20, 0.52, [-0.17 * width, 0.17 * width, -0.11, 0.11], [-0.125 * width, 0.125 * width, -0.075, 0.075], top, top)
	else:
		mb.box(Vector3(0, 0.415, 0), Vector3(0.28 * width, 0.23, 0.165 * width), top, 0.0, _tone(top, 1.08))
		if outfit == 2:
			mb.box(Vector3(0, 0.50, -0.083), Vector3(0.10, 0.07, 0.01), _c("#f2f2ee"))      # kolnierz koszuli
			if tie.a > 0.0:
				mb.box(Vector3(0, 0.43, -0.088), Vector3(0.035, 0.16, 0.012), tie)
	# rece (limb 3,4)
	for side in [-1.0, 1.0]:
		var limb := 3.0 if side < 0 else 4.0
		var sleeve := top if kind != "kon" else skin
		mb.box(Vector3(side * (0.145 * width + 0.045), 0.40, 0.0), Vector3(0.075, 0.25, 0.085), sleeve, limb)
		mb.box(Vector3(side * (0.145 * width + 0.045), 0.265, 0.0), Vector3(0.07, 0.06, 0.075), skin, limb)
	# glowa
	mb.sphere(Vector3(0, 0.60, 0), Vector3(0.088, 0.098, 0.092), skin, 0.0, 9, 6)
	match hair_style:
		0:
			mb.sphere(Vector3(0, 0.625, 0.012), Vector3(0.094, 0.07, 0.097), hair, 0.0, 9, 4)
		1:
			mb.sphere(Vector3(0, 0.625, 0.012), Vector3(0.095, 0.072, 0.098), hair, 0.0, 9, 4)
			mb.box(Vector3(0, 0.55, 0.075), Vector3(0.17, 0.19, 0.045), hair)
		3:
			mb.sphere(Vector3(0, 0.628, 0.005), Vector3(0.096, 0.06, 0.098), cap_col, 0.0, 9, 4)
			mb.box(Vector3(0, 0.615, -0.098), Vector3(0.13, 0.014, 0.075), _tone(cap_col, 0.8))
			if kind == "kom":
				mb.box(Vector3(0, 0.66, -0.07), Vector3(0.035, 0.03, 0.01), _c("#d33a3a"))
		4:
			mb.sphere(Vector3(0, 0.62, 0.012), Vector3(0.112, 0.105, 0.112), top, 0.0, 9, 5)
			mb.sphere(Vector3(0, 0.75, 0.0), Vector3(0.05, 0.05, 0.17), accent, 0.0, 8, 4)          # bagietka na czubku
			mb.box(Vector3(0, 0.80, 0.0), Vector3(0.03, 0.01, 0.24), _c("#c0392b"))
		5:
			mb.cylinder_y(Vector3(0, 0.67, 0), 0.20, 0.018, accent, 0.0, 12)
			mb.cylinder_y(Vector3(0, 0.71, 0), 0.10, 0.07, _tone(accent, 0.92), 0.0, 10)
		6:
			mb.sphere(Vector3(0, 0.635, 0.0), Vector3(0.108, 0.085, 0.112), accent if kind == "ferajna" else top, 0.0, 9, 5)
			if kind == "prewencja":
				mb.box(Vector3(0, 0.61, -0.105), Vector3(0.15, 0.07, 0.015), _c("#7fa8c8"))
		7:
			mb.sphere(Vector3(0, 0.64, 0.0), Vector3(0.12, 0.05, 0.12), accent, 0.0, 9, 4)
			mb.frustum(0.65, 0.98, [-0.11, 0.11, -0.11, 0.11], [-0.01, 0.01, 0.03, 0.05], accent, accent)
			mb.box(Vector3(0, 0.52, -0.09), Vector3(0.15, 0.16, 0.05), _c("#f2f0ea"))                # broda
		8:
			mb.cylinder_y(Vector3(0, 0.71, 0), 0.17, 0.02, _c("#1f5fae"), 0.0, 14)
			mb.cylinder_y(Vector3(0, 0.725, 0), 0.11, 0.012, _c("#f4f4f0"), 0.0, 14)
			mb.cylinder_y(Vector3(0, 0.735, 0), 0.06, 0.012, _c("#1f5fae"), 0.0, 12)
			mb.box(Vector3(0, 0.42, 0), Vector3(0.30 * width, 0.03, 0.18), accent)
		9:
			mb.sphere(Vector3(0, 0.62, 0.012), Vector3(0.108, 0.10, 0.108), top, 0.0, 9, 5)
			for k in 3:
				mb.cylinder_y(Vector3(0, 0.73 + k * 0.045, 0), 0.055 - k * 0.012, 0.02, _c("#c98a4a"), 0.0, 9)
			mb.sphere(Vector3(0, 0.88, 0), Vector3(0.035, 0.035, 0.035), Color(accent.r, accent.g, accent.b, 0.5), 0.0, 7, 5)
		10:
			mb.sphere(Vector3(0, 0.625, 0.012), Vector3(0.094, 0.07, 0.097), _c("#b9b9b4"), 0.0, 9, 4)
			mb.box(Vector3(0, 0.70, 0), Vector3(0.22, 0.02, 0.03), _c("#33363b"))
			for sx in [-0.105, 0.105]:
				mb.sphere(Vector3(sx, 0.61, 0), Vector3(0.03, 0.05, 0.05), accent, 0.0, 7, 4)
		11:
			mb.sphere(Vector3(0, 0.625, 0.015), Vector3(0.115, 0.105, 0.115), top, 0.0, 9, 5)
			mb.box(Vector3(0, 0.655, -0.115), Vector3(0.17, 0.014, 0.09), _tone(top, 0.85))
		12:
			mb.cylinder_y(Vector3(0, 0.675, 0), 0.115, 0.03, top, 0.0, 12)
			mb.box(Vector3(0, 0.655, -0.115), Vector3(0.13, 0.014, 0.06), _c("#15171a"))
			mb.box(Vector3(0, 0.44, 0), Vector3(0.30 * width, 0.035, 0.18), accent)
		14:                                                          # foliowa czapka z golebiem
			for k in 7:
				var a := PI * 0.1 + k * PI * 0.8 / 6.0
				mb.box(Vector3(cos(a) * 0.12, 0.62, sin(a) * 0.12), Vector3(0.05, 0.05, 0.05), hair)
			mb.sphere(Vector3(0, 0.655, 0), Vector3(0.105, 0.075, 0.105), accent, 0.0, 7, 4)
			mb.sphere(Vector3(0, 0.76, 0.01), Vector3(0.05, 0.045, 0.085), _c("#8f9ab0"), 0.0, 7, 5)
			mb.sphere(Vector3(0, 0.80, -0.08), Vector3(0.03, 0.03, 0.03), _c("#5a7a72"), 0.0, 6, 4)
		13:
			mb.sphere(Vector3(0.02, 0.665, 0), Vector3(0.115, 0.04, 0.115), accent, 0.0, 9, 4)
	if boss:
		mb.cylinder_y(Vector3(0, 0.50, 0), 0.15 * width, 0.03, _c("#f2c200"), 0.0, 10)                # zloty lancuch szefa
	if glasses:
		mb.box(Vector3(0, 0.61, -0.088), Vector3(0.13, 0.03, 0.02), _c("#111111"))
	# akcesoria
	match accessory:
		1:
			mb.box(Vector3(0.20, 0.215, -0.03), Vector3(0.04, 0.12, 0.17), _c("#7a4a24"), 4.0)
		2:
			mb.box(Vector3(-0.185, 0.30, 0.0), Vector3(0.05, 0.13, 0.17), _c(TOPS[rng.randi() % TOPS.size()]), 0.0)
		3:
			var bc := _c("#e8761f") if kind == "player" else _c(TOPS[rng.randi() % TOPS.size()])
			mb.box(Vector3(0, 0.43, 0.125), Vector3(0.21, 0.21, 0.08), bc)
		4:
			mb.box(Vector3(0.20, 0.17, -0.06), Vector3(0.025, 0.34, 0.025), _c("#5a3a22"), 4.0)
		5:
			mb.box(Vector3(0.19, 0.22, -0.07), Vector3(0.07, 0.025, 0.15), _c("#8a5a3a"), 4.0)
		6:
			mb.box(Vector3(0.20, 0.22, -0.05), Vector3(0.09, 0.09, 0.11), _c("#8a8a82"), 4.0)
			mb.box(Vector3(0.20, 0.275, -0.05), Vector3(0.04, 0.03, 0.04), _c("#8a2a2a"), 4.0)
		7:
			mb.box(Vector3(0.19, 0.22, -0.03), Vector3(0.07, 0.14, 0.1), _c("#e8e4da"), 4.0)
		8:
			mb.box(Vector3(0.20, 0.30, -0.18), Vector3(0.022, 0.022, 0.60), _c("#8a6238"), 4.0)          # widly
			mb.box(Vector3(0.20, 0.30, -0.48), Vector3(0.13, 0.02, 0.02), _c("#9aa0a8"), 4.0)
			for sx in [-0.055, 0.0, 0.055]:
				mb.box(Vector3(0.20 + sx, 0.30, -0.56), Vector3(0.012, 0.014, 0.16), _c("#b8bec6"), 4.0)
		9:
			mb.box(Vector3(0.18, 0.40, -0.14), Vector3(0.09, 0.09, 0.13), _c("#e8e4da"), 4.0)            # megafon
			mb.box(Vector3(0.18, 0.40, -0.215), Vector3(0.14, 0.14, 0.03), _c("#c0392b"), 4.0)
		10:
			mb.box(Vector3(-0.10, 0.36, -0.17), Vector3(0.22, 0.34, 0.02), _c("#9fb8c8"))                # tarcza
	return {"mesh": mb.to_mesh(), "scale": sc, "name": nm}


# ---------------------------------------------------------------- samochody
static func car(body_type: int, rng: RandomNumberGenerator, paint := Color(0, 0, 0, 0)) -> Dictionary:
	var d: Array = CAR_DIMS[body_type]
	var L: float = d[0]
	var W: float = d[1]
	var hood: float = d[2]
	var cabin: float = d[3]
	var col := _c(CAR_COLORS[rng.randi() % CAR_COLORS.size()])
	if body_type == 8:
		col = _c(["#e8e4da", "#d9d4c8", "#c43c3c", "#3c6ec4"][rng.randi() % 4])
	if paint.a > 0.0:
		col = paint
	elif body_type == 9:
		col = _c(["#c0392b", "#3f7a35", "#2f6fb5"][rng.randi() % 3])
	if body_type == 10:
		col = _c("#dfe3e8")
	elif body_type == 11:
		col = _c("#e9e7dc")
	elif body_type == 12:
		col = _c("#55603a")
	var glass := _c("#26333f", 0.88)       # alfa 0,88 = szyba (object.gdshader)
	var dark := _c("#17181a")
	var roofc := col if rng.randf() > 0.2 else _tone(col, 0.82)
	var mb := MeshBuilder.new()
	mb.soft = 0.17
	var zf := -L * 0.5
	var zb := L * 0.5
	var hw := W * 0.5
	if body_type >= 13:                                          # hulajnoga i rower: kolo, rama, kierownica
		mb.soft = 0.0
		var fr := _c("#23272f") if body_type == 13 else _c(["#c43c3c", "#2f6fb5", "#3d8b5a", "#e0a43a"][rng.randi() % 4])
		var wr := 0.055 if body_type == 13 else 0.12
		for zz in [zf + wr, zb - wr]:
			mb.box(Vector3(0, wr, zz), Vector3(0.025, wr * 2.0, wr * 1.4), dark)
			mb.box(Vector3(0, wr, zz), Vector3(0.028, wr * 1.4, wr * 2.0), dark)
		mb.box(Vector3(0, 0.07 if body_type == 13 else 0.20, 0.01), Vector3(0.09 if body_type == 13 else 0.03, 0.025, L * 0.66), fr)
		if body_type == 13:
			mb.box(Vector3(0, 0.086, 0.01), Vector3(0.07, 0.006, L * 0.5), _c("#d6f03a"))
		else:
			mb.box(Vector3(0, 0.30, zb - 0.18), Vector3(0.07, 0.03, 0.12), dark)
			mb.box(Vector3(0, 0.25, zb - 0.18), Vector3(0.025, 0.1, 0.025), fr)
		mb.box(Vector3(0, 0.22, zf + 0.05), Vector3(0.022, 0.32, 0.022), fr)
		mb.box(Vector3(0, 0.37, zf + 0.06), Vector3(0.24, 0.025, 0.025), dark)
		mb.box(Vector3(0, 0.34, zf + 0.03), Vector3(0.05, 0.04, 0.03), _c("#fff2b0", 0.5))
		mb.box(Vector3(0, 0.12, zb - 0.01), Vector3(0.05, 0.03, 0.02), _c("#d02020", 0.5))
		var kk := ScaleCfg.m(CAR_REAL_M[body_type]) / L
		return {"mesh": mb.to_mesh(), "length": L * kk, "width": W * kk, "scale": kk, "name": BODY_NAMES[body_type]}
	# kola
	for sx in [-1.0, 1.0]:
		for zz in [zf + L * 0.20, zb - L * 0.20]:
			mb.box(Vector3(sx * (hw - 0.02), 0.085, zz), Vector3(0.10, 0.17, 0.21), dark)
	if body_type == 9:
		# traktor: waska maska, kabina z tylu, duze tylne kola
		mb.box(Vector3(0, 0.30, zf + 0.36), Vector3(W * 0.42, 0.22, 0.72), col)
		mb.box(Vector3(0, 0.26, zb - 0.32), Vector3(W * 0.55, 0.26, 0.55), col)
		mb.frustum(0.40, 0.74, [-0.21, 0.21, zb - 0.58, zb - 0.10], [-0.18, 0.18, zb - 0.54, zb - 0.14], glass, _tone(col, 1.1))
		mb.cylinder_y(Vector3(0.09, 0.50, zf + 0.34), 0.022, 0.26, dark, 0.0, 6)
		for sx in [-1.0, 1.0]:
			mb.box(Vector3(sx * (hw - 0.06), 0.19, zb - 0.30), Vector3(0.13, 0.38, 0.42), dark)
			mb.box(Vector3(sx * (hw - 0.06), 0.19, zb - 0.30), Vector3(0.135, 0.14, 0.16), _c("#e0c33a"))
	elif body_type == 12:
		mb.box(Vector3(0, 0.32, 0), Vector3(W, 0.36, L), col)
		mb.frustum(0.50, 0.72, [-hw + 0.04, hw - 0.04, zf + 0.35, zb - 0.25], [-hw + 0.12, hw - 0.12, zf + 0.5, zb - 0.35], _tone(col, 0.85), _tone(col, 1.12))
		mb.box(Vector3(0, 0.55, zf + 0.40), Vector3(W * 0.62, 0.09, 0.03), glass)
		mb.cylinder_y(Vector3(0, 0.78, 0.1), 0.15, 0.10, _tone(col, 0.7), 0.0, 10)
		mb.box(Vector3(0, 0.79, -0.2), Vector3(0.05, 0.05, 0.4), dark)
	elif body_type == 8:
		# autobus: dlugie, wysokie nadwozie z pasem okien
		mb.box(Vector3(0, 0.40, 0), Vector3(W, 0.52, L), col, 0.0, roofc)
		for sx in [-1.0, 1.0]:
			mb.box(Vector3(sx * (hw + 0.002), 0.50, 0.05), Vector3(0.012, 0.18, L * 0.86), glass)
		mb.box(Vector3(0, 0.50, zf - 0.002), Vector3(W * 0.88, 0.2, 0.012), glass)
		mb.box(Vector3(0, 0.67, 0.2), Vector3(0.32, 0.06, 0.5), _tone(roofc, 0.85))
	elif body_type == 7:
		# ciezarowka: kabina + skrzynia
		mb.box(Vector3(0, 0.25, zf + 0.32), Vector3(W, 0.30, 0.62), col)
		mb.frustum(0.38, 0.68, [-hw + 0.02, hw - 0.02, zf + 0.04, zf + 0.60], [-hw + 0.07, hw - 0.07, zf + 0.12, zf + 0.54], glass, roofc)
		var cargo := _c(["#d9d4c8", "#e8e4da", "#8a9aa8", "#c9b27a"][rng.randi() % 4])
		mb.box(Vector3(0, 0.46, zb - 0.78), Vector3(W + 0.02, 0.62, 1.52), cargo, 0.0, _tone(cargo, 1.05))
		mb.box(Vector3(0, 0.12, 0.2), Vector3(W * 0.7, 0.08, L * 0.9), dark)
	elif body_type == 6:
		# pickup: kabina z przodu, skrzynia otwarta
		mb.box(Vector3(0, 0.22, zf + 0.5), Vector3(W, 0.22, 1.0), col)
		mb.frustum(0.33, 0.58, [-hw + 0.03, hw - 0.03, zf + hood, zf + hood + cabin + 0.1], [-hw + 0.08, hw - 0.08, zf + hood + 0.1, zf + hood + cabin - 0.04], glass, roofc)
		mb.box(Vector3(0, 0.30, zb - 0.38), Vector3(W, 0.16, 0.76), _tone(col, 0.9))
		mb.box(Vector3(0, 0.385, zb - 0.38), Vector3(W - 0.14, 0.02, 0.62), _c("#3a3631"))
	elif body_type == 5:
		# furgon: wysoki, jednobryłowy
		mb.box(Vector3(0, 0.40, 0), Vector3(W, 0.46, L), col, 0.0, roofc)
		mb.frustum(0.52, 0.64, [-hw + 0.01, hw - 0.01, zf, zf + 0.34], [-hw + 0.03, hw - 0.03, zf + 0.1, zf + 0.32], glass, glass)
		for sx in [-1.0, 1.0]:
			mb.box(Vector3(sx * (hw + 0.002), 0.50, zf + 0.22), Vector3(0.012, 0.14, 0.3), glass)
	else:
		# osobowe: korpus + kabina
		var bh := 0.26 if body_type != 4 else 0.32
		var bt := {10: 2, 11: 1}.get(body_type, body_type) as int
		mb.box(Vector3(0, 0.13 + bh * 0.5, 0), Vector3(W, bh, L), col)
		var cz0 := zf + hood
		var cz1 := cz0 + cabin
		if body_type == 4:
			mb.frustum(0.34, 0.62, [-hw + 0.02, hw - 0.02, cz0 - 0.05, cz1], [-hw + 0.08, hw - 0.08, cz0 + 0.1, cz1 - 0.04], glass, roofc)
		elif bt == 3 or bt == 1 or bt == 0:
			mb.frustum(0.36, 0.58, [-hw + 0.03, hw - 0.03, cz0, cz1], [-hw + 0.08, hw - 0.08, cz0 + 0.12, cz1 - 0.03], glass, roofc)
		else:
			mb.frustum(0.36, 0.57, [-hw + 0.03, hw - 0.03, cz0, cz1], [-hw + 0.08, hw - 0.08, cz0 + 0.14, cz1 - 0.16], glass, roofc)
		# pasek / dodatki
		var r := rng.randf()
		if body_type >= 10:
			var stripe := _c("#1f55b5") if body_type == 10 else _c("#6d8f2f")
			for sx in [-1.0, 1.0]:
				mb.box(Vector3(sx * (hw + 0.003), 0.27, 0), Vector3(0.01, 0.08, L * 0.94), stripe)
			mb.box(Vector3(0, 0.395, zf + hood * 0.5), Vector3(W * 0.7, 0.006, hood * 0.7), stripe)
			mb.box(Vector3(0, 0.605, (cz0 + cz1) * 0.5), Vector3(W * 0.62, 0.05, 0.10), _c("#2f6bff" if body_type == 10 else "#ffb020", 0.5))
		elif r < 0.15:
			var sc := _tone(col, 0.55) if col.get_luminance() > 0.4 else _c("#e8e4da")
			mb.box(Vector3(0, 0.395, 0), Vector3(0.09, 0.006, L * 0.98), sc)
		elif r < 0.30 and (body_type == 3 or body_type == 4):
			mb.box(Vector3(0, 0.595, (cz0 + cz1) * 0.5), Vector3(W * 0.66, 0.025, cabin * 0.8), dark)
		elif r < 0.36 and body_type == 2:
			mb.box(Vector3(0, 0.60, (cz0 + cz1) * 0.5), Vector3(0.18, 0.05, 0.10), _c("#f2c200", 0.5))
	if body_type < 7 or body_type == 10 or body_type == 11:            # lusterka, listwy, tablica, rysy maski i drzwi
		var line := _tone(col, 0.62)
		for sx in [-1.0, 1.0]:
			mb.box(Vector3(sx * (hw + 0.035), 0.36, zf + maxf(hood, 0.26) + 0.10), Vector3(0.07, 0.045, 0.05), dark)
			mb.quad(Vector3(sx * hw * 0.70, 0.3935, zf + 0.06), Vector3(sx * hw * 0.70 + 0.008, 0.3935, zf + 0.06), Vector3(sx * hw * 0.80 + 0.008, 0.3935, zf + hood), Vector3(sx * hw * 0.80, 0.3935, zf + hood), line, Vector3.UP)
		mb.box(Vector3(0, 0.17, zb + 0.032), Vector3(0.16, 0.045, 0.006), _c("#eeeeea"))
		mb.box(Vector3(0, 0.21, zf - 0.006), Vector3(W * 0.44, 0.06, 0.02), dark)
	# swiatla i zderzaki
	for sx in [-1.0, 1.0]:
		mb.box(Vector3(sx * (hw - 0.11), 0.26, zf - 0.004), Vector3(0.10, 0.05, 0.02), _c("#fff2b0", 0.5))
		mb.box(Vector3(sx * (hw - 0.10), 0.27, zb + 0.004), Vector3(0.10, 0.05, 0.02), _c("#d02020", 0.5))
	mb.box(Vector3(0, 0.15, zf - 0.01), Vector3(W + 0.01, 0.07, 0.04), dark)
	mb.box(Vector3(0, 0.15, zb + 0.01), Vector3(W + 0.01, 0.07, 0.04), dark)
	var k := 1.0
	if ScaleCfg.REAL_CARS:
		k = ScaleCfg.m(CAR_REAL_M[body_type]) / L
	return {"mesh": mb.to_mesh(), "length": L * k, "width": W * k, "scale": k,
		"name": "%s %s" % [BRANDS[rng.randi() % BRANDS.size()], BODY_NAMES[body_type]]}


# ---------------------------------------------------------------- otoczenie
## Drzewo widziane z gory: trzy poziome korony na roznych wysokosciach (paralaksa), rysowane shaders/tree.gdshader.
static func tree() -> ArrayMesh:
	var mb := MeshBuilder.new()
	for q in [[0.55, 1.0, 0.66, 0.0], [0.95, 0.74, 0.88, 0.55], [1.25, 0.42, 1.0, -0.8]]:
		var pts := []
		for o in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var v: Vector2 = (o * float(q[1])).rotated(q[3])
			pts.append(Vector3(v.x, q[0], v.y))
		var c := Color(q[2], q[2], q[2], 1.0)
		mb.quad(pts[0], pts[1], pts[2], pts[3], c, Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	return mb.to_mesh()


static func tree_shadow() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.quad(Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Color.WHITE, Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	return mb.to_mesh()


static func lamp() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.cylinder_y(Vector3(0, 0.55, 0), 0.025, 1.1, _c("#4a4d52"), 0.0, 6)
	mb.box(Vector3(0, 1.1, -0.08), Vector3(0.1, 0.035, 0.22), _c("#3c3f44"))
	mb.box(Vector3(0, 1.075, -0.15), Vector3(0.09, 0.02, 0.09), _c("#fff2b0", 0.5))
	return mb.to_mesh()


## Przedmioty do rzucania: {name, mesh, stun, text}
static func items() -> Array:
	var list := []
	var specs := [
		["Kamień", 0.9, "Au!"],
		["Puszka", 0.7, "Puszką?!"],
		["Butelka", 1.3, "Moja głowa!"],
		["Bułka", 0.5, "Bułka?!"],
		["Kapeć", 0.8, "Kapeć!?"],
		["Pilot", 1.0, "Pilot od telewizora!"],
		["Petarda", 2.4, "Moje uszy!"],
	]
	for i in specs.size():
		var mb := MeshBuilder.new()
		match i:
			0: mb.sphere(Vector3(0, 0, 0), Vector3(0.07, 0.06, 0.07), _c("#7d7f82"), 0.0, 6, 4)
			1: mb.cylinder_y(Vector3(0, 0, 0), 0.05, 0.11, _c("#c9ccd0"), 0.0, 7)
			2:
				mb.cylinder_y(Vector3(0, 0, 0), 0.04, 0.14, _c("#4aa05a"), 0.0, 7)
				mb.cylinder_y(Vector3(0, 0.1, 0), 0.02, 0.07, _c("#4aa05a"), 0.0, 6)
			3: mb.sphere(Vector3(0, 0, 0), Vector3(0.09, 0.06, 0.07), _c("#c99a5a"), 0.0, 7, 4)
			4: mb.box(Vector3(0, 0, 0), Vector3(0.07, 0.025, 0.16), _c("#9a6a4a"))
			5: mb.box(Vector3(0, 0, 0), Vector3(0.05, 0.025, 0.14), _c("#222426"))
			6:
				mb.cylinder_y(Vector3(0, 0, 0), 0.035, 0.13, _c("#d23a2e"), 0.0, 7)
				mb.cylinder_y(Vector3(0, 0.09, 0), 0.008, 0.05, _c("#e8d9a8"), 0.0, 5)
				mb.sphere(Vector3(0, 0.13, 0), Vector3(0.022, 0.022, 0.022), _c("#ffb040", 0.5), 0.0, 5, 4)   # zarzacy sie loncik (swieci w nocy)
		list.append({"name": specs[i][0], "mesh": mb.to_mesh(), "stun": specs[i][1], "text": specs[i][2], "boom": specs[i][0] == "Petarda"})
	return list


## Znaczniki okazji lezace w swiecie (heroes.gd).
static func op(kind: String) -> ArrayMesh:
	var mb := MeshBuilder.new()
	match kind:
		"trunek":
			mb.cylinder_y(Vector3(0, 0.09, 0), 0.04, 0.18, _c("#3f8a4a"), 0.0, 8)
			mb.cylinder_y(Vector3(0, 0.21, 0), 0.018, 0.08, _c("#3f8a4a"), 0.0, 6)
			mb.cylinder_y(Vector3(0.13, 0.03, 0.06), 0.035, 0.06, _c("#c9ccd0"), 0.0, 7)
		"krysztal":
			for q in [[0.0, 0.0, 0.16], [0.07, 0.04, 0.10], [-0.06, 0.05, 0.08]]:
				mb.frustum(0.0, q[2], [q[0] - 0.035, q[0] + 0.035, q[1] - 0.035, q[1] + 0.035], [q[0] - 0.008, q[0] + 0.008, q[1] - 0.008, q[1] + 0.008], _c("#8ff0ff", 0.5), _c("#d8fbff", 0.5))
		"rower":
			return car(14, RandomNumberGenerator.new())["mesh"]
		"golab":
			mb.sphere(Vector3(0, 0.08, 0), Vector3(0.06, 0.06, 0.10), _c("#8f9ab0"), 0.0, 8, 5)
			mb.sphere(Vector3(0, 0.15, -0.09), Vector3(0.035, 0.035, 0.035), _c("#5a7a72"), 0.0, 7, 5)
			mb.box(Vector3(0, 0.145, -0.135), Vector3(0.012, 0.012, 0.03), _c("#e8a03a"))
			mb.box(Vector3(0, 0.08, 0.12), Vector3(0.06, 0.012, 0.09), _c("#6a7488"))
		"lawka":
			for z in 3:
				mb.box(Vector3(0, 0.15, -0.07 + z * 0.07), Vector3(0.62, 0.02, 0.055), _c("#8a5a3a"))
			mb.box(Vector3(0, 0.27, 0.12), Vector3(0.62, 0.14, 0.02), _c("#8a5a3a"))
			for sx in [-0.26, 0.26]:
				mb.box(Vector3(sx, 0.07, 0), Vector3(0.03, 0.15, 0.18), _c("#3a3d42"))
		"kurs":
			mb.box(Vector3(0, 0.12, 0), Vector3(0.24, 0.24, 0.24), _c("#e8651f"))
			mb.box(Vector3(0, 0.245, 0), Vector3(0.25, 0.02, 0.06), _c("#f4f1e6"))
		"gniazdko":
			mb.box(Vector3(0, 0.14, 0), Vector3(0.12, 0.28, 0.08), _c("#e8e8e4"))
			mb.box(Vector3(0, 0.20, 0.045), Vector3(0.05, 0.05, 0.01), _c("#5aff8a", 0.5))
		_:
			mb.box(Vector3(0, 0.15, 0), Vector3(0.2, 0.3, 0.05), _c("#f4f1e6"))
			mb.box(Vector3(0, 0.24, 0.03), Vector3(0.14, 0.05, 0.01), _c("#1f55b5", 0.6))
	return mb.to_mesh()


static func coin() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.cylinder_y(Vector3(0, 0, 0), 0.13, 0.035, _c("#f2c200"), 0.0, 10, _c("#ffe066"))
	return mb.to_mesh()


static func pickup_bag() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 0.07, 0), Vector3(0.22, 0.14, 0.16), _c("#8a6a3a"))
	mb.box(Vector3(0, 0.15, 0), Vector3(0.16, 0.03, 0.05), _c("#5a4128"))
	return mb.to_mesh()
