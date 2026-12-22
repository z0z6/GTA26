extends Node3D
## Zwykli ludzie: droga do pracy, szkoly, sklepu i kosciola, pacjenci pod szpitalem, uczniowie na przerwie, widownia wydarzen.
## Rysowani w MultiMesh (setki osob tanio). Gdy ktos znajdzie sie w niebezpieczenstwie, zamienia sie w pelna postac (actor.gd).

const Models := preload("res://scripts/models.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")
const SHADER: Shader = preload("res://shaders/crowd.gdshader")
const KINDS := ["npc", "npc", "npc", "npc", "npc", "npc", "npc", "npc", "npc", "kid", "kid", "kid", "med", "fanA", "fanB", "plA", "plB", "ref", "worker"]
const CAP := 64                     # osob na jeden model
const NEAR := 70.0                  # w tej odleglosci miejsce ozywa
const FAR := 52.0

## Ile osob kreci sie w danym miejscu w najlepszej porze i kiedy: [ile, promien, modele, [[od, do, udzial, dni], ...]]. Dni: r robocze, s sobota, n niedziela.
const LIFE := {
	"school": [39, 8.0, [9, 10, 11], [[7.2, 8.2, 1.0, "r"], [8.2, 9.6, 0.15, "r"], [9.6, 10.0, 0.9, "r"], [10.0, 11.4, 0.15, "r"], [11.4, 12.0, 1.0, "r"], [12.0, 13.4, 0.2, "r"], [13.4, 15.5, 0.8, "r"], [15.5, 19, 0.15, "r"]]],
	"square": [34, 9.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], [[6, 8, 0.5, "rs"], [8, 18, 1.0, "rs"], [18, 22, 0.6, "rsn"], [9, 18, 0.8, "n"], [22, 24, 0.2, "rsn"]]],
	"kinder": [18, 4.0, [9, 10, 0, 1], [[6.8, 8.5, 1.0, "r"], [8.5, 14.5, 0.4, "r"], [14.5, 16.5, 1.0, "r"]]],
	"hospital": [30, 7.0, [12, 0, 1, 2, 3, 4, 12], [[6, 8, 0.7, "rsn"], [8, 18, 1.0, "rsn"], [18, 22, 0.5, "rsn"], [22, 24, 0.25, "rsn"], [0, 6, 0.2, "rsn"]]],
	"clinic": [14, 3.5, [12, 2, 5, 6, 7], [[7, 8, 1.0, "r"], [8, 18, 0.7, "r"]]],
	"church": [51, 6.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [[6.5, 13.5, 1.0, "n"], [17.3, 18.8, 0.6, "rsn"], [8, 16, 0.12, "rsn"]]],
	"shop": [14, 4.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 10], [[6.5, 15, 0.7, "rs"], [15, 19, 1.0, "rs"], [19, 21.5, 0.4, "rs"]]],
	"arcade": [36, 8.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 10], [[8, 10, 0.5, "rs"], [10, 18, 1.0, "rs"], [18, 21, 0.6, "rs"], [11, 18, 0.35, "n"]]],
	"market": [21, 7.0, [0, 1, 2, 3, 4, 5, 6, 7], [[6, 14, 1.0, "rs"]]],
	"office": [12, 3.0, [0, 1, 2, 3, 4], [[7.5, 16, 1.0, "r"]]],
	"bar": [14, 3.0, [0, 2, 3, 5, 7], [[12, 17, 0.35, "rsn"], [17, 24, 1.0, "rsn"], [0, 1.5, 0.7, "sn"]]],
	"station": [24, 4.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [[5, 8.5, 1.0, "r"], [8.5, 13, 0.5, "rsn"], [13, 17.5, 1.0, "r"], [13, 17.5, 0.5, "sn"], [17.5, 22, 0.4, "rsn"]]],
	"rail": [8, 3.0, [0, 1, 2, 3, 4, 9], [[5, 21, 1.0, "rsn"]]],
	"park": [18, 9.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], [[9, 15, 0.5, "rsn"], [15, 20.5, 1.0, "rsn"]]],
	"play": [7, 3.0, [9, 10, 11, 1], [[9, 19, 1.0, "rsn"]]],
	"culture": [15, 4.0, [0, 1, 2, 3, 4, 5, 9], [[9, 15, 0.4, "rs"], [15, 21, 1.0, "rsn"]]],
	"fuel": [4, 2.5, [0, 2, 3, 5], [[5, 23, 1.0, "rsn"]]],
	"drug": [5, 2.5, [1, 4, 6, 8], [[8, 20, 1.0, "rs"]]],
	"castle": [12, 7.0, [0, 1, 2, 3, 4, 9, 10], [[9, 18, 1.0, "rsn"]]],
	"disc": [10, 3.5, [0, 1, 2, 3, 4, 5, 6, 7, 8, 10], [[6.5, 15, 0.6, "rs"], [15, 19.5, 1.0, "rs"], [19.5, 22, 0.4, "rs"], [8, 20, 0.35, "n"]]],
	"pharm": [4, 2.0, [1, 4, 6, 8], [[8, 20, 1.0, "rs"]]],
	"stop": [8, 1.2, [0, 1, 2, 3, 4, 5, 9], [[5.5, 8.2, 1.0, "r"], [8.2, 14, 0.3, "rsn"], [14, 17, 0.9, "r"], [17, 22, 0.25, "rsn"]]],
}

