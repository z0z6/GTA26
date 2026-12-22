extends Node3D
## Wydarzenia: jarmarki, festyny, wiece fikcyjnych partii i mecze na prawdziwym boisku. Rozklad tygodnia zalezy od obszaru.
## Miejsce jest budowane, gdy gracz sie zblizy. Widownia to crowd.gd, przeszkody ida do world.add_block.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const REACH := 85.0
const DAYS := ["poniedziałek", "wtorek", "środa", "czwartek", "piątek", "sobota", "niedziela"]
const WEEK := [
	[["wiec", 15.0, 19.0, "pss"]],
	[["jarmark", 7.0, 14.0, ""]],
	[["mecz", 16.0, 19.5, ""]],
	[["wiec", 15.0, 19.0, "rrr"]],
	[["jarmark", 7.0, 14.0, ""], ["festyn", 17.0, 24.0, ""]],
	[["mecz", 12.5, 16.0, ""], ["festyn", 17.0, 24.0, ""]],
	[["festyn", 13.0, 21.0, ""]],
]
const NAMES := {"jarmark": "Jarmark", "festyn": "Festyn", "wiec": "Wiec", "mecz": "Mecz"}
const CLUBS := {"makow": "Kałuża Mąków", "pultusk": "Długi Rynek Bułtusk", "przasnysz": "Zegar Krzasnysz", "ciechanow": "Baszta Piechanów", "rozan": "Fort Rużan",
	"ostroleka": "Kurpik Ustrołęka", "mlawa": "Szabla Bława", "serock": "Fala Sorock"}
const SPEECH := {
	"pss": ["Obywatele… ciszej, obywatele…", "Zakażemy kosiarek przed dziewiątą. I po dziewiątej!", "Każdy klakson to krzywda!", "Oklaski prosimy w rękawiczkach.", "Cisza nocna, cisza dzienna, cisza bezterminowa!"],
	"rrr": ["Kto jedzie prosto, ten nie skręci w przyszłość!", "Rondo w każdej wsi! Dwa w Tarniewie!", "Skrzyżowanie to przeżytek!", "Pytają mnie: po co? Odpowiadam: dookoła!", "Pierwszeństwo dla tych, co już są w środku!"],
	"tlum": ["Brawo!", "A chodnik kiedy?", "Dziura na Polnej!", "Hańba!", "Kiełbasa będzie?", "Głośniej!", "Ciszej!"],
	"festyn": ["Jeszcze jeden!", "Kto zgubił dziecko?", "Loteria, każdy los wygrywa!", "Watę cukrową poproszę!", "Zespół z Piechanowa podobno."],
	"jarmark": ["Skarpety! Pięć par, dycha!", "Jajka od szczęśliwej kury!", "Pani zobaczy, prawie oryginał!", "Ogórki, małosolne!", "Czego pan szuka?"],
	"mecz": ["Sędzia kalosz!", "Podaj!", "Jeeest!", "Spalony był!", "Do przodu!"]}

var game
var world
var today: Array = []               # {kind, h0, h1, fac, pos, ang, name, on, node, ...}
var says: Array = []                # dymki tlumu: {pos, text, t, col}
var _day := -1
var _reg := ""
var _mus: AudioStreamPlayer
var _say_t := 2.0
var _ball_mesh: ArrayMesh


func setup(g) -> void:
	game = g
	world = g.world
	_mus = AudioStreamPlayer.new()
	add_child(_mus)


static func plan(region: String, day: int) -> Array:
	var shift: int = maxi(0, CLUBS.keys().find(region))
	return WEEK[(day + shift * 2) % 7] if shift > 0 else WEEK[day % 7]


func reset() -> void:
	for e in today:
		_stop(e)
	today.clear()
	says.clear()
	_day = -1


