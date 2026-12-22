extends Node3D
## Swiat gry: Makow Mazowiecki i okolica w promieniu 10 km, w skali 1 kafel = 4,32 m.
## Os X = wschod, Z = poludnie, Y = gora. Teren, budynki, drogi, drzewa i latarnie sa strumieniowane chunkami.
##
## data/region.bin (gzip): W*H bajtow (klasa << 4 | podloze), potem W*H bajtow pokrycia budynkami.
## Klasy: 1 grunt, 2 osiedle, 3 przemysl, 4 pole, 5 trawa, 6 las, 7 woda, 8 ulica, 9 droga krajowa,
## 10 droga wojewodzka/powiatowa, 11 cmentarz, 12 budynek, 13 poza mapa.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const BuildingBuilder := preload("res://scripts/building_builder.gd")
const RoadsScript := preload("res://scripts/roads.gd")
const Models := preload("res://scripts/models.gd")
const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const ROAD_SHADER: Shader = preload("res://shaders/road.gdshader")
const OBJECT_SHADER: Shader = preload("res://shaders/object.gdshader")
const TREE_SHADER: Shader = preload("res://shaders/tree.gdshader")
const BSHADOW_SHADER: Shader = preload("res://shaders/shadow_bld.gdshader")
const SURF := preload("res://textures/surfaces.webp")
const CROWNS := preload("res://textures/crowns.webp")
const BUILDING_SHADER: Shader = preload("res://shaders/building.gdshader")

const CK := 24
const LOAD_R := 2
const WIN := 160                    # okno terenu wysylane do GPU (kafle); = G_WIN w shaders/common.gdshaderinc
const SPEED_BY_CLASS := [1.0, 1.0, 1.0, 1.0, 0.86, 0.94, 0.74, 1.0, 1.0, 1.0, 1.0, 0.9, 1.0, 1.0, 1.0, 1.0]
const SOLID := [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0]

var w := 0
var h := 0
var pk := PackedByteArray()
var cov := PackedByteArray()
var meta := {}
var roads
var places: Array = []              # [nazwa, Vector2]
var labels: Array = []
var stops: Array = []               # przystanki (Vector2)

var ground: MeshInstance3D
var ground_mat: ShaderMaterial
var road_mat: ShaderMaterial
var building_mat: ShaderMaterial
var obj_mat: ShaderMaterial
var car_mat: ShaderMaterial
var tree_mat: ShaderMaterial
var tshadow_mat: ShaderMaterial
var bshadow_mat: ShaderMaterial
var lamp_pos := {}
var night := 0.0

var _tree_mesh: ArrayMesh
var _tshadow_mesh: ArrayMesh
var _lamp_mesh: ArrayMesh
var _lamps := {}
var _trees := {}
var _cross := {}
var _bld_index := {}
var _tile_poly := {}                # Vector2i(chunk) -> {id kafla: [wielokaty]}
var _chunks := {}
var _pending: Array[Vector2i] = []
var _win_o := Vector2i(-9999, -9999)
var _win_tex: ImageTexture
var _cov_tex: ImageTexture


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/region.json"))
	w = int(meta["size"])
	h = w
	var n := w * h
	var raw := FileAccess.get_file_as_bytes("res://data/region.bin").decompress(n * 2, FileAccess.COMPRESSION_GZIP)
	pk = raw.slice(0, n)
	cov = raw.slice(n, n * 2)
	roads = RoadsScript.new()
	roads.load_data()
	for p in meta["places"]:
		places.append([p[0], Vector2(p[1], p[2])])
	for p in meta["labels"]:
		labels.append([p[0], Vector2(p[1], p[2])])
	_index(meta["lamps"], _lamps)
	_index(meta["trees"], _trees)
	_index(meta["cross"], _cross)
	var st: Array = meta["stops"]
	for i in range(0, st.size(), 2):
		stops.append(Vector2(st[i], st[i + 1]))
	_load_buildings()

	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND_SHADER
	road_mat = ShaderMaterial.new()
	road_mat.shader = ROAD_SHADER
	building_mat = ShaderMaterial.new()
	building_mat.shader = BUILDING_SHADER
	obj_mat = ShaderMaterial.new()
	obj_mat.shader = OBJECT_SHADER
	car_mat = ShaderMaterial.new()
	car_mat.shader = OBJECT_SHADER
	car_mat.set_shader_parameter("gloss", 1.0)
	tree_mat = ShaderMaterial.new()
	tree_mat.shader = TREE_SHADER
	tree_mat.set_shader_parameter("crowns", CROWNS)
	tree_mat.render_priority = 1
	tshadow_mat = ShaderMaterial.new()
	tshadow_mat.shader = TREE_SHADER
	tshadow_mat.set_shader_parameter("crowns", CROWNS)
	tshadow_mat.set_shader_parameter("shadow", true)
	tshadow_mat.render_priority = -1
	bshadow_mat = ShaderMaterial.new()
	bshadow_mat.shader = BSHADOW_SHADER
	bshadow_mat.render_priority = -2
	for m in [ground_mat, road_mat, building_mat]:
		m.set_shader_parameter("surf", SURF)
	_tree_mesh = Models.tree()
	_tshadow_mesh = Models.tree_shadow()
	_lamp_mesh = Models.lamp()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 90)
	plane.material = ground_mat
	ground = MeshInstance3D.new()
	ground.mesh = plane
	add_child(ground)


