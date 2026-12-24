extends Node3D
## Zycie na drogach: fotoradary, kontrole trzezwosci, korki, roboty drogowe (zamkniete ulice z objazdem i wahadla ze swiatlami).

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const FONT: Font = preload("res://fonts/Anton-Regular.ttf")
const GREEN_T := 9.0                 # wahadlo: czas zielonego i przerwy na oproznienie zwezenia
const ALL_RED := 4.0
const FINES := [[10, 100], [20, 250], [30, 500], [40, 800], [50, 1500]]     # przekroczenie w km/h -> mandat w grze

var game
var world
var cams: Array = []                 # {pos, dir, limit, node, prop, cd, dead}
var works: Array = []                # {kind, a, b, A, B, d, l, t, node, blocks, s0, s1, name, phase}
var check := {}                      # kontrola drogowa: {pos, dir, node, cops, car, t, seen, done}
var post: Array = []                 # mandaty w drodze: [czas, kwota, opis]
var _cam_mesh: ArrayMesh
var _sign_mesh: ArrayMesh
var _t := 2.0
var _check_t := 70.0
var _reg := ""


func setup(g) -> void:
	game = g
	world = g.world


func reset() -> void:
	for c in cams:
		if c["prop"] != null:
			game.props.erase(c["prop"])
		if c["node"] != null:
			c["node"].queue_free()
	cams.clear()
	while not works.is_empty():
		_end_work(works[0])
	_end_check()
	_reg = ""


# ------------------------------------------------------------------ fotoradary
func _place_cams() -> void:
	_reg = world.region
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("radar" + _reg)
	for q in world.poi.get("cam", []):                       # prawdziwe urzadzenia z mapy
		_add_cam(q[0], true)
	var home: bool = _reg == "makow"
	var want := 44 if home else 24
	var n: int = world.roads.pi.size() / 3
	var out := cams.filter(func(c): return not world.built_up(c["pos"])).size()
	for i in 9000:                                           # i dostawione przez gre, w wiekszosci w zabudowie
		if cams.size() >= want:
			break
		var si := rng.randi() % n
		var wi: int = world.roads.pi[si * 3]
		if world.roads.kind(wi) > 3 or not world.roads.drive(wi):
			continue
		var p: Vector2 = (world.roads.seg_a(si) + world.roads.seg_b(si)) * 0.5
		var town: bool = p.distance_to(world.center) < 420.0
		if cams.size() < 7 and not town:
			continue
		var rural: bool = not world.built_up(p)
		if rural and out >= want * 0.35:                       # wiekszosc stoi w terenie zabudowanym
			continue
		if world.roads.kind(wi) == 3 and rng.randf() < 0.6:
			continue
		var k0 := cams.size()
		_add_cam(p, false)
		if rural and cams.size() > k0:
			out += 1


func _add_cam(p: Vector2, real: bool) -> void:
	for c in cams:
		if c["pos"].distance_to(p) < (60.0 if real else 95.0):
			return
	var r: Dictionary = world.roads.nearest(p, 12.0)
	if r.is_empty():
		return
	var d: Vector2 = r["dir"]
	var hw: float = world.roads.width(r["way"]) * 0.5
	for s in [1.0, -1.0]:
		var q: Vector2 = r["p"] + Vector2(-d.y, d.x) * s * (hw + 0.55)
		if not world.is_solid_at(q):
			cams.append({"pos": q, "road": r["p"], "dir": d, "way": r["way"], "limit": world.limit_at(r["p"], r["way"]), "node": null, "prop": null, "cd": 0.0, "dead": -9})
			return