func _start_day() -> void:
	for e in today:
		_stop(e)
	today.clear()
	_day = game.day
	_reg = world.region
	for q in plan(_reg, _day):
		var e := {"kind": q[0], "h0": q[1], "h1": q[2], "fac": q[3], "on": false, "node": null, "said": false}
		var c: Vector2 = world.center
		var r := 7.0
		match q[0]:
			"jarmark":
				var m: Vector2 = world.poi_pos("market")
				c = world.place_pos("Jarmark") if _reg == "makow" else m if m != Vector2.INF else c
			"festyn":
				var m: Vector2 = world.poi_pos("park")
				c = world.place_pos("Zalew") if _reg == "makow" else m if m != Vector2.INF else c
				r = 8.0
			"wiec":
				r = 5.0
			"mecz":
				var best := []
				for p in world.poi.get("pitch", []):
					var v: float = float(p[1]) * float(p[2]) - p[0].distance_to(world.center) * 0.35
					if best.is_empty() or v > best[0]:
						best = [v, p]
				if best.is_empty():
					continue
				e["pos"] = best[1][0]
				e["len"] = float(best[1][1])
				e["wid"] = float(best[1][2])
				e["ang"] = float(best[1][3])
		if q[0] != "mecz":
			e["pos"] = _open(c, r)
			e["ang"] = 0.0
		e["name"] = NAMES[q[0]]
		if q[0] == "wiec":
			e["name"] = "Wiec: " + game.Factions.LIST[q[3]]["short"]
		today.append(e)


## Wolny, plaski kawalek ziemi o promieniu r jak najblizej punktu c.
func _open(c: Vector2, r: float) -> Vector2:
	for rr in [r, r * 0.7, r * 0.45]:
		for ring in 26:
			var n := maxi(1, ring * 5)
			for i in n:
				var q := c + Vector2.from_angle(TAU * i / n) * ring * 2.2
				if _free(q, rr):
					return q
	return world.find_start(Vector2i(c))


func _free(q: Vector2, r: float) -> bool:
	var n := int(r / 1.4)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var p := q + Vector2(i, j) * 1.4
			if p.distance_to(q) > r:
				continue
			var a := floori(p.x)
			var b := floori(p.y)
			var c: int = world._v(a, b) >> 4
			if c == 7 or c == 12 or c == 13 or c == 6 or (c >= 8 and c <= 11) or world.cov_at(a, b) > 0:
				return false
	return true


func running(kind := "") -> Dictionary:
	var h: float = game.clock * 24.0
	for e in today:
		if (kind == "" or e["kind"] == kind) and h >= e["h0"] and h < e["h1"]:
			return e
	return {}


func tick(dt: float) -> void:
	if _day != game.day or _reg != world.region:
		_start_day()
	var h: float = game.clock * 24.0
	var pp: Vector2 = game.player_pos()
	for i in range(says.size() - 1, -1, -1):
		says[i]["t"] -= dt
		if says[i]["t"] <= 0.0:
			says.remove_at(i)
	var music := 99.0
	_say_t -= dt
	for e in today:
		var live: bool = h >= e["h0"] and h < e["h1"]
		if live and not e["said"]:
			e["said"] = true
			if game.state == "play":
				game.hud.message("%s: teraz! Szukaj fioletowej gwiazdki na mapie. Koniec o %d:%02d." % [e["name"], int(e["h1"]) % 24, int(fposmod(e["h1"], 1.0) * 60)])
		var d: float = pp.distance_to(e["pos"])
		if live and not e["on"] and d < REACH:
			_build(e)
		elif e["on"] and (not live or d > REACH + 20.0):
			_stop(e)
		if not e["on"]:
			continue
		if e["kind"] == "festyn":
			music = minf(music, d)
			if h > 21.8 and game.rng.randf() < dt * 0.8:
				game.fx.fireworks(e["pos"] + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(2.0, 6.0))
				game.sfx.at("rocket", e["pos"], 0.4)
		elif e["kind"] == "mecz":
			_match(e, dt)
		if _say_t <= 0.0 and d < 26.0:
			_say_t = game.rng.randf_range(1.6, 4.0)
			_chatter(e)
	_music(music)