func _index(arr: Array, d: Dictionary) -> void:
	for i in range(0, arr.size(), 2):
		var p := Vector2(arr[i], arr[i + 1])
		var key := Vector2i(floori(p.x / CK), floori(p.y / CK))
		if not d.has(key):
			d[key] = []
		d[key].append(p)


func _load_buildings() -> void:
	var arr: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
	for b in arr:
		var p: Array = b["p"]
		var cx := 0.0
		var cz := 0.0
		var k := p.size() / 2
		for i in k:
			cx += p[i * 2]
			cz += p[i * 2 + 1]
		var key := Vector2i(floori(cx / k / CK), floori(cz / k / CK))
		if not _bld_index.has(key):
			_bld_index[key] = []
		_bld_index[key].append(b)


func building_count() -> int:
	var t := 0
	for k in _bld_index:
		t += _bld_index[k].size()
	return t


func set_night(v: float) -> void:
	night = v
	RenderingServer.global_shader_parameter_set("g_night", v)


# --- zapytania o kafle ---
func _v(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= w or j >= h:
		return 0xDD
	return pk[j * w + i]


func is_solid_tile(i: int, j: int) -> bool:
	return SOLID[_v(i, j) >> 4] == 1


## Czy punkt jest w scianie lub wodzie. Budynki sprawdzane dokladnie po obrysie z mapy.
func is_solid_at(p: Vector2) -> bool:
	var i := floori(p.x)
	var j := floori(p.y)
	if i < 0 or j < 0 or i >= w or j >= h:
		return true
	var id := j * w + i
	var c: int = pk[id] >> 4
	if c == 7 or c == 13:
		return true
	if cov[id] == 0:
		return c == 12
	var key := Vector2i(floori(float(i) / CK), floori(float(j) / CK))
	if not _tile_poly.has(key):
		return c == 12
	for poly in (_tile_poly[key] as Dictionary).get(id, []):
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


func blocked(p: Vector2, r: float) -> bool:
	return (is_solid_at(p + Vector2(-r, -r)) or is_solid_at(p + Vector2(r, -r))
		or is_solid_at(p + Vector2(-r, r)) or is_solid_at(p + Vector2(r, r)))


func speed_at(p: Vector2) -> float:
	return SPEED_BY_CLASS[class_at(p)]


func class_at(p: Vector2) -> int:
	return _v(floori(p.x), floori(p.y)) >> 4


func under_at(p: Vector2) -> int:
	return _v(floori(p.x), floori(p.y)) & 15


func is_road_tile(i: int, j: int) -> bool:
	var c := _v(i, j) >> 4
	return c >= 8 and c <= 10


func is_road_at(p: Vector2) -> bool:
	return is_road_tile(floori(p.x), floori(p.y))


func los(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.33))
	for k in range(1, n):
		var q := a.lerp(b, float(k) / n)
		if class_at(q) != 7 and is_solid_at(q):
			return false
	return true


func find_start(tile: Vector2i) -> Vector2:
	for r in 30:
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) != r:
					continue
				var i := tile.x + di
				var j := tile.y + dj
				if not (is_solid_tile(i, j) or is_solid_tile(i + 1, j) or is_solid_tile(i, j + 1)
						or is_solid_tile(i - 1, j) or is_solid_tile(i, j - 1)):
					return Vector2(i + 0.5, j + 0.5)
	return Vector2(tile.x + 0.5, tile.y + 0.5)