func _cam_node(c: Dictionary) -> void:
	if _cam_mesh == null:
		var mb := MeshBuilder.new()
		mb.cylinder_y(Vector3(0, 0.35, 0), 0.05, 0.7, Color("#8a8d92"), 0.0, 8)
		mb.box(Vector3(0, 0.80, 0), Vector3(0.30, 0.34, 0.26), Color("#f2c200"))
		mb.box(Vector3(0, 0.975, 0), Vector3(0.32, 0.02, 0.28), Color("#d9a800"))
		for z in [-0.135, 0.135]:
			mb.box(Vector3(0, 0.84, z), Vector3(0.16, 0.12, 0.01), Color("#15181c"))
			mb.box(Vector3(0, 0.71, z), Vector3(0.10, 0.06, 0.01), Color(0.9, 0.3, 0.2, 0.5))
		_cam_mesh = mb.to_mesh()
		mb = MeshBuilder.new()
		mb.cylinder_y(Vector3(0, 0.3, 0), 0.02, 0.6, Color("#8a8d92"), 0.0, 6)
		mb.box(Vector3(0, 0.62, 0), Vector3(0.46, 0.03, 0.46), Color(0.12, 0.33, 0.71, 0.7))
		mb.box(Vector3(0, 0.64, 0), Vector3(0.26, 0.01, 0.16), Color("#f4f4f0"))
		mb.cylinder_y(Vector3(0, 0.65, 0), 0.05, 0.012, Color("#15181c"), 0.0, 10)
		_sign_mesh = mb.to_mesh()
	var n := Node3D.new()
	add_child(n)
	var d: Vector2 = c["dir"]
	_mi(n, _cam_mesh, c["pos"], -d.angle() + PI * 0.5)
	for s in [-1.0, 1.0]:                                    # znak uprzedzajacy z obu stron
		var p: Vector2 = c["road"] + d * s * 11.0
		var r: Dictionary = world.roads.nearest(p, 4.0)
		if not r.is_empty():
			var e: Vector2 = r["dir"]
			var q: Vector2 = r["p"] + Vector2(-e.y, e.x) * -s * signf(e.dot(d)) * (world.roads.width(r["way"]) * 0.5 + 0.45)
			if not world.is_solid_at(q):
				_mi(n, _sign_mesh, q, 0.0)
	c["node"] = n
	c["prop"] = {"pos": c["pos"], "hp": 60.0, "node": Node3D.new(), "name": "fotoradar"}
	n.add_child(c["prop"]["node"])
	game.props.append(c["prop"])


