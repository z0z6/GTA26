extends RefCounted
## Buduje siatke budynkow z wielokatow (JSON z mapy OSM): sciany, dachy plaskie i spadziste, dodatki.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")
const FLOOR_H := ScaleCfg.FLOOR_M / ScaleCfg.METRES_PER_TILE    # ok. 0,67 kafla (dawniej 0,55 = 2,4 m)

const WALLS := [
	["#d8cdb6", "#e2dccb", "#cbbd9f", "#d6c3b6", "#bcc4b8", "#d2d2ca"],   # 0 dom
	["#b8a890", "#a7a199", "#c4b59a", "#b09a82", "#a9aaa0", "#bcae9c"],   # 1 szopa
	["#d8d4c8", "#cfcbbd", "#c7ccc9", "#dcd3be", "#c9c2b4", "#d2d8d6"],   # 2 blok
	["#c9c8c2", "#bfc3c4", "#d0cdc2", "#b9bdb8", "#c8c4b6", "#c0c5c8"],   # 3 wielka plyta
	["#a9b0b8", "#9ea6ad", "#b8b4a8", "#8f98a0", "#b0b6b2", "#a4a8a0"],   # 4 hala
	["#e2cfa0", "#d8b88a", "#e8d9b8", "#cdb596", "#dcc3a6", "#e6d2b0"],   # 5 kamienica
	["#e9dfc6", "#b5603f", "#efe8d8", "#a85a3e", "#ddd2ba", "#c06a48"],   # 6 kosciol
]
const ROOF_PITCHED := ["#99523c", "#7d4636", "#5c4d45", "#54575b", "#6a5a4c"]
const ROOF_FLAT := ["#7a7d80", "#5d6366", "#8e9091", "#a1695a", "#6e7e68", "#8a7f74", "#4f5458"]

const K_WALL := 0.0
const K_FLAT := 0.34
const K_SOLAR := 0.45
const K_PITCH := 0.67
const K_SHEET := 0.75
const K_GABLE := 1.0

static var _wall_cols: Array = []
static var _pitch_cols: Array = []
static var _flat_cols: Array = []


static func _init_palettes() -> void:
	if _wall_cols.size() > 0:
		return
	for g in WALLS:
		var arr := []
		for h in g:
			arr.append(Color.html(h))
		_wall_cols.append(arr)
	for h in ROOF_PITCHED:
		_pitch_cols.append(Color.html(h))
	for h in ROOF_FLAT:
		_flat_cols.append(Color.html(h))


static func build_chunk(buildings: Array, ox: float, oz: float) -> ArrayMesh:
	_init_palettes()
	var mb := MeshBuilder.new()
	for b in buildings:
		_add_building(mb, b, ox, oz)
	return mb.to_mesh()


static func _col(c: Color, kind: float) -> Color:
	return Color(c.r, c.g, c.b, kind)


static func _add_building(mb, b: Dictionary, ox: float, oz: float) -> void:
	var flat: Array = b["p"]
	var pts := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		pts.append(Vector2(flat[i] - ox, flat[i + 1] - oz))
	if pts.size() < 3:
		return
	var style: int = int(b["t"])
	var floors: int = int(b["n"])
	var H := float(floors) * FLOOR_H
	var wall_c: Color = _wall_cols[style][int(b["w"]) % 6]
	var area := _signed_area(pts)
	if area < 0.0:
		pts.reverse()
		area = -area
	var extra := Vector2(H, float(style))
	_add_walls(mb, pts, H, wall_c, extra)
	var roof_type: int = int(b["r"])
	var seed_v: int = int(absf(flat[0] * 131.0 + flat[1] * 71.0)) + floors * 7
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	if style == 6:
		_add_tower(mb, b, pts, H, wall_c, area, rng)
	if roof_type != 0 and b.has("q"):
		var q: Array = b["q"]
		_add_pitched_roof(mb, Vector2(q[0] - ox, q[1] - oz), q[2], q[3], q[4], H, wall_c,
			_pitch_cols[int(b["c"]) % _pitch_cols.size()], roof_type == 2, extra, rng, style)
	else:
		var fc: Color = _flat_cols[int(b["c"]) % _flat_cols.size()]
		_add_flat_roof(mb, pts, H, fc, rng, style, area)