## Wolny punkt przy najblizszej drodze (chodnik/pobocze): dla tablic, celow zlecen, garazy.
func roadside(p: Vector2, off := 0.7, side := 1.0) -> Vector2:
	var r: Dictionary = roads.nearest(p, 320.0)
	if r.is_empty():
		return find_start(Vector2i(p))
	var d: Vector2 = r["dir"]
	var n := Vector2(-d.y, d.x) * side
	var hw: float = roads.width(r["way"]) * 0.5
	for k in 40:
		for s in [1.0, -1.0]:
			for m in [1.0, -1.0]:
				var q: Vector2 = r["p"] + n * s * (hw + off) + d * (k * 0.8) * m
				if not is_solid_tile(floori(q.x), floori(q.y)) and cov[floori(q.y) * w + floori(q.x)] < 40:
					return q
	return r["p"]


func on_road(p: Vector2) -> Vector2:
	var r: Dictionary = roads.nearest(p, 320.0)
	return r["p"] if not r.is_empty() else p


func place_pos(nm: String) -> Vector2:
	for p in places:
		if p[0] == nm:
			return p[1]
	for p in labels:
		if p[0] == nm:
			return p[1]
	return Vector2(w, h) * 0.5


## Najblizsza miejscowosc: [nazwa, odleglosc].
func nearest_place(p: Vector2) -> Array:
	var best := ["", 1e9]
	for q in places:
		var d: float = p.distance_to(q[1])
		if d < best[1]:
			best = [q[0], d]
	return best


# --- okno terenu ---
func _update_window(c: Vector2) -> void:
	var cc := Vector2i(floori(c.x), floori(c.y))
	var o := cc - Vector2i(WIN / 2, WIN / 2)
	if absi(o.x - _win_o.x) < 14 and absi(o.y - _win_o.y) < 14:
		return
	_win_o = o
	var a := PackedByteArray()
	var b := PackedByteArray()
	var void_row := PackedByteArray()
	void_row.resize(WIN)
	void_row.fill(0xDD)
	var zero_row := PackedByteArray()
	zero_row.resize(WIN)
	for j in WIN:
		var gj := o.y + j
		if gj < 0 or gj >= h or o.x < 0 or o.x + WIN > w:
			a.append_array(void_row)
			b.append_array(zero_row)
			continue
		var s := gj * w + o.x
		a.append_array(pk.slice(s, s + WIN))
		b.append_array(cov.slice(s, s + WIN))
	var ia := Image.create_from_data(WIN, WIN, false, Image.FORMAT_R8, a)
	var ib := Image.create_from_data(WIN, WIN, false, Image.FORMAT_R8, b)
	if _win_tex == null:
		_win_tex = ImageTexture.create_from_image(ia)
		_cov_tex = ImageTexture.create_from_image(ib)
	else:
		_win_tex.update(ia)
		_cov_tex.update(ib)
	for m in [ground_mat, road_mat]:
		m.set_shader_parameter("gridtex", _win_tex)
		m.set_shader_parameter("covtex", _cov_tex)
		m.set_shader_parameter("win_o", Vector2(o))


