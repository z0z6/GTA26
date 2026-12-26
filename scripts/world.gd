extends Node3D
## Swiat gry: jeden z 8 obszarow (data/regions/<id>.bin) w skali 1 kafel = 4,32 m. Zmiana obszaru: set_region(id).
## Os X = wschod, Z = poludnie, Y = gora. Teren czytany jest blokami 256 x 256 kafli, a budynki, drogi,
## drzewa i latarnie strumieniowane chunkami 32 x 32. Format pliku opisuje write_region w tools/build_world.py.
##
## Kafel: klasa << 4 | podloze, osobno pokrycie budynkami 0..255.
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
const HALO_SHADER: Shader = preload("res://shaders/lamp_halo.gdshader")
const SIGN_FONT: Font = preload("res://fonts/Anton-Regular.ttf")
const BUILDING_SHADER: Shader = preload("res://shaders/building.gdshader")

const OLD_SHADOWS := 4               # warstwa dawnych cieni (wielokaty i plamy): widoczna tylko, gdy mapa slonca jest wylaczona
const CK := 32
const BLK := 256
const COV := 65536                  # przesuniecie warstwy pokrycia w bloku
const LOAD_D := 42.0                # chunk wczytuje sie, gdy jest blizej niz tyle kafli od kamery
const DROP_D := 62.0
const MAX_BLK := 36
const WIN := 160                    # okno terenu wysylane do GPU (kafle); = G_WIN w shaders/common.gdshaderinc
const SPEED_BY_CLASS := [1.0, 1.0, 1.0, 1.0, 0.86, 0.94, 0.74, 1.0, 1.0, 1.0, 1.0, 0.9, 1.0, 1.0, 1.0, 1.0]
const SOLID := [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0]

var w := 0
var h := 0
var region := ""
var center := Vector2.ZERO
var meta := {}
var roads
var places: Array = []              # [nazwa, Vector2, rodzaj (city/town/village/hamlet), id gminy]
var labels: Array = []
var stops: Array = []               # przystanki (Vector2)
var poi := {}                       # rodzaj -> [[Vector2, promien, (dlugosc, szerokosc, kat boiska)], ...]
var gminas: Array = [""]            # id -> [nazwa, powiat]
var station := Vector2.ZERO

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
var _halo_mesh: Mesh
var _halo_mat: ShaderMaterial
var _bw := 0
var _bh := 0
var _body := PackedByteArray()
var _blk_idx := PackedInt32Array()
var _blk: Array = []                # surowe bloki albo null
var _blk_used := {}                 # id bloku -> numer uzycia
var _blk_off := {}                  # id bloku -> przesuniecia budynkow 64 chunkow i rekwizytow
var _tick := 0
var _void := PackedByteArray()
var _gm := PackedByteArray()
var _gw := 1
var _bld := {}                      # chunk -> budynki (slowniki)
var _dyn := {}                      # przeszkody dodane w grze (kramy, scena): id kafla -> [wielokaty]
var _sign_mesh: ArrayMesh
var _tile_poly := {}                # Vector2i(chunk) -> {id kafla: [wielokaty]}
var _chunks := {}
var _pending: Array[Vector2i] = []
var _win_o := Vector2i(-9999, -9999)
var _win_tex: ImageTexture
var mini_mat := ShaderMaterial.new()   # minimapa w HUD
var _cov_tex: ImageTexture


func setup(id := "makow") -> void:
	mini_mat.shader = preload("res://shaders/minimap.gdshader")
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
	car_mat.set_shader_parameter("odbicia", preload("res://textures/odbicia.webp"))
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
	building_mat.set_shader_parameter("roofn", preload("res://textures/dachy_n.webp"))
	_tree_mesh = Models.tree()
	_tshadow_mesh = Models.tree_shadow()
	_lamp_mesh = Models.lamp()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 90)
	plane.material = ground_mat
	ground = MeshInstance3D.new()
	ground.mesh = plane
	add_child(ground)
	var hq := PlaneMesh.new()
	hq.size = Vector2(1, 1)
	_halo_mesh = hq
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = HALO_SHADER
	_halo_mat.render_priority = 3
	_void.resize(COV * 2 + 128 + 6)
	for i in COV:
		_void[i] = 0xDD
	set_region(id)


## Zawartosc sekcji pliku obszaru (zlib).
func _sec(nm: String) -> PackedByteArray:
	var q: Array = meta["sec"][nm]
	if int(q[2]) == 0:
		return PackedByteArray()
	return _body.slice(int(q[0]), int(q[0]) + int(q[1])).decompress(int(q[2]), FileAccess.COMPRESSION_DEFLATE)