func _mi(n: Node3D, m: Mesh, p: Vector2, a: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = world.obj_mat
	mi.position = Vector3(p.x, 0, p.y)
	mi.rotation.y = a
	n.add_child(mi)
	return mi


func _cams_tick(dt: float, pp: Vector2) -> void:
	for c in cams:
		var d2: float = c["pos"].distance_squared_to(pp)
		if c["node"] == null:
			if d2 < 2500.0 and game.day > c["dead"] + 1:
				_cam_node(c)
			continue
		if c["prop"]["hp"] <= 0.0:                           # rozbity: wroci po dwoch dniach
			c["dead"] = game.day
			c["node"].queue_free()
			c["node"] = null
			c["prop"] = null
			game.press.hint("radar", {}, c["pos"])
			game.hud.message("Fotoradar zakończył służbę. Kierowcy trąbią z uznaniem.")
			continue
		if d2 > 3600.0:
			game.props.erase(c["prop"])
			c["node"].queue_free()
			c["node"] = null
			c["prop"] = null
			continue
		c["cd"] = maxf(0.0, c["cd"] - dt)
		if c["cd"] > 0.0 or game.pcar == null or d2 > 40.0:
			continue
		var v = game.pcar
		var over: int = game.kmh() - int(c["limit"])
		if over <= 10 or absf(v.vel.normalized().dot(c["dir"])) < 0.7 or v.body == 13 and game.mod("scooter", 0.0) > 0.0:
			continue
		c["cd"] = 20.0
		game.fx.flash_at(c["pos"])
		game.sfx.play("flash")
		game.hud.white_flash()
		fine(over, game.kmh(), int(c["limit"]))


func fine(over: int, v: int, lim: int) -> void:
	var f := 0
	for q in FINES:
		if over > q[0]:
			f = q[1]
	game.add_float("%d km/h przy %d!" % [v, lim], game.player_pos(), Color("#ffe066"), 2.4)
	game.press.hint("mandat", {"v": v, "lim": lim}, game.player_pos())
	if game.pcar.own or game.rng.randf() < 0.6:
		post.append([game.rng.randf_range(25.0, 60.0), f, "%d km/h przy ograniczeniu do %d" % [v, lim], mini(15, 1 + over / 6)])
	else:
		post.append([game.rng.randf_range(25.0, 60.0), 0, "", 0])


func _post_tick(dt: float) -> void:
	for i in range(post.size() - 1, -1, -1):
		post[i][0] -= dt
		if post[i][0] <= 0.0:
			var q: Array = post[i]
			post.remove_at(i)
			game.sfx.play("paper")
			if q[1] == 0:
				game.hud.message("List polecony dostał właściciel auta. Podobno bardzo się zdziwił.")
			else:
				game.debt += q[1]
				game.add_points(q[3])
				game.hud.message("List polecony: %s. Mandat %d zł dopisany do długu, punkty karne: %d." % [q[2], q[1], game.points])


# ------------------------------------------------------------------ roboty i korki
func _edge(near: Vector2, lo: float, hi: float, kmax: int, lmin: float) -> Dictionary:
	var rng: RandomNumberGenerator = game.rng
	for t in 40:
		var p := near + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(lo, hi)
		var r: Dictionary = world.roads.nearest(p, 16.0)
		if r.is_empty() or world.roads.kind(r["way"]) > kmax or world.roads.kind(r["way"]) < 1:
			continue
		var A: Vector2 = world.roads.nodes[r["a"]]
		var B: Vector2 = world.roads.nodes[r["b"]]
		var l := A.distance_to(B)
		if l < lmin or l > 60.0 or world.roads.closed.has(world.roads.ekey(r["a"], r["b"])):
			continue
		var clash := false
		for w in works:
			if w["mid"].distance_to((A + B) * 0.5) < 45.0:
				clash = true
		for s in game.spots:
			if s["kind"] != "pks" and s["pos"].distance_to((A + B) * 0.5) < l * 0.5 + 2.0:
				clash = true
		if clash or (A + B).distance_to(game.player_pos() * 2.0) < 60.0:
			continue
		return {"a": r["a"], "b": r["b"], "A": A, "B": B, "d": (B - A) / l, "l": l, "mid": (A + B) * 0.5, "way": r["way"]}
	return {}


## Czy da sie objechac odcinek w rozsadnej odleglosci.
func _detour(e: Dictionary) -> bool:
	world.roads.set_closed(e["a"], e["b"], true)
	var p: PackedVector2Array = world.roads.astar.get_point_path(e["a"], e["b"])
	world.roads.set_closed(e["a"], e["b"], false)
	if p.size() < 2:
		return false
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l < 420.0


func start_work(kind: String, near: Vector2, lo := 34.0, hi := 210.0) -> Dictionary:
	var e := _edge(near, lo, hi, 5 if kind == "zamkniete" else 3, {"zamkniete": 7.0, "wahadlo": 13.0, "korek": 15.0}[kind])
	if e.is_empty() or (kind == "zamkniete" and (not _detour(e) or world.roads.kind(e["way"]) < 2)) or (kind == "wahadlo" and world.roads.one_way(e["way"])):
		return {}
	e["kind"] = kind
	e["t"] = game.rng.randf_range(260.0, 520.0) if kind != "korek" else game.rng.randf_range(120.0, 260.0)
	e["phase"] = game.rng.randf() * 20.0
	e["node"] = null
	e["blocks"] = []
	e["name"] = world.roads.way_name(e["way"])
	e["hw"] = world.roads.width(e["way"]) * 0.5
	match kind:
		"zamkniete":
			world.roads.set_closed(e["a"], e["b"], true)
			for v in game.vehicles.duplicate():                  # ruch, ktory mial tamtedy jechac, rusza inna droga
				if v.mode == "traffic" and world.roads.ekey(v.pa, v.pb) == world.roads.ekey(e["a"], e["b"]):
					game.remove_vehicle(v)
				elif v.mode == "traffic" and not v.pn.is_empty() and world.roads.ekey(v.pb, v.pn[0]) == world.roads.ekey(e["a"], e["b"]):
					v.pn = world.roads.next_node(v.pa, v.pb, game.rng)
		"wahadlo":
			e["s0"] = e["l"] * 0.5 - 3.2
			e["s1"] = e["l"] * 0.5 + 3.2
		"korek":
			e["dir"] = 1.0 if game.rng.randf() < 0.5 else -1.0
			world.roads.astar.set_point_weight_scale(e["a"], 5.0)
			world.roads.astar.set_point_weight_scale(e["b"], 5.0)
	works.append(e)
	game.hud._route_to = Vector2.INF
	return e


func _end_work(w: Dictionary) -> void:
	works.erase(w)
	match w["kind"]:
		"zamkniete":
			world.roads.set_closed(w["a"], w["b"], false)
		"korek":
			world.roads.astar.set_point_weight_scale(w["a"], 1.0)
			world.roads.astar.set_point_weight_scale(w["b"], 1.0)
			for v in game.vehicles:
				v.jam = false
	_hide(w)


func _hide(w: Dictionary) -> void:
	if w["node"] != null:
		w["node"].queue_free()
		w["node"] = null
		w["blocks"] = []
		game.events.rebuild_blocks()


## Przeszkody robot (events.gd odtwarza je po zmianach).
func add_blocks() -> void:
	for w in works:
		for b in w["blocks"]:
			world.add_block(b[0], b[1], b[2])


func _show(w: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	w["node"] = n
	var mb := MeshBuilder.new()
	var d: Vector2 = w["d"]
	var s := Vector2(-d.y, d.x)
	var o: Vector2 = w["mid"]
	var a := d.angle()
	var at := func(l: float, r: float) -> Vector2:            # wspolrzedne wzdluz i w poprzek odcinka, wzgledem srodka
		return d * l + s * r
	var cone := func(p: Vector2) -> void:
		mb.box(Vector3(p.x, 0.012, p.y), Vector3(0.16, 0.024, 0.16), Color("#15181c"))
		mb.frustum(0.02, 0.26, [p.x - 0.06, p.x + 0.06, p.y - 0.06, p.y + 0.06], [p.x - 0.012, p.x + 0.012, p.y - 0.012, p.y + 0.012], Color("#ff6a1a"), Color("#ff6a1a"))
		mb.box(Vector3(p.x, 0.14, p.y), Vector3(0.082, 0.05, 0.082), Color("#f6f4ee"))
	var hw: float = w["hw"]
	var labels := []
	if w["kind"] == "zamkniete":
		for e in [-1.0, 1.0]:
			var l0: float = e * (w["l"] * 0.5 - 1.4)
			for k in 7:                                          # zapora w czerwono-biale pasy, w poprzek jezdni
				var p: Vector2 = at.call(l0, (k - 3) * hw * 2.0 / 7.0)
				_slab(mb, p, 0.34, Vector2(0.04, hw * 2.0 / 7.0), 0.16, d, Color("#d8322a") if k % 2 == 0 else Color("#f6f4ee"))
			for r in [-0.8, 0.8]:
				var p: Vector2 = at.call(l0, r * hw)
				mb.cylinder_y(Vector3(p.x, 0.17, p.y), 0.02, 0.34, Color("#8a8d92"), 0.0, 5)
				mb.sphere(Vector3(p.x, 0.47, p.y), Vector3(0.045, 0.045, 0.045), Color(1.0, 0.65, 0.1, 0.5), 0.0, 6, 4)
			w["blocks"].append([o + at.call(l0, 0.0), Vector2(0.10, hw), a])
			labels.append(["ULICA ZAMKNIĘTA", at.call(l0 + e * 0.55, 0.0), Color("#ffc20e"), Color("#15181c")])
			labels.append(["OBJAZD", at.call(l0 + e * 2.6, hw + 0.9), Color("#ffc20e"), Color("#15181c")])
		var m := minf(w["l"] * 0.5 - 2.6, 5.0)                    # wykop, halda, maszyna i ekipa
		_slab(mb, at.call(0.0, 0.0), 0.022, Vector2(m * 1.5, hw * 1.2), 0.01, d, Color("#5a4632"))
		_slab(mb, at.call(0.0, 0.0), 0.028, Vector2(m * 1.1, hw * 0.7), 0.01, d, Color("#35291c"))
		var h: Vector2 = at.call(m * 0.75, hw * 0.4)
		mb.frustum(0.0, 0.4, [h.x - 0.5, h.x + 0.5, h.y - 0.5, h.y + 0.5], [h.x - 0.08, h.x + 0.08, h.y - 0.08, h.y + 0.08], Color("#7a5f42"), Color("#8a6d4c"))
		_digger(mb, at.call(-m * 0.55, 0.0), d)
		w["blocks"].append([o + at.call(-m * 0.55, 0.0), Vector2(0.55, 0.34), a])
		for i in 3:
			_worker(o + at.call(m * (0.1 + 0.25 * i), hw * (-0.3 + 0.3 * i)), o)
	elif w["kind"] == "wahadlo":                                 # prawy pas zajety, na koncach swiatla
		for k in 9:
			cone.call(at.call(-3.2 + k * 0.8, 0.06))
		for e in [-1.0, 1.0]:
			cone.call(at.call(e * 3.2, hw * 0.5))
			var p: Vector2 = at.call(e * 4.0, e * -(hw + 0.4))
			mb.cylinder_y(Vector3(p.x, 0.3, p.y), 0.025, 0.6, Color("#8a8d92"), 0.0, 6)
			mb.box(Vector3(p.x, 0.68, p.y), Vector3(0.17, 0.34, 0.17), Color("#15181c"))
			labels.append(["RUCH WAHADŁOWY", at.call(e * 6.4, e * -(hw + 1.0)), Color("#ffc20e"), Color("#15181c")])
		_slab(mb, at.call(0.0, hw * 0.5), 0.022, Vector2(5.0, hw * 0.8), 0.01, d, Color("#4a3b2a"))
		_digger(mb, at.call(-1.0, hw * 0.55), d)
		w["blocks"].append([o + at.call(0.0, hw * 0.55), Vector2(2.9, hw * 0.34), a])
		for i in 2:
			_worker(o + at.call(1.0 + i, hw + 0.35), o)
		w["lamps"] = []
		for e in [-1.0, 1.0]:
			var p: Vector2 = o + at.call(e * 4.0, e * -(hw + 0.4))
			var q := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			sm.radial_segments = 10
			sm.rings = 5
			q.mesh = sm
			var mt := StandardMaterial3D.new()
			mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			q.material_override = mt
			q.position = Vector3(p.x, 0.90, p.y)
			n.add_child(q)
			w["lamps"].append(mt)
	var mi := MeshInstance3D.new()
	if w["kind"] != "korek":                                     # auta zaparkowane w wykopie odjezdzaja, zanim gracz je zobaczy
		for v in game.vehicles.duplicate():
			if v != game.pcar and not v.keep and not v.own and in_works(v.pos) and v.pos.distance_to(game.cam_pos) > 14.0:
				game.remove_vehicle(v)
	mi.mesh = mb.to_mesh() if mb.vertex_count() > 0 else null
	mi.material_override = world.obj_mat
	mi.position = Vector3(o.x, 0, o.y)
	n.add_child(mi)
	for q in labels:
		_label(n, q[0], o + q[1], q[2], q[3])
	for b in w["blocks"]:
		world.add_block(b[0], b[1], b[2])
	if w["kind"] == "korek":
		_queue_up(w)


## Prostopadloscian obrocony zgodnie z ulica: sz = (wzdluz, w poprzek).
func _slab(mb, p: Vector2, y: float, sz: Vector2, h: float, d: Vector2, c: Color) -> void:
	var s := Vector2(-d.y, d.x)
	var q := []
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var v: Vector2 = p + d * k.x * sz.x * 0.5 + s * k.y * sz.y * 0.5
		q.append(Vector3(v.x, y + h * 0.5, v.y))
	mb.quad(q[0], q[1], q[2], q[3], c, Vector3.UP)
	if h > 0.03:
		for i in 4:
			var u: Vector3 = q[i]
			var v: Vector3 = q[(i + 1) % 4]
			mb.quad(u - Vector3(0, h, 0), v - Vector3(0, h, 0), v, u, c.darkened(0.15))


func _digger(mb, p: Vector2, d: Vector2) -> void:
	_slab(mb, p, 0.12, Vector2(0.95, 0.62), 0.2, d, Color("#23272d"))
	_slab(mb, p, 0.36, Vector2(0.72, 0.5), 0.3, d, Color("#f2b200"))
	_slab(mb, p - d * 0.05, 0.60, Vector2(0.34, 0.3), 0.22, d, Color(0.15, 0.2, 0.25))
	_slab(mb, p + d * 0.75, 0.50, Vector2(0.85, 0.12), 0.1, d, Color("#d99a00"))
	_slab(mb, p + d * 1.2, 0.18, Vector2(0.22, 0.34), 0.22, d, Color("#4a4d52"))


func _worker(p: Vector2, look: Vector2) -> void:
	if world.is_solid_at(p):
		return
	var w = game.crowd.add(p, 18, "ev:roboty", "stand")
	w.face = (look - p).normalized() if look.distance_to(p) > 0.2 else Vector2(0, 1)
	w.goal = p
	w.spd = 0.05


func _label(n: Node3D, t: String, p: Vector2, bg: Color, fg: Color) -> void:
	var w := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.0042 + 0.2
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 0.62, 0), Vector3(w, 0.03, 0.40), Color(bg.r, bg.g, bg.b, 0.94))
	for sx in [-w * 0.4, w * 0.4]:
		mb.cylinder_y(Vector3(sx, 0.3, 0), 0.02, 0.6, Color("#8a8d92"), 0.0, 5)
	_mi(n, mb.to_mesh(), p, 0.0)
	var l := Label3D.new()
	l.text = t
	l.font = FONT
	l.font_size = 32
	l.pixel_size = 0.0084
	l.outline_size = 0
	l.modulate = fg
	l.position = Vector3(p.x, 0.66, p.y)
	l.rotation.x = -PI * 0.5
	n.add_child(l)