## Wieza koscielna z iglica i krzyzem na koncu nawy.
static func _add_tower(mb, b: Dictionary, pts: PackedVector2Array, H: float, wall_c: Color, area: float, rng: RandomNumberGenerator) -> void:
	var c := Vector2.ZERO
	for p in pts:
		c += p / pts.size()
	var r := clampf(sqrt(area) * 0.13, 0.32, 0.85)
	var ang := 0.0
	var t := c
	if b.has("q"):
		var q: Array = b["q"]
		ang = q[4]
		t = c + Vector2.from_angle(ang) * (float(q[2]) - r) * (-1.0 if cos(ang) >= 0.0 else 1.0)
	else:
		for p in pts:
			if p.distance_to(c) > t.distance_to(c):
				t = p
		t = t.lerp(c, 0.3)
	var u := Vector2.from_angle(ang) * r
	var v := Vector2(-u.y, u.x)
	var sq := PackedVector2Array([t - u - v, t + u - v, t + u + v, t - u + v])
	if _signed_area(sq) < 0.0:
		sq.reverse()
	var th := H * 1.75
	_add_walls(mb, sq, th, wall_c, Vector2(th, 6.0))
	var top := Vector3(t.x, th + r * 3.4, t.y)
	for i in 4:
		var a := (sq[i] - t) * 1.1 + t
		var d := (sq[(i + 1) % 4] - t) * 1.1 + t
		mb.tri(Vector3(a.x, th, a.y), Vector3(d.x, th, d.y), top, _col(Color("#4f6a62"), K_SHEET))
	mb.planar_uv = true
	mb.box(top + Vector3(0, 0.05, 0), Vector3(0.05, 0.3, 0.05), Color(0.85, 0.72, 0.3, K_SHEET))
	mb.box(top + Vector3(0, 0.12, 0), Vector3(0.26, 0.05, 0.05), Color(0.85, 0.72, 0.3, K_SHEET))
	mb.planar_uv = false


static func _signed_area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var j := (i + 1) % p.size()
		a += p[i].x * p[j].y - p[j].x * p[i].y
	return a * 0.5


static func _add_walls(mb, pts: PackedVector2Array, H: float, c: Color, extra: Vector2) -> void:
	var cum := 0.0
	var wc := _col(c, K_WALL)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := b - a
		var len := e.length()
		if len < 0.01:
			continue
		var n2 := Vector2(e.y, -e.x) / len
		var n := Vector3(n2.x, 0.0, n2.y)
		mb.quad(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, H, b.y), Vector3(a.x, H, a.y),
			wc, n, Vector2(cum, 0.0), Vector2(cum + len, 0.0), Vector2(cum + len, H), Vector2(cum, H), extra)
		cum += len