class Who:
	var pos := Vector2.ZERO
	var face := Vector2(0, 1)
	var yaw := 0.0
	var v := 0
	var mode := "idle"              # idle, go, walk, stand, flee
	var own := ""                   # miejsce albo wydarzenie, do ktorego nalezy
	var goal := Vector2.ZERO
	var path := PackedVector2Array()
	var i := 0
	var spd := 0.8
	var t := 1.0
	var n := 0
	var ph := 0.0
	var gait := 0.0
	var cheer := 0.0
	var leave := false

var game
var world
var people: Array = []
var _var: Array = []                # {mm, sc, m}
var _t := 0.0
var _k := 0
var _door := {}
var _cnt := {}


func setup(g) -> void:
	game = g
	world = g.world
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for k in KINDS:
		var m: Dictionary = Models.person(k, rng)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = m["mesh"]
		mm.instance_count = CAP
		for i in CAP:
			mm.set_instance_color(i, Color.WHITE)
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-20000, -1, -20000), Vector3(60000, 5, 60000))
		add_child(mi)
		_var.append({"mm": mm, "sc": float(m["scale"]) * 1.25 * ScaleCfg.PEOPLE, "m": m})


func clear() -> void:
	people.clear()
	_door.clear()


## Udzial 0..1 ludzi w miejscu danego rodzaju o tej porze.
static func share(kind: String, h: float, wd: int) -> float:
	var d := "r" if wd < 5 else "s" if wd == 5 else "n"
	var best := 0.0
	for q in LIFE[kind][3]:
		if h >= q[0] and h < q[1] and (q[3] as String).contains(d):
			best = maxf(best, q[2])
	return best


func add(p: Vector2, v: int, own: String, mode := "idle") -> Who:
	var w := Who.new()
	w.pos = p
	w.v = v
	w.own = own
	w.mode = mode
	w.spd = game.rng.randf_range(0.62, 0.95) * (1.5 if v >= 9 and v <= 11 else 1.0)
	w.ph = game.rng.randf()
	w.t = game.rng.randf_range(0.2, 4.0)
	w.face = Vector2.from_angle(game.rng.randf() * TAU)
	w.yaw = atan2(-w.face.x, -w.face.y)
	people.append(w)
	return w


func count(own: String) -> int:
	return _cnt.get(own, 0)


func remove_own(own: String) -> void:
	for i in range(people.size() - 1, -1, -1):
		if people[i].own == own:
			people.remove_at(i)