func set_region(id: String) -> void:
	for key in _chunks:
		_chunks[key].queue_free()
	for d in [_chunks, _tile_poly, lamp_pos, _blk_used, _blk_off, _bld, _dyn, poi]:
		d.clear()
	for a in [_pending, places, labels, stops]:
		a.clear()
	_win_o = Vector2i(-9999, -9999)
	region = id
	var f := FileAccess.open("res://data/regions/%s.bin" % id, FileAccess.READ)
	f.seek(4)
	var n := f.get_32()
	meta = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	_body = f.get_buffer(f.get_length() - f.get_position())
	f.close()
	w = int(meta["w"])
	h = int(meta["h"])
	_bw = w / BLK
	_bh = h / BLK
	_blk = []
	_blk.resize(_bw * _bh)
	_blk_idx = _sec("blk").to_int32_array()
	_gm = _sec("gm")
	_gw = w / 16
	center = Vector2(meta["center"][0], meta["center"][1])
	station = Vector2(meta["station"][0], meta["station"][1])
	gminas = meta["gminas"]
	for p in meta["places"]:
		places.append([p[0], Vector2(p[1], p[2]), p[3], int(p[4])])
	for p in meta["labels"]:
		labels.append([p[0], Vector2(p[1], p[2])])
	for p in meta["stops"]:
		stops.append(Vector2(p[0], p[1]))
	for p in meta["poi"]:
		if not poi.has(p[0]):
			poi[p[0]] = []
		poi[p[0]].append([Vector2(p[1], p[2])] + p.slice(3))
	poi["square"] = [[place_pos("Rynek"), 5.0]]
	if id == "makow":                                       # Stadion Miejski: w OSM caly obiekt sportowy, bez osobnego obrysu boiska
		poi["pitch"].append([Vector2(3906.6, 7239.4), 22.0, 14.0, -0.715])
	for k in poi:
		poi[k].sort_custom(func(a, b): return a[0].distance_squared_to(center) < b[0].distance_squared_to(center))
	roads = RoadsScript.new()
	roads.load_data(self)


var _op_mesh := {}


func op_mesh(k: String) -> ArrayMesh:
	if not _op_mesh.has(k):
		_op_mesh[k] = Models.op(k)
	return _op_mesh[k]


## Teren zabudowany: osiedle pod jezdnia albo srodek wsi.
func built_up(p: Vector2) -> bool:
	return under_at(p) <= 3 or nearest_place(p)[1] < 45.0


## Ograniczenie predkosci w km/h: z mapy, a gdy jej brak, wedlug zasad ogolnych.
func limit_at(p: Vector2, way := -1) -> int:
	if way < 0:
		var r: Dictionary = roads.nearest(p, 3.0)
		if r.is_empty():
			return 50
		way = r["way"]
	var v: int = roads.maxspeed(way)
	if v > 0:
		return v
	if roads.kind(way) == 5:
		return 20
	return 50 if built_up(p) else 90


## Najblizszy srodka punkt danego rodzaju albo Vector2.INF.
func poi_pos(kind: String) -> Vector2:
	return poi[kind][0][0] if poi.has(kind) else Vector2.INF


func building_count() -> int:
	return int(meta["nb"])


func gmina_at(p: Vector2) -> int:
	var i := floori(p.x / 16.0)
	var j := floori(p.y / 16.0)
	return _gm[j * _gw + i] if i >= 0 and j >= 0 and i < _gw and j < h / 16 else 0


## Blok terenu z pamieci albo z pliku. Najdawniej uzywane bloki sa zwalniane.
func _block(id: int) -> PackedByteArray:
	var b: Variant = _blk[id]
	if b != null:
		return b
	var raw: PackedByteArray
	var o := _blk_idx[id * 3]
	var z := _blk_idx[id * 3 + 1]
	if z == 0:
		raw = _void
	else:
		raw = _body.slice(o, o + z).decompress(_blk_idx[id * 3 + 2], FileAccess.COMPRESSION_DEFLATE)
	if _blk_used.size() >= MAX_BLK:
		var old := -1
		var ot := 1 << 60
		for k in _blk_used:
			if _blk_used[k] < ot:
				ot = _blk_used[k]
				old = k
		_blk[old] = null
		_blk_used.erase(old)
		_blk_off.erase(old)
	_blk[id] = raw
	_tick += 1
	_blk_used[id] = _tick
	return raw