## Korek: zderzak w zderzak na jednym pasie.
func _queue_up(w: Dictionary) -> void:
	var fwd: bool = w["dir"] > 0.0
	var n := int(minf(w["l"] / 1.75, 13.0))
	for i in n:
		var p: Vector2 = w["mid"] + w["d"] * (i - n * 0.5) * 1.75
		var busy := false
		for v in game.vehicles:
			if v.pos.distance_to(p) < 1.5:
				busy = true
		if busy or p.distance_to(game.player_pos()) < 12.0:
			continue
		var v = game.spawn_vehicle([1, 2, 3, 1, 5, 2, 4, 0, 19, 20, 20, 22, 23, 24, 25, 39][game.rng.randi() % 16], p, 0.0, "traffic")
		v.start_traffic({"p": p, "dir": w["d"], "way": w["way"], "a": w["a"], "b": w["b"]}, fwd)
		v.vel = Vector2.ZERO
		v.jam = true


## Ograniczenie predkosci ruchu w danym miejscu (korek, kontrola), kafle/s.
func pace(v) -> float:
	for w in works:
		if w["kind"] == "korek" and w["node"] != null and world.roads.ekey(v.pa, v.pb) == world.roads.ekey(w["a"], w["b"]) and v.dir.dot(w["d"]) * w["dir"] > 0.0:
			return 0.35 + 0.35 * maxf(0.0, sin(game.time * 0.6 + v.pos.x * 0.4))
	if not check.is_empty() and v.pos.distance_squared_to(check["pos"]) < 70.0:
		return 1.4
	return 99.0