## Wejscie do budynku od strony ulicy (albo sam punkt, gdy to plac).
func door(c: Vector2) -> Vector2:
	var key := Vector2i(c)
	if _door.has(key):
		return _door[key]
	var out := c
	var r: Dictionary = world.roads.nearest(c, 40.0)
	if not r.is_empty():                                    # od drogi w strone srodka, do pierwszej sciany
		var a: Vector2 = r["p"]
		var n := int(a.distance_to(c) / 0.4)
		for i in range(1, n):
			var q := a.lerp(c, float(i) / n)
			if world.is_solid_tile(floori(q.x), floori(q.y)) or world.cov_at(floori(q.x), floori(q.y)) > 60:
				out = q - (c - a).normalized() * 0.8
				break
		if out != c and world.is_solid_tile(floori(out.x), floori(out.y)):
			out = a
	_door[key] = out
	return out


func _visible(p: Vector2) -> bool:
	return p.distance_to(game.cam_pos) < game.view_h * 1.05 + 1.5


func manage(initial := false) -> void:
	_cnt.clear()
	for w in people:
		_cnt[w.own] = _cnt.get(w.own, 0) + 1
	var pp: Vector2 = game.player_pos()
	var h: float = game.clock * 24.0
	var wd: int = game.day % 7
	var wet: float = 0.55 if game.rain > 0.4 else 1.0
	var near := []
	for k in world.poi:
		if not LIFE.has(k):
			continue
		for q in world.poi[k]:
			if absf(q[0].x - pp.x) < NEAR and pp.distance_squared_to(q[0]) < NEAR * NEAR:
				near.append([k, q[0], q[1] if q.size() > 1 else 3.0])
	for s in world.stops:
		if absf(s.x - pp.x) < NEAR and pp.distance_squared_to(s) < NEAR * NEAR:
			near.append(["stop", s, 1.0])
	for q in near:
		var L: Array = LIFE[q[0]]
		var n := int(ceil(L[0] * share(q[0], h, wd) * wet))
		var own := "%s:%d,%d" % [q[0], q[1].x, q[1].y]
		var have: int = _cnt.get(own, 0)
		if have > n + 2:
			for w in people:
				if w.own == own and not w.leave and game.rng.randf() < 0.2:
					w.leave = true
		for i in mini(n - have, 40 if initial else 2):
			if people.size() > 420:
				break
			var c := door(q[1])
			var p := c + Vector2.from_angle(game.rng.randf() * TAU) * sqrt(game.rng.randf()) * maxf(L[1], float(q[2]) * 0.8)
			if not initial and _visible(p):
				p = c                                       # widoczne miejsce: wychodza z drzwi
			if world.blocked(p, 0.12) or world.is_road_at(p):
				p = c
			var w := add(p, L[2][game.rng.randi() % L[2].size()], own)
			w.goal = c
	# przechodnie w drodze
	var town := pp.distance_to(world.center) < 420.0
	var urban: bool = town or world.nearest_place(pp)[1] < 90.0
	var rush: float = 1.0 if (h > 6.8 and h < 8.6) or (h > 14.5 and h < 17.5) else 0.7 if h > 8.0 and h < 20.0 else 0.35 if h > 5.5 and h < 23.0 else 0.10
	var want := int((70 if town else 14 if urban else 0) * rush * wet)
	for i in (want if initial else 2):
		if _cnt.get("", 0) + i >= want:
			break
		_walker(near, initial)