# --- strumieniowanie ---
func update_chunks(center: Vector2, budget_ms := 6.0) -> void:
	_update_window(center)
	var cc := Vector2i(floori(center.x / CK), floori(center.y / CK))
	ground.position = Vector3(center.x, 0.0, center.y)
	for dj in range(-LOAD_R, LOAD_R + 1):
		for di in range(-LOAD_R, LOAD_R + 1):
			var key := Vector2i(cc.x + di, cc.y + dj)
			if not _chunks.has(key) and not _pending.has(key) and key.x >= 0 and key.y >= 0 and key.x * CK < w and key.y * CK < h:
				_pending.append(key)
	if not _pending.is_empty():
		_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (a - cc).length_squared() < (b - cc).length_squared())
		var t0 := Time.get_ticks_usec()
		while _pending.size() > 0 and (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms:
			var key: Vector2i = _pending.pop_front()
			if absi(key.x - cc.x) > LOAD_R or absi(key.y - cc.y) > LOAD_R:
				continue
			_build_chunk(key)
	for key in _chunks.keys():
		if absi(key.x - cc.x) > LOAD_R + 1 or absi(key.y - cc.y) > LOAD_R + 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
			_tile_poly.erase(key)
			lamp_pos.erase(key)


func build_all_near(center: Vector2) -> void:
	update_chunks(center, 100000.0)


func _hash(i: int, j: int) -> int:
	var x: int = (i * 73856093) ^ (j * 19349663)
	return (x ^ (x >> 13)) & 0x7fffffff


func _build_chunk(key: Vector2i) -> void:
	var ox := float(key.x * CK)
	var oz := float(key.y * CK)
	var root := Node3D.new()
	root.position = Vector3(ox, 0.0, oz)
	add_child(root)
	# kolizje: wielokaty budynkow (takze z sasiednich chunkow) w rozbiciu na kafle tego chunka
	var tp := {}
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for b in _bld_index.get(Vector2i(key.x + di, key.y + dj), []):
				var fl: Array = b["p"]
				var poly := PackedVector2Array()
				var r := Rect2(fl[0], fl[1], 0, 0)
				for i in range(0, fl.size(), 2):
					var q := Vector2(fl[i], fl[i + 1])
					poly.append(q)
					r = r.expand(q)
				var x0 := maxi(floori(r.position.x), key.x * CK)
				var x1 := mini(floori(r.end.x), key.x * CK + CK - 1)
				var y0 := maxi(floori(r.position.y), key.y * CK)
				var y1 := mini(floori(r.end.y), key.y * CK + CK - 1)
				for gj in range(y0, y1 + 1):
					for gi in range(x0, x1 + 1):
						var id := gj * w + gi
						if not tp.has(id):
							tp[id] = []
						tp[id].append(poly)
	_tile_poly[key] = tp
	if _bld_index.has(key):
		var mi := MeshInstance3D.new()
		mi.mesh = BuildingBuilder.build_chunk(_bld_index[key], ox, oz)
		mi.material_override = building_mat
		mi.custom_aabb = AABB(Vector3(-12, 0, -12), Vector3(CK + 24, 14, CK + 24))
		root.add_child(mi)
		var si := MeshInstance3D.new()
		si.mesh = BuildingBuilder.build_shadows(_bld_index[key], ox, oz)
		si.material_override = bshadow_mat
		si.custom_aabb = AABB(Vector3(-12, 0, -12), Vector3(CK + 24, 1, CK + 24))
		root.add_child(si)
	var mb := MeshBuilder.new()
	roads.build_mesh(mb, key, self)
	for p in _cross.get(key, []):
		roads.zebra(mb, p, Vector2(ox, oz))
	if mb.vertex_count() > 0:
		var ri := MeshInstance3D.new()
		ri.mesh = mb.to_mesh()
		ri.material_override = road_mat
		ri.custom_aabb = AABB(Vector3(-10, -0.1, -10), Vector3(CK + 20, 0.4, CK + 20))
		root.add_child(ri)
	_build_props(key, root)
	_chunks[key] = root


func _build_props(key: Vector2i, root: Node3D) -> void:
	var ox := key.x * CK
	var oz := key.y * CK
	var trees := [[], []]
	var lamps := PackedVector2Array(_lamps.get(key, []))
	for p in _trees.get(key, []):
		if class_at(p) != 12:
			var hv := _hash(int(p.x * 10.0), int(p.y * 10.0))
			trees[0].append([p - Vector2(ox, oz), 1.15 + float(hv & 15) / 22.0, hv])
	for j in CK:
		for i in CK:
			var gi := ox + i
			var gj := oz + j
			var v := _v(gi, gj)
			var c := v >> 4
			if (c != 6 and c != 5 and c != 11) or cov[gj * w + gi] > 0:
				continue
			var hv := _hash(gi, gj)
			var dens := 0.30 if c == 6 else 0.035 if c == 5 else 0.10
			if float(hv & 1023) / 1023.0 < dens:
				var fx := float((hv >> 10) & 255) / 255.0
				var fz := float((hv >> 18) & 255) / 255.0
				var kind := 1 if (c == 6 and (hv >> 5) % 5 < 3) else 0
				trees[kind].append([Vector2(i + fx, j + fz), (1.25 if c == 6 else 1.05) + float((hv >> 3) & 15) / 20.0, hv >> 2])
	# aleje przydrozne (typowe dla Mazowsza) i latarnie wzdluz ulic, gdzie OSM ich nie podaje
	for s in roads.pieces.get(key, []):
		var way: Dictionary = roads.ways[s[2]]
		var k: int = way["k"]
		if k > 5:
			continue
		var a: Vector2 = s[0]
		var d: Vector2 = (s[1] - a)
		var l := d.length()
		d /= maxf(l, 0.001)
		var n := Vector2(-d.y, d.x)
		var t := -fposmod(s[5], 6.0)
		while t < l:
			if t >= 0.0:
				var idx := int(round((s[5] + t) / 6.0))
				var side := 1.0 if idx % 2 == 0 else -1.0
				var q: Vector2 = a + d * t + n * side * (way["w"] * 0.5 + 0.30)
				var u := under_at(q)
				if class_at(q) != 12 and u != 7:
					if (u == 1 or u == 2 or u == 3) or _near_building(q):
						if idx % 2 == 0 and not _has_lamp_near(lamps, q):
							lamps.append(q)
					elif u == 4 or u == 5:
						var hv2 := _hash(idx, int(s[2]))
						if hv2 % 100 < (55 if k <= 2 else 22):
							trees[0].append([q + n * side * 0.9 - Vector2(ox, oz), 1.3 + float(hv2 & 15) / 24.0, hv2])
			t += 6.0
	var cnt: int = trees[0].size() + trees[1].size()
	if cnt > 0:
		var mm := _tree_mm(_tree_mesh, cnt)
		var ms := _tree_mm(_tshadow_mesh, cnt)
		var k := 0
		for kind in 2:
			for t in trees[kind]:
				var p: Vector2 = t[0]
				var hv: int = t[2]
				# korony maja swiatlo z polnocnego zachodu, wiec tylko lekki obrot i odbicie wzgledem osi swiatla
				var b := Basis(Vector3.UP, (float(hv & 63) / 63.0 - 0.5) * 0.9)
				if hv & 64:
					b = b * Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
				b = b * Basis.from_scale(Vector3(t[1], t[1] * 1.15, t[1]))
				var tr := Transform3D(b, Vector3(p.x, 0.0, p.y))
				var v := 0.84 + float((hv >> 7) & 31) / 31.0 * 0.34
				var idx: int = (hv >> 12) % 4 if kind == 0 else 4 + (hv >> 12) % 4
				var col := Color(v * (0.96 + float((hv >> 4) & 7) * 0.02), v, v * 0.95, idx / 8.0)
				mm.set_instance_transform(k, tr)
				mm.set_instance_color(k, col)
				ms.set_instance_transform(k, tr)
				ms.set_instance_color(k, col)
				k += 1
		_mmi(root, ms, tshadow_mat)
		_mmi(root, mm, tree_mat)
	if lamps.size() > 0:
		var lm := MultiMesh.new()
		lm.transform_format = MultiMesh.TRANSFORM_3D
		lm.mesh = _lamp_mesh
		lm.instance_count = lamps.size()
		for k in lamps.size():
			var lp: Vector2 = lamps[k]
			var r: Dictionary = roads.nearest(lp, 6.0)
			var towards := Vector2(0, -1)
			if not r.is_empty() and r["d"] > 0.05:
				towards = (r["p"] - lp).normalized()
			lm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, atan2(-towards.x, -towards.y)), Vector3(lp.x - ox, 0.0, lp.y - oz)))
		_mmi(root, lm, obj_mat)
	lamp_pos[key] = lamps


func _tree_mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _mmi(root: Node3D, mm: MultiMesh, mat: Material) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(CK + 6, 4, CK + 6))
	root.add_child(mmi)


func _near_building(p: Vector2) -> bool:
	for o in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5), Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
		if class_at(p + o) == 12:
			return true
	return false


func _has_lamp_near(lamps: PackedVector2Array, p: Vector2) -> bool:
	for q in lamps:
		if q.distance_squared_to(p) < 30.0:
			return true
	return false


func nearest_lamps(p: Vector2, n: int) -> Array:
	var all := []
	for key in lamp_pos:
		for lp in lamp_pos[key]:
			var d: float = lp.distance_squared_to(p)
			if d < 1500.0:
				all.append([d, lp])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for q in all:                       # bez skupisk: gesto stojace lampy przeswietlaly plac
		var ok := true
		for o in out:
			if o.distance_squared_to(q[1]) < 11.0:
				ok = false
				break
		if ok:
			out.append(q[1])
			if out.size() >= n:
				break
	return out


func chunk_count() -> int:
	return _chunks.size()