func _green(w: Dictionary) -> int:                           # 1: zielone dla jadacych od A do B, -1: od B do A, 0: nikt
	var t := fposmod(game.time + w["phase"], 2.0 * (GREEN_T + ALL_RED))
	return 1 if t < GREEN_T else 0 if t < GREEN_T + ALL_RED else -1 if t < 2.0 * GREEN_T + ALL_RED else 0


## Wolna droga do czerwonego swiatla wahadla.
func gate(v) -> float:
	for w in works:
		if w["kind"] != "wahadlo" or w["node"] == null:
			continue
		var rel: Vector2 = v.pos - w["mid"]
		if rel.length_squared() > 200.0 or absf(rel.dot(Vector2(-w["d"].y, w["d"].x))) > w["hw"] + 0.4:
			continue
		var go := 1.0 if v.dir.dot(w["d"]) > 0.0 else -1.0
		var ahead: float = -4.3 - rel.dot(w["d"]) * go - v.length * 0.5
		if ahead > -0.4 and ahead < 7.0 and _green(w) != int(go):
			return maxf(0.0, ahead)
	return 99.0


## Przesuniecie na wolny pas przy zwezeniu (jadacy prawym pasem omijaja wykop).
func shift(v, t: Vector2) -> Vector2:
	for w in works:
		if w["kind"] != "wahadlo" or w["node"] == null:
			continue
		var s := Vector2(-w["d"].y, w["d"].x)
		var rel: Vector2 = t - w["mid"]
		if absf(rel.dot(w["d"])) < 4.6 and absf(rel.dot(s)) < w["hw"] + 0.5 and v.dir.dot(w["d"]) > 0.0:
			return t - s * (rel.dot(s) + w["hw"] * 0.42)
	return t