func _chatter(e: Dictionary) -> void:
	var own: String = "ev:" + String(e["kind"])
	if e["kind"] == "wiec" and game.rng.randf() < 0.6:
		_say(e["pos"] + Vector2(0, -3.6), SPEECH[e["fac"]].pick_random(), game.Factions.color(e["fac"]))
		if game.rng.randf() < 0.45:
			game.sfx.at("clap", e["pos"], 0.7)
		return
	var c := []
	for w in game.crowd.people:
		if w.own == own:
			c.append(w)
	if not c.is_empty():
		var w = c[game.rng.randi() % c.size()]
		_say(w.pos, SPEECH["tlum" if e["kind"] == "wiec" else e["kind"]].pick_random(), Color("#15181c"))


func _say(p: Vector2, t: String, col: Color) -> void:
	says.append({"pos": p, "text": t, "t": 2.6, "col": col})
	game.sfx.voice(hash(t), p, t.length() > 24)


func _music(d: float) -> void:
	if game.sfx._mute:
		return
	if d < 45.0:
		if not _mus.playing:
			var s: AudioStreamOggVorbis = load("res://audio/m_brass.ogg")
			s.loop = true
			_mus.stream = s
			_mus.play()
		_mus.volume_db = lerpf(-8.0, -42.0, clampf(d / 45.0, 0.0, 1.0))
	elif _mus.playing:
		_mus.stop()


func _stop(e: Dictionary) -> void:
	if not e["on"]:
		return
	e["on"] = false
	e["node"].queue_free()
	e["node"] = null
	game.crowd.remove_own("ev:" + String(e["kind"]))
	for s in e.get("spots", []):
		game.spots.erase(s)
	e["spots"] = []
	rebuild_blocks()


## Odtwarza przeszkody wydarzen i robot drogowych.
func rebuild_blocks() -> void:
	world.clear_blocks()
	for o in today:
		if o["on"]:
			for b in o["blocks"]:
				world.add_block(b[0], b[1], b[2])
	game.roadlife.add_blocks()


# ------------------------------------------------------------------ budowa
func _build(e: Dictionary) -> void:
	e["on"] = true
	e["blocks"] = []
	e["spots"] = []
	e["lights"] = []
	var root := Node3D.new()
	root.position = Vector3(e["pos"].x, 0, e["pos"].y)
	root.rotation.y = -float(e["ang"])
	add_child(root)
	e["node"] = root
	var mb := MeshBuilder.new()
	match e["kind"]:
		"jarmark":
			_jarmark(e, mb)
		"festyn":
			_festyn(e, mb)
		"wiec":
			_wiec(e, mb)
		"mecz":
			_pitch(e, mb)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = world.obj_mat
	root.add_child(mi)
	for b in e["blocks"]:
		world.add_block(b[0], b[1], b[2])


func _sp(e: Dictionary, off: Vector2, kind: String, label: String) -> void:
	var s := {"pos": e["pos"] + off, "kind": kind, "fac": e["fac"], "label": label}
	e["spots"].append(s)
	game.spots.append(s)


func _stall(e: Dictionary, mb, o: Vector2, col: Color, lit := true) -> void:
	mb.box(Vector3(o.x, 0.16, o.y), Vector3(0.95, 0.32, 0.42), Color("#a58a63"))
	for k in 7:
		mb.box(Vector3(o.x - 0.45 + k * 0.15, 0.56, o.y - 0.12), Vector3(0.15, 0.025, 0.62), col if k % 2 == 0 else Color("#f2eee2"))
	for sx in [-0.5, 0.5]:
		mb.cylinder_y(Vector3(o.x + sx, 0.28, o.y - 0.38), 0.014, 0.56, Color("#8a8d92"), 0.0, 5)
	for k in 9:
		var c: Color = [Color("#d8452e"), Color("#e8b93a"), Color("#6fa04a"), Color("#e8e0c8"), Color("#8a5a9a")][(k + int(absf(o.x * 7.0))) % 5]
		mb.box(Vector3(o.x - 0.4 + k * 0.1, 0.35, o.y + 0.12 + (k % 2) * 0.05), Vector3(0.075, 0.06, 0.08), c)
	e["blocks"].append([e["pos"] + o, Vector2(0.48, 0.2), 0.0])
	if lit:
		e["lights"].append([e["pos"] + o + Vector2(0, 0.3), 2.8, Color(1.0, 0.85, 0.55), 0.7])