## Poczatki danych budynkow kolejnych 64 chunkow bloku i (na koncu) rekwizytow.
func _offsets(id: int) -> PackedInt32Array:
	if _blk_off.has(id):
		return _blk_off[id]
	var b := _block(id)
	var out := PackedInt32Array()
	var p := COV * 2 + 128
	for c in 64:
		out.append(p)
		for i in b.decode_u16(COV * 2 + c * 2):
			p += 14 if b[p + 1] & 32 else 4 + b[p] * 4
	out.append(p)
	_blk_off[id] = out
	return out


## Budynki chunka jako slowniki {p, t, r, n, w, c, q}.
func buildings(key: Vector2i) -> Array:
	if _bld.has(key):
		return _bld[key]
	var out := []
	if key.x < 0 or key.y < 0 or key.x * CK >= w or key.y * CK >= h:
		return out
	var id := (key.y >> 3) * _bw + (key.x >> 3)
	var ci := (key.y & 7) * 8 + (key.x & 7)
	var p := _offsets(id)[ci]
	var b := _block(id)
	var ox := float((key.x >> 3) * BLK)
	var oy := float((key.y >> 3) * BLK)
	for i in b.decode_u16(COV * 2 + ci * 2):
		var n := b[p]
		var t := b[p + 1]
		var d := {"t": t & 7, "r": (t >> 3) & 3, "n": b[p + 2], "w": b[p + 3] & 15, "c": b[p + 3] >> 4}
		p += 4
		var fl := []
		if t & 32:
			var cx := ox + b.decode_s16(p) * 0.01
			var cy := oy + b.decode_s16(p + 2) * 0.01
			var hw := b.decode_u16(p + 4) * 0.01
			var hh := b.decode_u16(p + 6) * 0.01
			var a := b.decode_s16(p + 8) * 0.0001
			d["q"] = [cx, cy, hw, hh, a]
			var u := Vector2(cos(a), sin(a))
			for sg in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q: Vector2 = u * sg.x * hw + u.orthogonal() * -sg.y * hh
				fl.append(cx + q.x)
				fl.append(cy + q.y)
			p += 10
		else:
			for k in n:
				fl.append(ox + b.decode_s16(p) * 0.01)
				fl.append(oy + b.decode_s16(p + 2) * 0.01)
				p += 4
		d["p"] = fl
		out.append(d)
	_bld[key] = out
	return out


## Latarnie (0), drzewa (1) i przejscia (2) z OSM w danym chunku.
func _osm_props(key: Vector2i) -> Array:
	var id := (key.y >> 3) * _bw + (key.x >> 3)
	var p := _offsets(id)[64]
	var b := _block(id)
	var o := Vector2((key.x >> 3) * BLK, (key.y >> 3) * BLK)
	var r := Rect2(Vector2(key * CK), Vector2(CK, CK))
	var out := [[], [], []]
	for k in 3:
		var n := b.decode_u16(p)
		p += 2
		for i in n:
			var q := o + Vector2(b.decode_s16(p), b.decode_s16(p + 2)) * 0.01
			p += 4
			if r.has_point(q):
				out[k].append(q)
	return out


## Przeszkoda dodana w grze (kram, scena): prostokat o srodku c, polowach h2 i kacie a.
func add_block(c: Vector2, h2: Vector2, a: float) -> void:
	var u := Vector2(cos(a), sin(a))
	var v := Vector2(-u.y, u.x)
	var poly := PackedVector2Array([c - u * h2.x - v * h2.y, c + u * h2.x - v * h2.y, c + u * h2.x + v * h2.y, c - u * h2.x + v * h2.y])
	var r := Rect2(c, Vector2.ZERO)
	for q in poly:
		r = r.expand(q)
	for j in range(floori(r.position.y), floori(r.end.y) + 1):
		for i in range(floori(r.position.x), floori(r.end.x) + 1):
			var id := j * w + i
			if not _dyn.has(id):
				_dyn[id] = []
			_dyn[id].append(poly)


func clear_blocks() -> void:
	_dyn.clear()


func set_night(v: float) -> void:
	night = v
	RenderingServer.global_shader_parameter_set("g_night", v)