## Czy punkt lezy w wykopie (zeby nie stawiac tam aut).
func in_works(p: Vector2) -> bool:
	for w in works:
		if w["kind"] != "korek" and w["mid"].distance_squared_to(p) < 1600.0:
			var rel: Vector2 = p - w["mid"]
			var half: float = w["l"] * 0.5 if w["kind"] == "zamkniete" else 5.0
			if absf(rel.dot(w["d"])) < half and absf(rel.dot(Vector2(-w["d"].y, w["d"].x))) < w["hw"] + 0.8:
				return true
	return false


func noise_at(p: Vector2) -> float:
	var k := 0.0
	for w in works:
		if w["node"] != null and w["kind"] != "korek" and game.clock > 0.27 and game.clock < 0.80 and int(game.time / 3.7) % 3 != 0:
			k = maxf(k, 1.0 - w["mid"].distance_to(p) / 22.0)
	return clampf(k, 0.0, 1.0)


# ------------------------------------------------------------------ kontrola drogowa
func start_check(ahead := 30.0) -> bool:
	var v = game.pcar
	var p: Vector2 = game.player_pos() + (v.dir if v != null else Vector2.from_angle(game.rng.randf() * TAU)) * ahead
	var r: Dictionary = world.roads.nearest(p, 9.0)
	if r.is_empty() or world.roads.kind(r["way"]) > 4 or world.roads.nodes[r["a"]].distance_to(world.roads.nodes[r["b"]]) < 4.0:
		return false
	var d: Vector2 = r["dir"]
	if v != null and d.dot(v.dir) < 0.0:
		d = -d
	var s := Vector2(-d.y, d.x)                               # pobocze po prawej stronie jadacego
	var hw: float = world.roads.width(r["way"]) * 0.5
	var c: Vector2 = r["p"] + s * (hw + 0.5)
	for q in [c, c + d * 0.7, c - d * 0.7]:
		if world.is_solid_at(q):
			return false
	var car = game.spawn_vehicle(10, c + d * 1.4, d.angle(), "block", "policja")
	car.siren = true
	car.keep = true
	var cops := []
	for i in 2:
		var a = game.spawn_actor("policja", r["p"] + s * (hw + 0.12) - d * (0.2 + i * 0.9))
		a.post = true
		a.facing = -d
		cops.append(a)
	var n := Node3D.new()
	add_child(n)
	_label(n, "KONTROLA DROGOWA", r["p"] + s * (hw + 0.9) - d * 5.0, Color("#1f55b5"), Color.WHITE)
	check = {"pos": r["p"], "dir": d, "node": n, "cops": cops, "car": car, "t": 150.0, "seen": false, "done": false}
	return true