func _people(e: Dictionary, n: int, f: Callable, energy := 0.4) -> void:
	for i in n:
		var p: Vector2 = f.call(i)
		if world.is_solid_at(p):
			continue
		var w = game.crowd.add(p, game.rng.randi() % 12, "ev:" + String(e["kind"]), "stand")
		w.spd = energy
		w.goal = p


func _face(e: Dictionary, target: Vector2) -> void:
	for w in game.crowd.people:
		if w.own == "ev:" + String(e["kind"]) and w.mode == "stand":
			w.face = (target - w.pos).normalized()


func _jarmark(e: Dictionary, mb) -> void:
	var cols := [Color("#c0392b"), Color("#2f6fb5"), Color("#3d8b5a"), Color("#e0a43a"), Color("#7a4aa0")]
	for r in 2:
		for i in 5:
			_stall(e, mb, Vector2(-3.4 + i * 1.7, -2.6 + r * 3.6), cols[(i + r * 2) % 5])
	_sp(e, Vector2(-1.7, 1.6), "shop", "Kram z różnościami")
	_sp(e, Vector2(1.7, 1.6), "food", "Małosolne ze słoika, 8 zł")
	_people(e, 30, func(i): return e["pos"] + Vector2(game.rng.randf_range(-4.2, 4.2), (-2.05 if i % 3 == 0 else 1.55 if i % 3 == 1 else game.rng.randf_range(-1.5, 0.3)) + game.rng.randf_range(-0.1, 0.25)), 0.02)
	for w in game.crowd.people:
		if w.own == "ev:jarmark":
			if game.rng.randf() < 0.45:
				w.mode = "idle"
				w.goal = e["pos"] + Vector2(0, -0.6)
			else:
				w.face = Vector2(0, -1)