# --- zapytania o kafle ---
func _v(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= w or j >= h:
		return 0xDD
	var id := (j >> 8) * _bw + (i >> 8)
	var b: Variant = _blk[id]
	return (b if b != null else _block(id))[((j & 255) << 8) | (i & 255)]


func cov_at(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= w or j >= h:
		return 0
	return _block((j >> 8) * _bw + (i >> 8))[COV + (((j & 255) << 8) | (i & 255))]


func is_solid_tile(i: int, j: int) -> bool:
	return SOLID[_v(i, j) >> 4] == 1


## Czy punkt jest w scianie lub wodzie. Budynki sprawdzane dokladnie po obrysie z mapy.
func is_solid_at(p: Vector2) -> bool:
	var i := floori(p.x)
	var j := floori(p.y)
	if i < 0 or j < 0 or i >= w or j >= h:
		return true
	var id := j * w + i
	var b := _block((j >> 8) * _bw + (i >> 8))
	var o := ((j & 255) << 8) | (i & 255)
	var c := b[o] >> 4
	if c == 7 or c == 13:
		return true
	if not _dyn.is_empty() and _dyn.has(id):
		for poly in _dyn[id]:
			if Geometry2D.is_point_in_polygon(p, poly):
				return true
	if b[COV + o] == 0:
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
				if not is_solid_tile(floori(q.x), floori(q.y)) and cov_at(floori(q.x), floori(q.y)) < 40:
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
	return center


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
	for j in WIN:
		var gj := o.y + j
		var i := o.x
		while i < o.x + WIN:
			var n := mini(BLK - posmod(i, BLK), o.x + WIN - i)
			var out := gj < 0 or gj >= h or i < 0 or i >= w
			var bl := _void if out else _block((gj >> 8) * _bw + (i >> 8))
			var s := 0 if out else ((gj & 255) << 8) | (i & 255)
			a.append_array(bl.slice(s, s + n))
			b.append_array(bl.slice(COV + s, COV + s + n))
			i += n
	var ia := Image.create_from_data(WIN, WIN, false, Image.FORMAT_R8, a)
	var ib := Image.create_from_data(WIN, WIN, false, Image.FORMAT_R8, b)
	if _win_tex == null:
		_win_tex = ImageTexture.create_from_image(ia)
		_cov_tex = ImageTexture.create_from_image(ib)
	else:
		_win_tex.update(ia)
		_cov_tex.update(ib)
	for m in [ground_mat, road_mat, mini_mat]:
		m.set_shader_parameter("gridtex", _win_tex)
		m.set_shader_parameter("covtex", _cov_tex)
		m.set_shader_parameter("win_o", Vector2(o))


# --- strumieniowanie ---
func _chunk_dist(key: Vector2i, c: Vector2) -> float:
	var a := Vector2(key * CK)
	return c.distance_to(c.clamp(a, a + Vector2(CK, CK)))


func update_chunks(c: Vector2, budget_ms := 6.0) -> void:
	_update_window(c)
	var cc := Vector2i(floori(c.x / CK), floori(c.y / CK))
	ground.position = Vector3(c.x, 0.0, c.y)
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var key := Vector2i(cc.x + di, cc.y + dj)
			if key.x >= 0 and key.y >= 0 and key.x * CK < w and key.y * CK < h and not _chunks.has(key) and _chunk_dist(key, c) < LOAD_D and not _pending.has(key):
				_pending.append(key)
	if not _pending.is_empty():
		_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return _chunk_dist(a, c) < _chunk_dist(b, c))
		var t0 := Time.get_ticks_usec()
		while _pending.size() > 0 and (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms:
			var key: Vector2i = _pending.pop_front()
			if _chunk_dist(key, c) < LOAD_D:
				_build_chunk(key)
	for key in _chunks.keys():
		if _chunk_dist(key, c) > DROP_D:
			_chunks[key].queue_free()
			for d in [_chunks, _tile_poly, lamp_pos, _bld]:
				d.erase(key)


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
			for b in buildings(Vector2i(key.x + di, key.y + dj)):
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
	var bl := buildings(key)
	if not bl.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = BuildingBuilder.build_chunk(bl, ox, oz)
		mi.material_override = building_mat
		mi.custom_aabb = AABB(Vector3(-12, 0, -12), Vector3(CK + 24, 14, CK + 24))
		root.add_child(mi)
		var si := MeshInstance3D.new()
		si.mesh = BuildingBuilder.build_shadows(bl, ox, oz)
		si.material_override = bshadow_mat
		si.layers = OLD_SHADOWS
		si.custom_aabb = AABB(Vector3(-12, 0, -12), Vector3(CK + 24, 1, CK + 24))
		root.add_child(si)
	var mb := MeshBuilder.new()
	roads.build_mesh(mb, key, self)
	var osm := _osm_props(key)
	for p in osm[2]:
		roads.zebra(mb, p, Vector2(ox, oz))
	if mb.vertex_count() > 0:
		var ri := MeshInstance3D.new()
		ri.mesh = mb.to_mesh()
		ri.material_override = road_mat
		ri.custom_aabb = AABB(Vector3(-10, -0.1, -10), Vector3(CK + 20, 0.4, CK + 20))
		root.add_child(ri)
	_build_props(key, root, osm)
	_chunks[key] = root


func _build_props(key: Vector2i, root: Node3D, osm: Array) -> void:
	var ox := key.x * CK
	var oz := key.y * CK
	var trees := [[], []]
	var lamps := PackedVector2Array(osm[0])
	for p in osm[1]:
		if class_at(p) != 12 and not on_pitch(p):
			var hv := _hash(int(p.x * 10.0), int(p.y * 10.0))
			trees[0].append([p - Vector2(ox, oz), 1.15 + float(hv & 15) / 22.0, hv])
	var blk := _block((oz >> 8) * _bw + (ox >> 8))
	for j in CK:
		for i in CK:
			var gi := ox + i
			var gj := oz + j
			var at := ((gj & 255) << 8) | (gi & 255)
			var c := blk[at] >> 4
			if (c != 6 and c != 5 and c != 11) or blk[COV + at] > 0:
				continue
			var hv := _hash(gi, gj)
			var dens := 0.30 if c == 6 else 0.035 if c == 5 else 0.10
			if float(hv & 1023) / 1023.0 < dens and not on_pitch(Vector2(gi, gj)):
				var fx := float((hv >> 10) & 255) / 255.0
				var fz := float((hv >> 18) & 255) / 255.0
				var kind := 1 if (c == 6 and (hv >> 5) % 5 < 3) else 0
				trees[kind].append([Vector2(i + fx, j + fz), (1.25 if c == 6 else 1.05) + float((hv >> 3) & 15) / 20.0, hv >> 2])
	# aleje przydrozne (typowe dla Mazowsza), latarnie co ok. 35 m wzdluz ulic w zabudowie i tablice na granicach gmin
	for si in range(roads.chunk_a(key), roads.chunk_b(key)):
		var wi: int = roads.pi[si * 3]
		var k: int = roads.wk[wi]
		if k > 5 and k != 8:
			continue
		var a: Vector2 = roads.seg_a(si)
		var bb: Vector2 = roads.seg_b(si)
		var d := bb - a
		var l := d.length()
		d /= maxf(l, 0.001)
		var n := Vector2(-d.y, d.x)
		var hw: float = roads.width(wi) * 0.5
		var cum: float = roads.pf[si * 5 + 4]
		var ga := gmina_at(a)
		var gb := gmina_at(bb)
		if ga != gb and ga > 0 and gb > 0 and k <= 5:
			_border_sign(root, a + n * (hw + 0.7) - Vector2(ox, oz), d, gb)
			_border_sign(root, bb - n * (hw + 0.7) - Vector2(ox, oz), -d, ga)
		var t := ceilf(cum / 4.0) * 4.0 - cum
		while t < l:
			var idx := int(round((cum + t) / 4.0))
			var side := 1.0 if (idx >> 1) % 2 == 0 else -1.0
			var q: Vector2 = a + d * t + n * side * (hw + 0.30)
			var u := under_at(q)
			if class_at(q) != 12 and u != 7:
				if u == 1 or u == 2 or u == 3 or _near_building(q):
					if idx % 2 == 0 and (k != 8 or u != 6) and not _has_lamp_near(lamps, q) and _off_road(q):
						lamps.append(q)
				elif k != 8 and idx % 3 == 0 and (u == 4 or u == 5):
					var hv2 := _hash(idx, wi)
					if hv2 % 100 < (55 if k <= 2 else 22):
						trees[0].append([q + n * side * 0.9 - Vector2(ox, oz), 1.3 + float(hv2 & 15) / 24.0, hv2])
			t += 4.0
	# place, dziedzince i parkingi z dala od jezdni
	for j in range(4, CK, 8):
		for i in range(4, CK, 8):
			var hv := _hash(ox + i, oz + j)
			var q := Vector2(ox + i + (hv & 3) * 0.7, oz + j + ((hv >> 2) & 3) * 0.7)
			var c := class_at(q)
			if (c == 1 or c == 2) and cov_at(floori(q.x), floori(q.y)) == 0 and not is_solid_at(q) and not _has_lamp_near(lamps, q) and _off_road(q):
				lamps.append(q)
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
		_mmi(root, ms, tshadow_mat).layers = OLD_SHADOWS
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
		var hm := _tree_mm(_halo_mesh, lamps.size())        # poswiata wokol oprawy, widoczna tylko noca
		for k in lamps.size():
			var lp: Vector2 = lamps[k]
			hm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(2.2, 1.0, 2.2)), Vector3(lp.x - ox, 1.3, lp.y - oz)))
			hm.set_instance_color(k, lamp_color(lp))
		_mmi(root, hm, _halo_mat)
	lamp_pos[key] = lamps