func _end_check() -> void:
	if check.is_empty():
		return
	check["node"].queue_free()
	for a in check["cops"]:
		if is_instance_valid(a):
			a.post = false
	if is_instance_valid(check["car"]):
		check["car"].keep = false
	check = {}


func _check_tick(dt: float, pp: Vector2) -> void:
	if check.is_empty():
		if game.pcar == null or game.heat_level() > 0 or game.missions.active() and game.missions.step_data()["t"] in ["chase", "survive", "race"]:
			return
		var h: float = game.clock * 24.0
		_check_t -= dt * (1.8 if game.day % 7 >= 4 and (h > 20.0 or h < 5.0) else 1.0)
		if _check_t <= 0.0 and game.pcar.speed > 2.0:
			_check_t = game.rng.randf_range(150.0, 300.0) if start_check() else 4.0
		return
	check["t"] -= dt
	var rel: Vector2 = pp - check["pos"]
	var far := rel.length()
	if check["t"] <= 0.0 and far > 24.0 or far > 60.0:
		_end_check()
		return
	if check["done"] or game.pcar == null:
		return
	if game.heat_level() > 0:
		check["done"] = true
		return
	var along: float = rel.dot(check["dir"])
	if far < 15.0 and along < 0.0 and not check["seen"]:
		check["seen"] = true
		game.hud.message("Kontrola drogowa: zwolnij i zatrzymaj się przy policjancie.")
		game.sfx.play("whistle", 0.6)
		if check["cops"][0].state != "ko":
			check["cops"][0].speak("Proszę zjechać na bok!", 3.0)
	if not check["seen"]:
		return
	if far < 3.0 and game.pcar.vel.length() < 0.7:
		check["done"] = true
		game.traffic_stop()
	elif along > 3.4 and far < 9.0:
		check["done"] = true
		game.hud.message("Nie zatrzymałeś się do kontroli. Radiowóz już rusza.")
		game.set_heat_min(2)
		game.crime(4.0, pp)
		for a in check["cops"]:
			if is_instance_valid(a):
				a.post = false
		if is_instance_valid(check["car"]):
			check["car"].keep = false
			check["car"].mode = "chase"
			check["car"].crew = 0