func _festyn(e: Dictionary, mb) -> void:
	# scena z dachem, kolumnami i swiatlami
	mb.box(Vector3(0, 0.12, -5.2), Vector3(4.4, 0.24, 1.7), Color("#3a3d44"))
	mb.box(Vector3(0, 0.75, -6.0), Vector3(4.4, 1.0, 0.06), Color("#6b2d8a"))
	for k in 11:                                            # pasy na dmuchanym zamku
		mb.box(Vector3(3.6 + k * 0.2, 0.365, 4.35), Vector3(0.1, 0.012, 1.2), Color("#e8b93a"))
	for sx in [-2.1, 2.1]:
		mb.box(Vector3(sx, 0.55, -4.5), Vector3(0.34, 0.8, 0.3), Color("#17181b"))
		mb.cylinder_y(Vector3(sx, 0.9, -5.9), 0.04, 1.8, Color("#9a9da2"), 0.0, 6)
	for k in 9:
		mb.box(Vector3(-2.0 + k * 0.5, 0.26, -4.42), Vector3(0.12, 0.05, 0.05), Color([1.0, 0.3, 1.0][k % 3], [0.4, 1.0, 0.8][k % 3], [0.4, 0.5, 0.2][k % 3], 0.5))
	e["blocks"].append([e["pos"] + Vector2(0, -5.2), Vector2(2.2, 0.85), 0.0])
	var cols := [Color("#d8452e"), Color("#e8b93a"), Color("#3f8fd9"), Color("#3d8b5a")]
	for i in 4:
		_stall(e, mb, Vector2(-6.0 if i < 2 else 6.0, -1.4 + (i % 2) * 2.2), cols[i])
	# dmuchany zamek
	for q in [[0.0, 0.18, 0.0, 2.2, 0.36, 1.8, 0], [-0.95, 0.6, -0.75, 0.32, 0.9, 0.32, 1], [0.95, 0.6, -0.75, 0.32, 0.9, 0.32, 1], [0.0, 0.5, -0.8, 1.6, 0.4, 0.24, 2]]:
		mb.box(Vector3(4.6 + q[0], q[1], 4.2 + q[2]), Vector3(q[3], q[4], q[5]), cols[q[6]])
	e["blocks"].append([e["pos"] + Vector2(4.6, 3.6), Vector2(1.1, 0.4), 0.0])
	# choragiewki i balony
	for k in 40:
		var a := k / 40.0
		mb.box(Vector3(-6.6 + a * 13.2, 1.25 - sin(a * PI * 4.0) * sin(a * PI * 4.0) * 0.25, -2.9), Vector3(0.14, 0.02, 0.16), cols[k % 4])
	for k in 12:
		var a := TAU * k / 12.0
		mb.sphere(Vector3(-5.2 + cos(a) * 0.35, 0.8 + (k % 3) * 0.16, 4.0 + sin(a) * 0.35), Vector3(0.12, 0.15, 0.12), cols[k % 4], 0.0, 7, 5)
	for i in 3:
		var w = game.crowd.add(e["pos"] + Vector2(-1.2 + i * 1.2, -5.0), 3 + i * 2, "ev:festyn", "stand")
		w.face = Vector2(0, 1)
		w.spd = 1.6
	_people(e, 46, func(_i): return e["pos"] + Vector2(game.rng.randf_range(-3.8, 3.8), game.rng.randf_range(-3.6, 2.0)), 1.1)
	for w in game.crowd.people:
		if w.own == "ev:festyn" and w.pos.y > e["pos"].y - 4.2:
			w.face = (e["pos"] + Vector2(0, -5.0) - w.pos).normalized()
	for i in 14:
		var w = game.crowd.add(e["pos"] + Vector2(-5.0 + (i % 2) * 10.0, game.rng.randf_range(-1.5, 3.0)), 9 + i % 3 if i < 6 else i % 9, "ev:festyn", "idle")
		w.goal = e["pos"] + Vector2(-4.6 + (i % 2) * 9.2, 1.5)
	for o in [Vector2(-3.0, 0.5), Vector2(3.0, 0.5), Vector2(0, -1.5), Vector2(0, 3.5)]:
		e["lights"].append([e["pos"] + o, 5.0, Color(1.0, 0.82, 0.5), 0.6])
	for k in 3:
		e["lights"].append([e["pos"] + Vector2(-1.8 + k * 1.8, -4.4), 4.2, [Color(1.0, 0.3, 0.5), Color(0.4, 0.5, 1.0), Color(1.0, 0.7, 0.2)][k], 0.9])
	_sp(e, Vector2(-5.4, -0.85), "food", "Kiełbasa z grilla, 12 zł")
	_sp(e, Vector2(5.4, -0.85), "food", "Wata cukrowa, 6 zł")
	_sp(e, Vector2(5.4, 1.35), "loteria", "Loteria fantowa, 10 zł")


func _wiec(e: Dictionary, mb) -> void:
	var col: Color = game.Factions.color(e["fac"])
	mb.box(Vector3(0, 0.12, -3.6), Vector3(2.4, 0.24, 1.0), Color("#5a4a3a"))
	mb.box(Vector3(0, 0.42, -3.25), Vector3(0.36, 0.4, 0.2), col)
	mb.box(Vector3(0, 0.75, -4.1), Vector3(3.4, 0.7, 0.05), col)
	mb.box(Vector3(0, 1.11, -4.1), Vector3(3.4, 0.03, 0.30), Color("#f4f1e6"))
	for k in 10:
		var o := Vector2(game.rng.randf_range(-3.4, 3.4), game.rng.randf_range(-1.8, 2.2))
		mb.cylinder_y(Vector3(o.x, 0.45, o.y), 0.01, 0.5, Color("#c9b896"), 0.0, 4)
		mb.box(Vector3(o.x + 0.14, 0.7, o.y), Vector3(0.3, 0.02, 0.2), col if k % 3 != 0 else Color("#f4f1e6"))
	e["blocks"].append([e["pos"] + Vector2(0, -3.6), Vector2(1.2, 0.5), 0.0])
	e["lights"].append([e["pos"] + Vector2(0, -3.0), 4.0, Color(1.0, 0.95, 0.85), 0.8])
	var sp = game.crowd.add(e["pos"] + Vector2(0, -3.6), 4, "ev:wiec", "stand")
	sp.face = Vector2(0, 1)
	sp.spd = 1.4
	_people(e, 34, func(_i): return e["pos"] + Vector2(game.rng.randf_range(-3.8, 3.8), game.rng.randf_range(-2.3, 2.8)), 0.6)
	for w in game.crowd.people:
		if w.own == "ev:wiec" and w != sp:
			w.face = (e["pos"] + Vector2(0, -3.6) - w.pos).normalized()
	_sp(e, Vector2(1.6, -2.7), "mowa", "Zabierz głos na wiecu")