## Barwa latarni: cale ulice maja albo stare sodowe, albo nowe LED.
func lamp_color(p: Vector2) -> Color:
	return Color(0.86, 0.93, 1.0) if _hash(floori(p.x / 70.0), floori(p.y / 70.0)) % 5 < 2 else Color(1.0, 0.72, 0.34)


## Czy punkt lezy na boisku (bez drzew).
func on_pitch(p: Vector2) -> bool:
	for q in poi.get("pitch", []):
		if absf(q[0].x - p.x) < 20.0 and absf(q[0].y - p.y) < 20.0:
			var r: Vector2 = (p - q[0]).rotated(-float(q[3]))
			if absf(r.x) < float(q[1]) * 0.5 + 1.5 and absf(r.y) < float(q[2]) * 0.5 + 1.5:
				return true
	return false


## Tablica na granicy gminy. Lezy lekko pochylona, zeby dalo sie ja czytac z gory.
func _border_sign(root: Node3D, p: Vector2, _d: Vector2, g: int) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0.5, p.y)
	if _sign_mesh == null:
		var mb := MeshBuilder.new()
		mb.box(Vector3(0, 0, 0), Vector3(2.0, 0.04, 0.74), Color("#f4f4f0"))
		mb.box(Vector3(0, 0.024, 0), Vector3(1.92, 0.012, 0.66), Color(0.05, 0.27, 0.55, 0.7))
		for sx in [-0.8, 0.8]:
			mb.cylinder_y(Vector3(sx, -0.25, 0), 0.025, 0.5, Color("#8a8d92"), 0.0, 6)
		_sign_mesh = mb.to_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _sign_mesh
	mi.material_override = obj_mat
	n.add_child(mi)
	var q: Array = gminas[g]
	var rows := ["GMINA " + String(q[0]).to_upper(), "" if q[1] == "" else "miasto na prawach powiatu" if q[1] == q[0] else "powiat " + String(q[1])]
	for i in 2:
		var l := Label3D.new()
		l.text = rows[i]
		l.font = SIGN_FONT
		l.font_size = 64 if i == 0 else 40
		l.pixel_size = minf(0.0042, 1.8 / maxf(1.0, SIGN_FONT.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))
		l.outline_size = 0
		l.modulate = Color.WHITE
		l.position = Vector3(0, 0.05, -0.12 if i == 0 else 0.17)
		l.rotation.x = -PI * 0.5
		n.add_child(l)
	root.add_child(n)


func _tree_mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _mmi(root: Node3D, mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(CK + 6, 4, CK + 6))
	root.add_child(mmi)
	return mmi


func _off_road(q: Vector2) -> bool:
	var r: Dictionary = roads.nearest(q, 2.0)
	return r.is_empty() or r["d"] > roads.width(r["way"]) * 0.5 + 0.12


func _near_building(p: Vector2) -> bool:
	for o in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5), Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
		if class_at(p + o) == 12:
			return true
	return false


func _has_lamp_near(lamps: PackedVector2Array, p: Vector2) -> bool:
	for q in lamps:
		if q.distance_squared_to(p) < 22.0:
			return true
	return false


func nearest_lamps(p: Vector2, n: int) -> Array:
	var all := []
	for key in lamp_pos:
		for lp in lamp_pos[key]:
			var d: float = lp.distance_squared_to(p)
			if d < 1400.0:
				all.append([d, lp])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for q in all:                       # bez skupisk: gesto stojace lampy przeswietlaly plac
		var ok := true
		for o in out:
			if o.distance_squared_to(q[1]) < 18.0:
				ok = false
				break
		if ok:
			out.append(q[1])
			if out.size() >= n:
				break
	return out


func chunk_count() -> int:
	return _chunks.size()