static func _add_flat_roof(mb, pts: PackedVector2Array, H: float, c: Color, rng: RandomNumberGenerator, style: int, area: float) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	var rc := _col(c, K_FLAT)
	var base: int = mb.vertex_count()
	for p in pts:
		mb.add_vertex(Vector3(p.x, H, p.y), Vector3.UP, rc, p, Vector2(0.0, 0.0))
	if tri.size() >= 3:
		for t in tri:
			mb.idx.append(base + t)
	else:
		for i in range(1, pts.size() - 1):
			mb.idx.append_array([base, base + i, base + i + 1])
	# attyka: waski pas wokol dachu (krawedz lekko wyzej)
	_add_parapet(mb, pts, H, rc)
	# dodatki na dachach: klimatyzatory, swietliki, nadbudowki klatek schodowych
	if style >= 2 and area > 2.0:
		var bb := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			bb = bb.expand(p)
		var n := clampi(1 + int(area / 5.0), 1, 7)
		mb.planar_uv = true
		for k in n:
			for attempt in 14:
				var cx := rng.randf_range(bb.position.x, bb.end.x)
				var cz := rng.randf_range(bb.position.y, bb.end.y)
				var big := rng.randf() < 0.18
				var sx := rng.randf_range(0.30, 0.6) if big else rng.randf_range(0.16, 0.42)
				var sz := rng.randf_range(0.30, 0.55) if big else rng.randf_range(0.16, 0.34)
				var corners := [Vector2(cx - sx, cz - sz), Vector2(cx + sx, cz - sz), Vector2(cx + sx, cz + sz), Vector2(cx - sx, cz + sz)]
				var ok := true
				for cr in corners:
					if not Geometry2D.is_point_in_polygon(cr, pts):
						ok = false
						break
				if ok:
					var hh := rng.randf_range(0.22, 0.34) if big else rng.randf_range(0.08, 0.2)
					var col := Color(0.58, 0.6, 0.62, K_FLAT)
					var r := rng.randf()
					if r < 0.25:
						col = Color(0.50, 0.66, 0.78, K_FLAT)      # swietlik
						hh = 0.07
					elif r < 0.5:
						col = Color(0.42, 0.44, 0.47, K_FLAT)
					elif r < 0.7:
						col = Color(0.72, 0.68, 0.62, K_FLAT)
					mb.box(Vector3(cx, H + hh * 0.5, cz), Vector3(sx * 2.0, hh, sz * 2.0), col)
					break
		mb.planar_uv = false


static func _add_parapet(mb, pts: PackedVector2Array, H: float, rc: Color) -> void:
	var pc := Color(rc.r * 0.82, rc.g * 0.82, rc.b * 0.82, K_FLAT)
	var ph := 0.07
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := b - a
		var len := e.length()
		if len < 0.01:
			continue
		var n2 := Vector2(e.y, -e.x) / len
		var n := Vector3(n2.x, 0.0, n2.y)
		mb.quad(Vector3(a.x, H, a.y), Vector3(b.x, H, b.y), Vector3(b.x, H + ph, b.y), Vector3(a.x, H + ph, a.y),
			pc, n, a, b, b, a, Vector2(0.0, 0.0))