## Przechodzien idacy chodnikiem prawdziwa trasa do jakiegos miejsca w poblizu.
func _walker(near: Array, initial: bool) -> void:
	var pp: Vector2 = game.player_pos()
	var a: Vector2 = pp + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(4.0 if initial else game.view_h * 1.05 + 3.0, 40.0)
	var r: Dictionary = world.roads.nearest(a, 14.0)
	if r.is_empty() or world.roads.kind(r["way"]) == 0 and world.under_at(a) > 3:
		return
	var b: Vector2 = near[game.rng.randi() % near.size()][1] if not near.is_empty() and game.rng.randf() < 0.75 else pp + Vector2.from_angle(game.rng.randf() * TAU) * 45.0
	var rt: PackedVector2Array = world.roads.route(r["p"], b)
	if rt.size() < 2 or rt.size() > 60 or (not initial and _visible(r["p"])):
		return
	var side := 1.0 if game.rng.randf() < 0.5 else -1.0
	var path := PackedVector2Array()
	for i in rt.size():
		var d := Vector2.ZERO
		if i > 0:
			d += (rt[i] - rt[i - 1]).normalized()
		if i < rt.size() - 1:
			d += (rt[i + 1] - rt[i]).normalized()
		d = d.normalized()
		var nr: Dictionary = world.roads.nearest(rt[i], 1.0)
		var off: float = (world.roads.width(nr["way"]) * 0.5 if not nr.is_empty() else 0.6) + 0.24
		var q := rt[i] + Vector2(-d.y, d.x) * side * off
		if world.is_solid_at(q):
			q = rt[i] + Vector2(-d.y, d.x) * side * off * 0.6
		path.append(q)
	var v: int = game.rng.randi() % 12
	if v >= 9 and (game.clock < 0.28 or game.clock > 0.84):
		v = game.rng.randi() % 9
	var w := add(path[0], v, "", "walk")
	w.path = path
	w.i = 1


## Zamienia osobe w pelna postac (mozna ja uderzyc, przestraszyc).
func promote(w: Who):
	people.erase(w)
	return game.spawn_actor("ped", w.pos, {"m": _var[w.v]["m"]})


func promote_near(p: Vector2, r: float, limit := 14) -> void:
	for w in people.duplicate():
		if limit > 0 and w.pos.distance_squared_to(p) < r * r and w.own != "mecz":
			promote(w)
			limit -= 1


## Halas: najblizsi staja sie postaciami i uciekaja, dalsi rozbiegaja sie w tlumie.
func alarm(from: Vector2, r: float) -> void:
	var n := 0
	for w in people.duplicate():
		var d: float = w.pos.distance_to(from)
		if d > r or w.own == "mecz":
			continue
		if d < r * 0.4 and n < 8 and game.actors.size() < 70:
			promote(w).alarm(from, 1.0)
			n += 1
		elif w.mode != "flee":
			w.mode = "flee"
			w.t = game.rng.randf_range(2.5, 5.0)
			w.face = (w.pos - from).normalized().rotated(game.rng.randf_range(-0.5, 0.5))


