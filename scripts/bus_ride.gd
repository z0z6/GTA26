extends Node3D
## Przejazd autobusem miedzy miastami. Droga ma prawdziwy ksztalt (data/routes.json, OSM), skrocony tak, zeby jazda trwala 14-22 s.
## Teren przy drodze jest uproszczony: las, pola, zabudowa i woda pochodza z mapy (probka co 100 m po obu stronach).

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const Cars := preload("res://scripts/cars.gd")
const FONT: Font = preload("res://fonts/Anton-Regular.ttf")
const OX := -30000.0                # daleko od mapy miasta
const SPEED := 26.0                 # kafli na sekunde

var game
var from_id := ""
var to_id := ""
var km := 0.0
var dist := 0.0                     # przejechane, w kaflach animacji
var total := 1.0
var villages: Array = []            # [nazwa, ulamek trasy]
var refs: Array = []
var _p := PackedVector2Array()
var _cum := PackedFloat32Array()
var _bus: Node3D
var _cam: Camera3D
var _cars: Array = []
var _v := 0.0
var shape := PackedVector2Array()   # ksztalt trasy do mapki w HUD (0..1)


static func routes() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json"))


static func info(rt: Dictionary, a: String, b: String) -> Dictionary:
	return rt[a + "-" + b] if rt.has(a + "-" + b) else rt.get(b + "-" + a, {})


func setup(g, a: String, b: String, rt: Dictionary) -> void:
	game = g
	from_id = a
	to_id = b
	var back := not rt.has(a + "-" + b)
	var d := info(rt, a, b)
	km = d["km"]
	var raw := PackedVector2Array()
	var fl: Array = d["p"]
	for i in range(0, fl.size(), 2):
		raw.append(Vector2(fl[i], fl[i + 1]))
	var L: String = d["l"]
	var R: String = d["r"]
	for q in d["v"]:
		villages.append([q[0], clampf(q[1] / (km * 1000.0), 0.0, 1.0)])
	for q in d["ref"]:
		refs.append([q[0], clampf(q[1] / (km * 1000.0), 0.0, 1.0)])
	if back:
		raw.reverse()
		var t := L.reverse()
		L = R.reverse()
		R = t
		for q in villages:
			q[1] = 1.0 - q[1]
		villages.reverse()
		refs.reverse()
		for i in refs.size():                                     # numer obowiazuje od drugiego konca odcinka
			refs[i][1] = 0.0 if i == 0 else 1.0 - refs[i - 1][1]
	var r := Rect2(raw[0], Vector2.ZERO)
	for q in raw:
		r = r.expand(q)
	var sc := maxf(r.size.x, r.size.y)
	for q in raw:
		shape.append((q - r.position) / sc)
	total = clampf(300.0 + km * 3.4, 340.0, 560.0)
	# rowne probki, skala i wygladzenie zakretow
	var c := PackedFloat32Array([0.0])
	for i in range(1, raw.size()):
		c.append(c[i - 1] + raw[i].distance_to(raw[i - 1]))
	var n := int(total / 2.0)
	var k := 0
	for i in n + 1:
		var s := c[c.size() - 1] * i / n
		while k < c.size() - 2 and c[k + 1] < s:
			k += 1
		_p.append(raw[k].lerp(raw[k + 1], (s - c[k]) / maxf(0.01, c[k + 1] - c[k])) * total / c[c.size() - 1])
	for z in 14:
		var o := _p.duplicate()
		for i in range(1, _p.size() - 1):
			_p[i] = (o[i - 1] + o[i] * 2.0 + o[i + 1]) * 0.25
	var o0 := _p[0]
	_cum.append(0.0)
	for i in _p.size():
		_p[i] -= o0
		if i > 0:
			_cum.append(_cum[i - 1] + _p[i].distance_to(_p[i - 1]))
	total = _cum[_cum.size() - 1]
	position = Vector3(OX, 0, 0)
	_build(L, R)
	_cam = Camera3D.new()
	_cam.fov = 44.0
	_cam.near = 1.0
	_cam.far = 130.0
	_cam.cull_mask &= ~2               # bez blizniakow mapy slonca
	add_child(_cam)
	_cam.current = true
	dist = 2.0
	tick(0.001)