static func _add_pitched_roof(mb, ctr: Vector2, hw: float, hh: float, ang: float, H: float, wall_c: Color,
		roof_c: Color, hipped: bool, extra: Vector2, rng: RandomNumberGenerator, style: int) -> void:
	var ax := Vector2(cos(ang), sin(ang))
	var pz := Vector2(-sin(ang), cos(ang))
	var ov := 0.07
	var g := clampf(hh * 0.8, 0.22, 1.0)
	var Hr := H + g
	var Hs := H - 0.03
	var sl := sqrt(hh * hh + g * g) + ov
	var rcol := _col(roof_c, K_SHEET if style == 1 or rng.randf() < 0.28 else K_PITCH)
	var gcol := _col(wall_c, K_GABLE)
	var rl := hw + ov if not hipped else maxf(hw - hh * 0.95, 0.04)
	var P := func(along: float, perp: float, y: float) -> Vector3:
		var p: Vector2 = ctr + ax * along + pz * perp
		return Vector3(p.x, y, p.y)
	# dwie dluzsze polacie
	for side in [-1.0, 1.0]:
		var e0: Vector3 = P.call(-(hw + ov), side * (hh + ov), Hs)
		var e1: Vector3 = P.call(hw + ov, side * (hh + ov), Hs)
		var r1: Vector3 = P.call(rl, 0.0, Hr)
		var r0: Vector3 = P.call(-rl, 0.0, Hr)
		var n := (e1 - e0).cross(r0 - e0).normalized()
		if n.y < 0.0:
			n = -n
		var u0 := 0.0
		var u1 := hw * 2.0 + ov * 2.0
		var ur0 := (hw + ov) - rl
		var ur1 := (hw + ov) + rl
		mb.quad(e0, e1, r1, r0, rcol, n, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(ur1, sl), Vector2(ur0, sl), Vector2(0.0, sl))
	# szczyty (trojkaty) albo skosy walmowe
	for end in [-1.0, 1.0]:
		if not hipped:
			var q0: Vector3 = P.call(end * hw, -hh, H)
			var q1: Vector3 = P.call(end * hw, hh, H)
			var q2: Vector3 = P.call(end * hw, 0.0, Hr)
			var n3 := (q1 - q0).cross(q2 - q0).normalized()
			if n3.dot(Vector3(ax.x * end, 0.0, ax.y * end)) < 0.0:
				n3 = -n3
			mb.tri(q0, q1, q2, gcol, n3, Vector2(0, 0), Vector2(hh * 2.0, 0), Vector2(hh, g), extra)
		else:
			var e0: Vector3 = P.call(end * (hw + ov), -(hh + ov), Hs)
			var e1: Vector3 = P.call(end * (hw + ov), hh + ov, Hs)
			var r: Vector3 = P.call(end * rl, 0.0, Hr)
			var n := (e1 - e0).cross(r - e0).normalized()
			if n.y < 0.0:
				n = -n
			mb.tri(e0, e1, r, rcol, n, Vector2(0.0, 0.0), Vector2(hh * 2.0 + ov * 2.0, 0.0), Vector2(hh + ov, sl), Vector2(0.0, sl))
	# panele na polaci od poludnia
	if style != 1 and not hipped and hw > 0.9 and hh > 0.75 and rng.randf() < 0.17:
		var sd := 1.0 if pz.y > 0.0 else -1.0
		var x0 := -hw * rng.randf_range(0.55, 0.8)
		var x1 := hw * rng.randf_range(0.45, 0.8)
		var pp := []
		for q in [[x0, 0.80], [x1, 0.80], [x1, 0.22], [x0, 0.22]]:
			pp.append(P.call(q[0], sd * hh * q[1], H + g * (1.0 - q[1]) + 0.03))
		mb.quad(pp[0], pp[1], pp[2], pp[3], Color(0.1, 0.12, 0.2, K_SOLAR), Vector3(pz.x * sd * 0.5, 0.86, pz.y * sd * 0.5).normalized(),
			Vector2(x0, 0.0), Vector2(x1, 0.0), Vector2(x1, sl * 0.58), Vector2(x0, sl * 0.58))
	# komin
	if style <= 1 or style == 5:
		if rng.randf() < 0.6:
			var along := rng.randf_range(-hw * 0.6, hw * 0.6)
			var cp: Vector2 = ctr + ax * along
			mb.planar_uv = true
			mb.box(Vector3(cp.x, Hr - 0.04, cp.y), Vector3(0.14, 0.34, 0.14), Color(0.45, 0.28, 0.22, K_FLAT))
			mb.planar_uv = false


## Cienie rzucane na ziemie (slonce z polnocnego zachodu). Kazdy wielokat lezy odrobine nizej od poprzedniego: patrz shadow_bld.gdshader.
static func build_shadows(buildings: Array, ox: float, oz: float) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var y := 0.052
	for b in buildings:
		var fl: Array = b["p"]
		var pts := PackedVector2Array()
		for i in range(0, fl.size(), 2):
			pts.append(Vector2(fl[i] - ox, fl[i + 1] - oz))
		var H := float(int(b["n"])) * FLOOR_H + (0.3 if int(b["r"]) != 0 else 0.05)
		var off := Vector2(0.62, 0.50) * H
		var polys := []
		if b.has("q"):
			var all := pts.duplicate()
			for p in pts:
				all.append(p + off)
			polys.append(Geometry2D.convex_hull(all))
		else:
			var moved := PackedVector2Array()
			for p in pts:
				moved.append(p + off)
			polys.append(moved)
			for i in pts.size():
				var j := (i + 1) % pts.size()
				polys.append(PackedVector2Array([pts[i], pts[j], pts[j] + off, pts[i] + off]))
		for poly in polys:
			if poly.size() > 3 and poly[0].is_equal_approx(poly[poly.size() - 1]):
				poly.remove_at(poly.size() - 1)
			var tri := Geometry2D.triangulate_polygon(poly)
			var base: int = mb.vertex_count()
			for p in poly:
				mb.add_vertex(Vector3(p.x, y, p.y), Vector3.UP, Color.WHITE)
			for t in tri:
				mb.idx.append(base + t)
			y = maxf(y - 0.00012, 0.034)
	return mb.to_mesh()