func tick(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.35
		manage()
	_k = (_k + 1) % 4
	var rng: RandomNumberGenerator = game.rng
	var pp: Vector2 = game.player_pos()
	var danger := []
	for v in game.vehicles:
		if v.vel.length() > 1.4 and v.pos.distance_squared_to(pp) < 2600.0:
			danger.append(v)
	for i in range(people.size() - 1, -1, -1):
		var w: Who = people[i]
		if w.mode == "ext":                                 # prowadzone przez wydarzenie (pilkarze, zespol)
			w.ph = fposmod(w.ph + dt * (0.5 + w.gait * 2.6), 1.0)
			w.yaw = lerp_angle(w.yaw, atan2(-w.face.x, -w.face.y), minf(1.0, 12.0 * dt))
			continue
		var sp := 0.0
		w.t -= dt
		if w.pos.distance_squared_to(pp) > FAR * FAR and not w.own.begins_with("ev:"):
			if w.own == "" or w.pos.distance_to(pp) > NEAR + 12.0:
				people.remove_at(i)
				continue
		match w.mode:
			"walk":
				var to: Vector2 = w.path[w.i] - w.pos
				if to.length() < 0.25:
					w.i += 1
					if w.i >= w.path.size():
						if not _visible(w.pos) or world.poi.is_empty() or rng.randf() < 0.5:
							people.remove_at(i)
							continue
						w.mode = "idle"
						w.own = "x"
						w.goal = w.pos
						w.leave = true
				else:
					w.face = to.normalized()
					sp = w.spd
			"idle":
				if w.t <= 0.0:
					w.n += 1
					if w.leave or w.n > 5 and rng.randf() < 0.3:
						if not _visible(w.pos):
							people.remove_at(i)
							continue
						w.leave = true
					var c := w.goal
					var L: Array = LIFE.get(w.own.get_slice(":", 0), [0, 3.0])
					for z in 5:
						var q: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(L[1])
						if w.leave:
							q = c
						if not world.blocked(q, 0.12) and not world.is_road_at(q) and world.los(w.pos, q) or w.leave:
							w.path = PackedVector2Array([w.pos, q])
							w.mode = "go"
							w.t = 14.0
							break
					if w.mode == "idle":
						w.t = rng.randf_range(1.0, 4.0)
			"go":
				var to: Vector2 = w.path[1] - w.pos
				if to.length() < 0.2 or w.t <= 0.0:
					if w.leave:
						people.remove_at(i)
						continue
					w.mode = "idle"
					w.t = rng.randf_range(1.0, 7.0)
				else:
					w.face = to.normalized()
					sp = w.spd
			"stand":
				if w.t <= 0.0:
					w.t = rng.randf_range(0.6, 3.0)
					w.cheer = 1.0 if rng.randf() < w.spd * 0.35 else 0.0
			"flee":
				if w.t <= 0.0:
					if not _visible(w.pos) or w.own.begins_with("ev:") == false:
						w.leave = true
					w.mode = "idle"
					w.own = "x" if w.own == "" else w.own
					w.goal = w.pos if w.own == "x" else w.goal
					w.t = 2.0
				sp = 2.3
		if (i + _k) % 4 == 0:
			for v in danger:
				var rel: Vector2 = w.pos - v.pos
				if rel.length_squared() > 9.0:
					continue
				var side: float = rel.dot(v.perp())
				if rel.dot(v.vel) > 0.0 or rel.length() < 1.2:
					if v == game.pcar or v.mode == "chase" or v.thrown > 0.0:
						if rel.length() < 2.4 and absf(side) < 0.8:
							promote(w).alarm(v.pos, 0.6)
							break
					if absf(side) < 0.75:
						w.pos += v.perp() * signf(side if side != 0.0 else 1.0) * 0.16
			if game.pcar == null:
				var o: Vector2 = w.pos - pp
				if o.length_squared() < 0.05:
					w.pos += o.normalized() * 0.05
		if sp > 0.0:
			var np := w.pos + w.face * sp * dt
			if w.mode != "flee" or not world.blocked(np, 0.1):
				w.pos = np
		w.gait = lerpf(w.gait, clampf(sp / 2.6, 0.0, 1.0), minf(1.0, 8.0 * dt))
		w.ph = fposmod(w.ph + dt * (0.45 + sp * 0.75 + w.cheer * 0.5), 1.0)
		w.yaw = lerp_angle(w.yaw, atan2(-w.face.x, -w.face.y), minf(1.0, 9.0 * dt))
	_draw_all()


func _draw_all() -> void:
	var n := PackedInt32Array()
	n.resize(_var.size())
	var c: Vector2 = game.cam_pos
	var lim := pow(game.view_h * 1.1 + 3.0, 2.0)
	for w in people:
		if w.pos.distance_squared_to(c) > lim or n[w.v] >= CAP:
			continue
		var q: Dictionary = _var[w.v]
		var mm: MultiMesh = q["mm"]
		var k := n[w.v]
		n[w.v] = k + 1
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, w.yaw).scaled(Vector3.ONE * q["sc"]), Vector3(w.pos.x, 0.0, w.pos.y)))
		mm.set_instance_custom_data(k, Color(w.ph, snappedf(0.95 * w.gait, 0.02), w.cheer, 0.0))
	for i in _var.size():
		_var[i]["mm"].visible_instance_count = n[i]