func _at(s: float) -> Array:
	var i := clampi(_cum.bsearch(s) - 1, 0, _p.size() - 2)
	var t := (s - _cum[i]) / maxf(0.001, _cum[i + 1] - _cum[i])
	var a := (_p[mini(i + 1, _p.size() - 1)] - _p[maxi(i - 1, 0)]).normalized()
	var b := (_p[mini(i + 2, _p.size() - 1)] - _p[i]).normalized()
	return [_p[i].lerp(_p[i + 1], t), a.lerp(b, t).normalized()]


func _mesh(mb) -> void:
	if mb.vertex_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = game.world.obj_mat
	add_child(mi)


func _build(L: String, R: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(from_id + to_id)
	var ground := MeshBuilder.new()
	var road := MeshBuilder.new()
	var stuff := MeshBuilder.new()
	var fields := [Color("#8d9a4e"), Color("#a89a58"), Color("#6f8a44"), Color("#7a6a48"), Color("#94a35c"), Color("#b3a765")]
	var g := PlaneMesh.new()
	g.size = Vector2(1700, 1700)
	var gi := MeshInstance3D.new()
	gi.mesh = g
	var gm := ShaderMaterial.new()
	gm.shader = game.world.OBJECT_SHADER
	gm.set_shader_parameter("tint", Color("#768a4a"))
	gi.material_override = gm
	gi.position.y = -0.3
	add_child(gi)
	var trees := []
	for i in _p.size() - 1:
		var a := _p[i]
		var b := _p[i + 1]
		var na := (_at(_cum[i])[1] as Vector2).orthogonal() * -1.0
		var nb := (_at(_cum[i + 1])[1] as Vector2).orthogonal() * -1.0
		var q := func(m, x0: float, x1: float, y: float, c: Color) -> void:
			m.quad(Vector3(a.x + na.x * x0, y, a.y + na.y * x0), Vector3(b.x + nb.x * x0, y, b.y + nb.y * x0), Vector3(b.x + nb.x * x1, y, b.y + nb.y * x1), Vector3(a.x + na.x * x1, y, a.y + na.y * x1), c, Vector3.UP)
		q.call(road, -1.45, 1.45, 0.0, Color("#6d6a5c"))
		q.call(road, -1.15, 1.15, 0.012, Color("#45484d"))
		for s in [-1.05, 1.02]:
			q.call(road, s, s + 0.05, 0.02, Color("#dfe0da"))
		if i % 3 != 0:
			q.call(road, -0.03, 0.03, 0.02, Color("#dfe0da"))
		if i % 60 == 59:
			_mesh(road)
			_mesh(stuff)
			_mesh(ground)
			road = MeshBuilder.new()
			stuff = MeshBuilder.new()
			ground = MeshBuilder.new()
		for sd in [-1.0, 1.0]:
			var str := L if sd < 0.0 else R
			var kind := str[clampi(int(float(i) / _p.size() * str.length()), 0, str.length() - 1)]
			var u: float = float(i) / _p.size()
			var town := u < 0.045 or u > 0.955
			for vq in villages:
				if absf(vq[1] - u) < 0.012:
					town = true
			if town:
				kind = "2"
			var col: Color = fields[(i / 7 * 5 + (0 if sd < 0 else 3)) % fields.size()]
			match kind:
				"1":
					col = Color("#3f5a32")
				"2":
					col = Color("#7f9058")
				"3":
					col = Color("#3f7f9c")
			q.call(ground, sd * 1.4, sd * 34.0, -0.04 - (i % 8) * 0.012, col)
			if kind == "1":
				for t in 5:
					trees.append([a + na * sd * rng.randf_range(2.8, 24.0) + (b - a) * rng.randf(), rng.randf_range(0.9, 1.6), 1])
			elif kind == "0" and rng.randf() < 0.22:
				trees.append([a + na * sd * 2.4, rng.randf_range(0.9, 1.3), 0])
			elif kind == "2" and i % (2 if town else 4) == 0:
				var c: Vector2 = a + na * sd * rng.randf_range(4.0, 5.5)
				_house(stuff, c, na * sd, rng, 1 + int(town and (u < 0.045 or u > 0.955)) * (1 + rng.randi() % 3))
				if rng.randf() < 0.5:
					_house(stuff, a + na * sd * rng.randf_range(9.0, 14.0), na * sd, rng, 1)
	_mesh(ground)
	_mesh(road)
	_mesh(stuff)
	for kind in 2:
		var mb := MeshBuilder.new()
		mb.cylinder_y(Vector3(0, 0.3, 0), 0.06, 0.6, Color("#5a4632"), 0.0, 5)
		if kind == 1:
			for z in 3:
				mb.frustum(0.45 + z * 0.55, 1.25 + z * 0.55, [-0.62 + z * 0.14, 0.62 - z * 0.14, -0.62 + z * 0.14, 0.62 - z * 0.14], [-0.05, 0.05, -0.05, 0.05], Color("#2f4f2c").lightened(z * 0.05), Color("#4b6d3e"))
		else:
			mb.sphere(Vector3(0, 1.15, 0), Vector3(0.7, 0.75, 0.7), Color("#5c7d3c"), 0.0, 8, 6)
			mb.sphere(Vector3(0.25, 1.5, 0.1), Vector3(0.45, 0.5, 0.45), Color("#6d9148"), 0.0, 7, 5)
		var list := []
		for t in trees:
			if t[2] == kind:
				list.append(t)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mb.to_mesh()
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * list[i][1] * 1.25), Vector3(list[i][0].x, 0, list[i][0].y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = game.world.obj_mat
		add_child(mi)
	for q in villages:
		_board(q[0], q[1], Color("#0b6b43"), Color.WHITE)
	for q in refs:
		_board(q[0], clampf(q[1] + 0.012, 0.02, 0.98), Color("#c8372d") if not String(q[0]).is_valid_int() or int(q[0]) < 100 else Color("#ffc20e"), Color.WHITE if not String(q[0]).is_valid_int() or int(q[0]) < 100 else Color("#15181c"), -1.0)
	_board(game.CITY[to_id][0], 0.95, Color("#0b6b43"), Color.WHITE)
	var m: Dictionary = Cars.build(8, rng, Color("#e8b41f"))
	_bus = _veh(m)
	for i in 7:
		var c := _veh(Cars.build([[1, 23], [2, 20], [3, 21], [5, 27, 39], [7, 29, 32], [0, 22], [9, 37]][i].pick_random(), rng))
		_cars.append({"n": c, "s": 40.0 + i * 75.0, "v": -14.0 - rng.randf() * 5.0})


func _veh(m: Dictionary) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = m["mesh"]
	mi.material_override = game.world.car_mat
	n.add_child(mi)
	add_child(n)
	return n


func _house(mb, c: Vector2, n: Vector2, rng: RandomNumberGenerator, fl: int) -> void:
	for q in _p.size():                                         # nie na drodze (ostry zakret)
		if q % 3 == 0 and _p[q].distance_squared_to(c) < 7.0:
			return
	var w := rng.randf_range(1.5, 2.6)
	var d := rng.randf_range(1.4, 2.0)
	var h := 0.7 * fl
	var wall := Color(["#d8cdb6", "#e2dccb", "#d6c3b6", "#c9c2b4", "#e6d2b0"][rng.randi() % 5])
	var roof := Color(["#99523c", "#7d4636", "#54575b", "#6a5a4c"][rng.randi() % 4])
	if absf(n.x) > absf(n.y):
		var t := w
		w = d
		d = t
	mb.box(Vector3(c.x, h * 0.5, c.y), Vector3(w, h, d), wall)
	for k in 3:
		mb.box(Vector3(c.x + (k - 1) * w * 0.3, h * 0.55, c.y), Vector3(0.22, 0.26, d + 0.03), Color(0.52, 0.46, 0.33, 0.7))
	if fl <= 2:
		var hw := w * 0.5 + 0.1
		var hd := d * 0.5 + 0.1
		if w > d:
			mb.frustum(h, h + 0.7, [c.x - hw, c.x + hw, c.y - hd, c.y + hd], [c.x - hw, c.x + hw, c.y - 0.04, c.y + 0.04], roof, roof)
		else:
			mb.frustum(h, h + 0.7, [c.x - hw, c.x + hw, c.y - hd, c.y + hd], [c.x - 0.04, c.x + 0.04, c.y - hd, c.y + hd], roof, roof)


func _board(t: String, u: float, bg: Color, fg: Color, side := 1.0) -> void:
	var q := _at(u * total)
	var d: Vector2 = q[1]
	var n := Node3D.new()
	var p: Vector2 = q[0] + Vector2(-d.y, d.x) * 2.3 * side
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = atan2(-d.x, -d.y)
	var w := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.011 + 0.4
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 1.35, 0), Vector3(w, 0.9, 0.05), Color(bg.r, bg.g, bg.b, 0.7))
	for sx in [-w * 0.4, w * 0.4]:
		mb.cylinder_y(Vector3(sx, 0.45, -0.04), 0.035, 0.9, Color("#8a8d92"), 0.0, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = game.world.obj_mat
	n.add_child(mi)
	var l := Label3D.new()
	l.text = t
	l.font = FONT
	l.font_size = 64
	l.pixel_size = 0.011
	l.outline_size = 0
	l.modulate = fg
	l.position = Vector3(0, 1.36, 0.04)
	n.add_child(l)
	add_child(n)


func progress() -> float:
	return clampf(dist / total, 0.0, 1.0)


func next_village() -> String:
	var u := progress()
	for q in villages:
		if q[1] > u:
			return q[0]
	return game.CITY[to_id][0]


func done() -> bool:
	return dist >= total - 3.0


func _put(n: Node3D, s: float, lane: float, sgn: float) -> Vector2:
	var q := _at(clampf(s, 0.0, total - 0.1))
	var d: Vector2 = q[1]
	var p: Vector2 = q[0] + Vector2(-d.y, d.x) * lane
	n.position = Vector3(p.x, 0.02, p.y)
	n.rotation.y = atan2(-d.x * sgn, -d.y * sgn)
	return p


func tick(dt: float) -> void:
	var want := SPEED * clampf(minf(dist, total - dist) / 26.0, 0.18, 1.0)
	_v = lerpf(_v, want, minf(1.0, dt * 2.0))
	dist = minf(total, dist + _v * dt)
	var p := _put(_bus, dist, 0.56, 1.0)
	_bus.position.y = 0.02 + absf(sin(dist * 1.7)) * 0.02
	_bus.rotation.z = sin(dist * 0.6) * 0.012
	for c in _cars:
		c["s"] += c["v"] * dt
		if c["s"] < dist - 20.0:
			c["s"] = dist + game.rng.randf_range(60.0, 260.0)
		c["n"].visible = c["s"] < total - 4.0
		_put(c["n"], c["s"], -0.56, -1.0)
	# kamera z tylu i z gory; rzut obejmuje droge przed autobusem
	var q := _at(minf(dist + 7.0, total - 0.1))
	var d: Vector2 = _at(minf(dist + 3.0, total - 0.1))[1]
	var cp := Vector3(p.x - d.x * 10.0, 12.5, p.y - d.y * 10.0)
	_cam.position = cp if dt < 0.002 else _cam.position.lerp(cp, minf(1.0, dt * 5.0))
	_cam.look_at_from_position(position + _cam.position, position + Vector3(q[0].x, 0.0, q[0].y), Vector3.UP)
	var l = game.lights
	var on: bool = game.night_cur >= 0.02
	l.set_active(on)
	if on:
		var wp := p + Vector2(OX, 0)
		var bd: Vector2 = _at(dist)[1]
		l.begin(wp + bd * 12.0)
		l.cone(wp + bd * 1.0, bd, 16.0, 6.0, Color(1.0, 0.93, 0.74), 1.1)
		l.point(wp, 3.0, Color(1.0, 0.9, 0.7), 0.5)
		for c in _cars:
			var w := Vector2(c["n"].position.x + OX, c["n"].position.z)
			var a: Vector2 = _at(clampf(c["s"], 0.0, total - 0.1))[1]
			l.cone(w - a * 0.6, -a, 10.0, 3.4, Color(1.0, 0.93, 0.74), 0.8)
		l.end()