# ------------------------------------------------------------------ mecz
func _local(e: Dictionary, q: Vector2) -> Vector2:
	return e["pos"] + q.rotated(e["ang"])


func _pitch(e: Dictionary, mb) -> void:
	var L: float = e["len"] * 0.5 - 0.3
	var W: float = e["wid"] * 0.5 - 0.3
	e["L"] = L
	e["W"] = W
	var wh := Color("#f2f4ee")
	var ln := func(a: Vector2, b: Vector2) -> void:
		var c := (a + b) * 0.5
		mb.box(Vector3(c.x, 0.012, c.y), Vector3(absf(a.x - b.x) + 0.05, 0.008, absf(a.y - b.y) + 0.05), wh)
	ln.call(Vector2(-L, -W), Vector2(L, -W))
	ln.call(Vector2(-L, W), Vector2(L, W))
	ln.call(Vector2(0, -W), Vector2(0, W))
	for s in [-1.0, 1.0]:
		ln.call(Vector2(s * L, -W), Vector2(s * L, W))
		var bx := minf(3.8, L * 0.32)
		var by := minf(4.6, W * 0.62)
		ln.call(Vector2(s * (L - bx), -by), Vector2(s * (L - bx), by))
		for t in [-1.0, 1.0]:
			ln.call(Vector2(s * L, t * by), Vector2(s * (L - bx), t * by))
			mb.cylinder_y(Vector3(s * L, 0.28, t * 0.9), 0.025, 0.56, wh, 0.0, 6)
			mb.cylinder_y(Vector3(s * (L + 0.4), 0.9, t * (W + 0.5)), 0.03, 1.8, Color("#8a8d92"), 0.0, 6)
			e["lights"].append([_local(e, Vector2(s * L * 0.55, t * W * 0.5)), 9.0, Color(0.92, 0.96, 1.0), 0.85])
		mb.box(Vector3(s * L, 0.56, 0), Vector3(0.05, 0.05, 1.8), wh)
		mb.box(Vector3(s * (L + 0.28), 0.28, 0), Vector3(0.5, 0.5, 1.8), Color(0.85, 0.87, 0.86))
	for k in 40:                                            # kolo srodkowe
		var a := Vector2.from_angle(TAU * k / 40.0)
		var b := Vector2.from_angle(TAU * (k + 1) / 40.0)
		mb.quad(Vector3(a.x * 1.93, 0.016, a.y * 1.93), Vector3(b.x * 1.93, 0.016, b.y * 1.93), Vector3(b.x * 1.87, 0.016, b.y * 1.87), Vector3(a.x * 1.87, 0.016, a.y * 1.87), wh, Vector3.UP)
	var pl := []
	var form := [Vector2(-0.94, 0), Vector2(-0.62, -0.6), Vector2(-0.68, -0.2), Vector2(-0.68, 0.2), Vector2(-0.62, 0.6), Vector2(-0.3, -0.5), Vector2(-0.38, 0), Vector2(-0.3, 0.5), Vector2(0.02, -0.45), Vector2(0.12, 0), Vector2(0.02, 0.45)]
	for t in 2:
		for i in 11:
			var h: Vector2 = form[i] * Vector2(L, W) * (1.0 if t == 0 else -1.0)
			var w = game.crowd.add(_local(e, h), 15 + t, "ev:mecz", "ext")
			pl.append({"w": w, "p": h, "h": h, "t": t, "i": i})
	var ref = game.crowd.add(e["pos"], 17, "ev:mecz", "ext")
	e["pl"] = pl
	e["ref"] = ref
	e["ref_p"] = Vector2(0, 1.5)
	e["ball"] = Vector2.ZERO
	e["bv"] = Vector2.ZERO
	e["bz"] = 0.0
	e["bvz"] = 0.0
	e["score"] = [0, 0]
	e["wait"] = 2.0
	e["owner"] = -1
	e["mine"] = false
	e["hero"] = false
	for i in 44:                                            # kibice po obu stronach
		var s := -1.0 if i % 2 == 0 else 1.0
		var q := Vector2(game.rng.randf_range(-L, L) * 0.85, s * (W + game.rng.randf_range(0.5, 1.6)))
		var p := _local(e, q)
		if not world.is_solid_at(p):
			var w = game.crowd.add(p, 13 if q.x < 0 and i % 3 else 14 if i % 3 else i % 9, "ev:mecz", "stand")
			w.face = (e["pos"] - p).normalized()
			w.spd = 0.5
			w.goal = p
	if _ball_mesh == null:
		var m := MeshBuilder.new()
		m.sphere(Vector3.ZERO, Vector3(0.085, 0.085, 0.085), Color("#fbfbf6"), 0.0, 8, 6)
		_ball_mesh = m.to_mesh()
	var bn := MeshInstance3D.new()
	bn.mesh = _ball_mesh
	bn.material_override = world.obj_mat
	e["node"].add_child(bn)
	e["bn"] = bn