# ------------------------------------------------------------------ petla
func tick(dt: float) -> void:
	if _reg != world.region:
		reset()
		_place_cams()
	var pp: Vector2 = game.player_pos()
	_cams_tick(dt, pp)
	_post_tick(dt)
	_check_tick(dt, pp)
	_t -= dt
	if _t <= 0.0:
		_t = 3.0
		var n := {"zamkniete": 0, "wahadlo": 0, "korek": 0}
		for w in works.duplicate():
			var d: float = w["mid"].distance_to(pp)
			if (w["t"] <= 0.0 and d > 34.0) or d > 330.0:
				_end_work(w)
			else:
				n[w["kind"]] += 1
		var h: float = game.clock * 24.0
		var rush: bool = game.day % 7 < 5 and (h > 6.5 and h < 9.0 or h > 14.0 and h < 17.8)
		if n["zamkniete"] < 2 and game.rng.randf() < 0.35:
			start_work("zamkniete", pp)
		elif n["wahadlo"] < 1 and game.rng.randf() < 0.3:
			start_work("wahadlo", pp)
		elif n["korek"] < (2 if rush else 1) and game.rng.randf() < (0.35 if rush else 0.12) and h > 6.0 and h < 22.0:
			start_work("korek", pp, 34.0, 130.0)
	for w in works:
		w["t"] -= dt
		var d: float = w["mid"].distance_to(pp)
		if w["node"] == null and d < 46.0:
			_show(w)
		elif w["node"] != null and d > 64.0:
			_hide(w)
			game.crowd.remove_own("ev:roboty")
		if w["node"] != null and w["kind"] == "wahadlo":
			var g := _green(w)
			w["lamps"][0].albedo_color = Color("#3dff6a") if g == 1 else Color("#ff3326")
			w["lamps"][1].albedo_color = Color("#3dff6a") if g == -1 else Color("#ff3326")


func lights(l) -> void:
	var c: Vector2 = game.cam_pos
	for w in works:
		if w["node"] == null or w["mid"].distance_squared_to(c) > 1600.0:
			continue
		if w["kind"] == "zamkniete":
			for e in [-1.0, 1.0]:
				l.point(w["mid"] + w["d"] * e * (w["l"] * 0.5 - 1.4), 3.0, Color(1.0, 0.6, 0.1), 0.9 if int(game.time * 1.6 + e) % 2 == 0 else 0.15)
		elif w["kind"] == "wahadlo":
			var g := _green(w)
			for e in [-1.0, 1.0]:
				l.point(w["mid"] + w["d"] * e * 4.0, 2.4, Color(0.3, 1.0, 0.4) if g == -int(e) else Color(1.0, 0.25, 0.2), 0.8)
			l.point(w["mid"], 5.0, Color(1.0, 0.95, 0.85), 0.8)
	if not check.is_empty():
		l.point(check["pos"], 5.0, Color(0.95, 0.97, 1.0), 0.8)