func rival(day: int) -> String:
	var k := CLUBS.keys()
	k.erase(world.region)
	return CLUBS[k[day % k.size()]]


func _goal(e: Dictionary, team: int) -> void:
	e["score"][team] += 1
	e["wait"] = 3.5
	game.sfx.at("cheer", e["pos"], 1.0)
	game.sfx.at("whistle", e["pos"], 0.5)
	for w in game.crowd.people:
		if w.own == "ev:mecz" and w.mode == "stand" and (w.v == 13 + team or w.v < 13):
			w.cheer = 1.0
			w.t = 3.0
	_say(_local(e, Vector2(0, -e["W"] - 1.0)), "GOOOL! %d:%d" % e["score"], Color("#c8372d") if team == 0 else Color("#2f62b8"))
	if e["mine"]:
		game.on_player_goal(e)
	e["mine"] = false


func _kick(e: Dictionary, dir: Vector2, power: float, up := 0.0) -> void:
	e["bv"] = dir.normalized() * power
	e["bvz"] = up
	game.sfx.at("thud", _local(e, e["ball"]), 0.35)


func _match(e: Dictionary, dt: float) -> void:
	var L: float = e["L"]
	var W: float = e["W"]
	var rng: RandomNumberGenerator = game.rng
	var b: Vector2 = e["ball"]
	if e["wait"] > 0.0:
		e["wait"] -= dt
		if e["wait"] <= 0.0:
			e["ball"] = Vector2.ZERO
			b = Vector2.ZERO
			e["bv"] = Vector2.ZERO
			e["bz"] = 0.0
			e["bvz"] = 0.0
			e["mine"] = false
	else:
		b += e["bv"] * dt
		e["bv"] *= exp(-(0.75 if e["bz"] <= 0.0 else 0.15) * dt)
		e["bz"] = maxf(0.0, e["bz"] + e["bvz"] * dt)
		e["bvz"] = e["bvz"] - 5.0 * dt if e["bz"] > 0.0 else 0.0
		if absf(b.x) > L:
			if absf(b.y) < 0.9 and e["bz"] < 0.6:
				_goal(e, 0 if b.x > 0.0 else 1)
				b.x = signf(b.x) * (L + 0.25)
				e["bv"] = Vector2.ZERO
			else:                                             # od bramki
				b = Vector2(signf(b.x) * (L - 1.4), 0.6)
				e["bv"] = Vector2(-signf(b.x) * 6.5, rng.randf_range(-3, 3))
				e["bvz"] = 2.5
				e["bz"] = 0.05
		elif absf(b.y) > W:
			b.y = signf(b.y) * (W - 0.05)
			e["bv"] = Vector2(rng.randf_range(-2.5, 2.5), -signf(b.y) * 3.5)
	e["ball"] = b
	var near := [null, null]
	var nd := [1e9, 1e9]
	for q in e["pl"]:
		var d: float = q["p"].distance_to(b)
		if q["i"] > 0 and d < nd[q["t"]]:
			nd[q["t"]] = d
			near[q["t"]] = q
	for q in e["pl"]:
		var t: int = q["t"]
		var s := 1.0 if t == 0 else -1.0
		var go: Vector2 = q["h"] + Vector2(b.x * 0.42, b.y * 0.30)
		var sp := 1.5
		if q["i"] == 0:
			go = Vector2(-s * (L - 0.35), clampf(b.y, -0.8, 0.8))
			sp = 2.0
			if b.distance_to(q["p"]) < 1.6 and e["wait"] <= 0.0:
				go = b
		elif q == near[t] and e["wait"] <= 0.0:
			go = b + e["bv"] * 0.25
			sp = 2.55
		if e["wait"] > 0.0:
			go = q["h"]
		go = go.clamp(Vector2(-L, -W), Vector2(L, W))
		var to: Vector2 = go - q["p"]
		var w = q["w"]
		var v := 0.0
		if to.length() > 0.12:
			v = minf(sp, to.length() * 3.0)
			q["p"] += to.normalized() * v * dt
			w.face = to.normalized().rotated(e["ang"])
		w.gait = lerpf(w.gait, v / 2.6, minf(1.0, 8.0 * dt))
		w.cheer = 1.0 if e["wait"] > 1.0 and e["score"][t] > 0 and e["ball"].x * s > L else 0.0
		w.pos = _local(e, q["p"])
		if e["wait"] <= 0.0 and e["bz"] < 0.45 and q["p"].distance_to(b) < 0.3 and rng.randf() < dt * 9.0:
			var goal := Vector2(s * (L + 0.2), rng.randf_range(-1.15, 1.15))
			var gd: float = q["p"].distance_to(goal)
			e["mine"] = false
			if q["i"] == 0:
				_kick(e, Vector2(s, rng.randf_range(-0.7, 0.7)), 7.0, 2.6)
			elif gd < L * 0.64 and rng.randf() < 0.42:
				_kick(e, goal - q["p"], rng.randf_range(6.8, 9.6), rng.randf_range(0.0, 1.6))
			elif rng.randf() < 0.55:
				var m: Dictionary = e["pl"][t * 11 + 1 + rng.randi() % 10]
				_kick(e, m["p"] + Vector2(s * 0.8, 0) - q["p"], clampf(m["p"].distance_to(q["p"]) * 1.1, 2.5, 7.0))
			else:
				_kick(e, Vector2(s, rng.randf_range(-0.6, 0.6)), 2.6)
	# sedzia i gracz
	var rp: Vector2 = e["ref_p"]
	var rt := b + Vector2(-1.6, 1.4) - rp
	var rs := clampf(rt.length() * 0.8, 0.0, 1.9)
	e["ref_p"] = rp + rt.normalized() * rs * dt
	e["ref"].pos = _local(e, e["ref_p"])
	e["ref"].face = rt.normalized().rotated(e["ang"])
	e["ref"].gait = rs / 2.6
	if game.pcar == null and e["wait"] <= 0.0 and e["bz"] < 0.5:
		var gp: Vector2 = (game.player.pos - e["pos"]).rotated(-e["ang"])
		if gp.distance_to(b) < 0.36:
			var f: Vector2 = game.player.facing.rotated(-e["ang"])
			_kick(e, f, 3.2 if game.player.speed_now < 3.0 else 8.0, 0.8 if game.player.speed_now >= 3.0 else 0.0)
			e["mine"] = true
	e["bn"].position = Vector3(b.x, 0.09 + e["bz"], b.y)
	e["bn"].rotation += Vector3(e["bv"].y, 0, -e["bv"].x) * dt * 3.0


func minute(e: Dictionary) -> int:
	return clampi(int((game.clock * 24.0 - e["h0"]) / (e["h1"] - e["h0"]) * 90.0) + 1, 1, 90)


func lights(l) -> void:
	for e in today:
		if e["on"]:
			for q in e["lights"]:
				var k := 1.0
				if e["kind"] == "festyn" and q[1] > 4.0:
					k = 0.55 + 0.45 * sin(game.time * 5.0 + q[0].x * 3.0)
				l.point(q[0], q[1], q[2], q[3] * k)
