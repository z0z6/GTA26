extends RefCounted
## Siec drog z OpenStreetMap jako graf: ruch uliczny (z jednokierunkowymi), wyznaczanie tras, nazwy ulic
## i siatki jezdni rysowane z wektorow, w realnej szerokosci. Tablice sa policzone wczesniej w tools/build_world.py.

const CELL := 32
const PIECE := 12.0                 # dlugie proste sa dzielone na kawalki, zeby trafialy do wlasciwych chunkow
# rodzaje: 0 krajowa, 1 wojewodzka, 2 powiatowa, 3 gminna, 4 osiedlowa, 5 strefa zamieszkania, 6 dojazd, 7 polna, 8 pieszy, 9 tory
const SPEED := [8.5, 8.0, 7.0, 5.5, 4.0, 3.0, 2.5, 2.5, 1.0, 1.0]

var nodes := PackedVector2Array()
var wk := PackedByteArray()         # rodzaj drogi
var pf := PackedFloat32Array()      # kawalki: ax, ay, bx, by, odleglosc od poczatku drogi
var pi := PackedInt32Array()        # kawalki: droga, wezelA, wezelB
var astar := AStar2D.new()
var _ww := PackedByteArray()
var _wf := PackedByteArray()        # 1 przejezdna i polaczona z siecia, 2 jednokierunkowa
var _wn := PackedInt32Array()
var _names: Array = []
var _wv := PackedByteArray()        # ograniczenie predkosci z mapy (0 = brak)
var closed := {}                    # zamkniete odcinki (roboty): klucz pary wezlow -> true
var _ps := PackedInt32Array()       # poczatek kawalkow chunka
var _di := PackedInt32Array()       # krazki na wezlach: wezel, droga
var _ds := PackedInt32Array()
var _as := PackedInt32Array()       # sasiedzi wezla: zakres w _al
var _al := PackedInt32Array()       # sasiad, droga, czy wolno jechac w te strone
var _deg := PackedByteArray()
var _cw := 0
var _ch := 0


func load_data(world) -> void:
	_cw = world.w / CELL
	_ch = world.h / CELL
	var nd: PackedFloat32Array = world._sec("nd").to_float32_array()
	var n := nd.size() / 2
	nodes.resize(n)
	for i in n:
		nodes[i] = Vector2(nd[i * 2], nd[i * 2 + 1])
	pf = world._sec("pf").to_float32_array()
	pi = world._sec("pi").to_int32_array()
	_ps = world._sec("ps").to_int32_array()
	_di = world._sec("di").to_int32_array()
	_ds = world._sec("ds").to_int32_array()
	_as = world._sec("as").to_int32_array()
	_al = world._sec("al").to_int32_array()
	_deg = world._sec("dg")
	wk = world._sec("wk")
	_ww = world._sec("ww")
	_wf = world._sec("wf")
	_wn = world._sec("wn").to_int32_array()
	_names = world.meta["names"]
	_wv = world._sec("wv") if world.meta["sec"].has("wv") else PackedByteArray()
	closed.clear()
	astar.reserve_space(n)
	for i in n:
		if _deg[i] > 0:
			astar.add_point(i, nodes[i])
	for i in n:
		for q in range(_as[i], _as[i + 1]):
			var m := _al[q * 3]
			if m > i:
				astar.connect_points(i, m)


func way_count() -> int:
	return wk.size()


func drive(wi: int) -> bool:
	return _wf[wi] & 1 == 1


func chunk_a(key: Vector2i) -> int:
	return _ps[key.y * _cw + key.x] if key.x >= 0 and key.y >= 0 and key.x < _cw and key.y < _ch else 0


func chunk_b(key: Vector2i) -> int:
	return _ps[key.y * _cw + key.x + 1] if key.x >= 0 and key.y >= 0 and key.x < _cw and key.y < _ch else 0


func seg_a(i: int) -> Vector2:
	return Vector2(pf[i * 5], pf[i * 5 + 1])


func seg_b(i: int) -> Vector2:
	return Vector2(pf[i * 5 + 2], pf[i * 5 + 3])


## Sasiedzi wezla: [[wezel, droga, czy wolno w te strone], ...]
func neighbours(n: int) -> Array:
	var out := []
	for q in range(_as[n], _as[n + 1]):
		out.append([_al[q * 3], _al[q * 3 + 1], _al[q * 3 + 2]])
	return out


## Najblizsza droga: {p, dir, way, a, b, d} albo {}.
func nearest(p: Vector2, max_d := 40.0, drive_only := true) -> Dictionary:
	var bi := -1
	var bq := Vector2.ZERO
	var bd := max_d
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var r := clampi(int(ceil((max_d + PIECE * 0.5) / CELL)), 1, 14)
	for ring in range(0, r + 1):
		if bi >= 0 and bd < (ring - 1) * CELL - PIECE * 0.5:
			break
		for dj in range(-ring, ring + 1):
			for di in range(-ring, ring + 1):
				if maxi(absi(di), absi(dj)) != ring:
					continue
				# kawalek nalezy do chunka swojego srodka, moze wystawac o pol dlugosci
				var a := Vector2((c.x + di) * CELL, (c.y + dj) * CELL)
				if p.distance_to(p.clamp(a, a + Vector2(CELL, CELL))) > bd + PIECE * 0.5:
					continue
				var key := Vector2i(c.x + di, c.y + dj)
				for i in range(chunk_a(key), chunk_b(key)):
					if drive_only and not _wf[pi[i * 3]] & 1:
						continue
					var q := Geometry2D.get_closest_point_to_segment(p, Vector2(pf[i * 5], pf[i * 5 + 1]), Vector2(pf[i * 5 + 2], pf[i * 5 + 3]))
					var d := q.distance_to(p)
					if d < bd:
						bd = d
						bi = i
						bq = q
	if bi < 0:
		return {}
	return {"p": bq, "dir": (seg_b(bi) - seg_a(bi)).normalized(), "way": pi[bi * 3], "a": pi[bi * 3 + 1], "b": pi[bi * 3 + 2], "d": bd}


func width(wi: int) -> float:
	return _ww[wi] * 0.01


func kind(wi: int) -> int:
	return wk[wi]


func maxspeed(wi: int) -> int:
	return _wv[wi] if wi < _wv.size() else 0


static func ekey(a: int, b: int) -> int:
	return mini(a, b) * 1000000 + maxi(a, b)


## Zamyka albo otwiera odcinek dla ruchu i dla nawigacji.
func set_closed(a: int, b: int, on: bool) -> void:
	if on:
		closed[ekey(a, b)] = true
		if astar.are_points_connected(a, b):
			astar.disconnect_points(a, b)
	elif closed.erase(ekey(a, b)):
		astar.connect_points(a, b)


func one_way(wi: int) -> bool:
	return _wf[wi] & 2 == 2


func way_name(wi: int) -> String:
	return _names[_wn[wi]]


## Trasa po drogach z a do b (punkty). Pusta, gdy nie ma drogi w poblizu.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var na := nearest(a, 300.0)
	var nb := nearest(b, 300.0)
	if na.is_empty() or nb.is_empty():
		return PackedVector2Array()
	var ia: int = na["a"] if nodes[na["a"]].distance_to(b) < nodes[na["b"]].distance_to(b) else na["b"]
	var ib: int = nb["a"] if nodes[nb["a"]].distance_to(a) < nodes[nb["b"]].distance_to(a) else nb["b"]
	var out := PackedVector2Array([na["p"]])
	out.append_array(astar.get_point_path(ia, ib))
	out.append(nb["p"])
	return out


func nearest_node(p: Vector2) -> int:
	var n := nearest(p, 200.0)
	if n.is_empty():
		return -1
	return n["a"] if nodes[n["a"]].distance_to(p) < nodes[n["b"]].distance_to(p) else n["b"]


## Kolejny wezel dla ruchu ulicznego: raczej prosto i raczej wieksza droga.
func next_node(from: int, cur: int, rng: RandomNumberGenerator) -> Array:
	var opts := neighbours(cur)
	if opts.is_empty():
		return []
	var din := (nodes[cur] - nodes[from]).normalized()
	var tot := 0.0
	var ws := []
	for o in opts:
		var k := 0.0
		if o[0] != from and o[2] == 1 and not closed.has(ekey(cur, o[0])):
			var dd := (nodes[o[0]] - nodes[cur]).normalized()
			var kd := wk[o[1]]
			k = 0.15 + pow(maxf(0.0, din.dot(dd) * 0.5 + 0.5), 2.0)
			k *= [1.6, 1.4, 1.2, 0.8, 0.8, 0.5, 0.12, 0.05, 0.0, 0.0][kd]
		ws.append(k)
		tot += k
	if tot <= 0.0001:
		for o in opts:
			if o[0] == from:
				return o
		return opts[0]
	var r := rng.randf() * tot
	for i in opts.size():
		r -= ws[i]
		if r <= 0.0:
			return opts[i]
	return opts[opts.size() - 1]


# ------------------------------------------------------------------ siatki
const K_WALK := 0.0
const K_ASPHALT := 0.34
const K_MARK := 0.67
const K_DIRT := 1.0


## Buduje siatke drog chunka. town = funkcja Vector2 -> bool (czy rysowac chodniki).
func build_mesh(mb, key: Vector2i, world) -> void:
	var o := Vector2(key.x * CELL, key.y * CELL)
	for i in range(chunk_a(key), chunk_b(key)):
		var wi := pi[i * 3]
		var k := wk[wi]
		var hw := width(wi) * 0.5
		var a := seg_a(i)
		var b := seg_b(i)
		var cum := pf[i * 5 + 4]
		if k == 9:
			_rails(mb, a - o, b - o, cum)
			continue
		if k >= 7:
			_ribbon(mb, a - o, b - o, hw, 0.006, K_DIRT, k, cum)
			continue
		var u: int = world.under_at((a + b) * 0.5)
		var walk: bool = (u == 1 or u == 2 or u == 3) and k != 6
		if k != 6 or u > 3:
			_ribbon(mb, a - o, b - o, hw + (0.42 if walk else 0.22), 0.010, K_WALK, 1.0 if walk else 0.0, cum)
		_ribbon(mb, a - o, b - o, hw, 0.0180 + (6 - k) * 0.0006, K_ASPHALT, k, cum)
		if k <= 2:
			_marks(mb, i, o, hw, k)
	for q in (range(_ds[key.y * _cw + key.x], _ds[key.y * _cw + key.x + 1]) if key.x >= 0 and key.y >= 0 and key.x < _cw and key.y < _ch else []):
		var p := nodes[_di[q * 2]]
		var wi := _di[q * 2 + 1]
		var k := wk[wi]
		var hw := width(wi) * 0.5
		if k == 9:
			continue
		if k >= 7:
			_disc(mb, p - o, hw, 0.006, K_DIRT, k)
			continue
		var u: int = world.under_at(p)
		var walk: bool = (u == 1 or u == 2 or u == 3) and k != 6
		if k != 6 or u > 3:
			_disc(mb, p - o, hw + (0.42 if walk else 0.22), 0.0088, K_WALK, 1.0 if walk else 0.0)
		_disc(mb, p - o, hw, 0.0172 + (6 - k) * 0.0001, K_ASPHALT, k)


## Tory: podsypka i dwie szyny.
func _rails(mb, a: Vector2, b: Vector2, cum: float) -> void:
	_ribbon(mb, a, b, 0.42, 0.007, K_DIRT, 7.0, cum)
	var n := (b - a).normalized().orthogonal() * 0.166
	for sd in [-1.0, 1.0]:
		_ribbon(mb, a + n * sd, b + n * sd, 0.016, 0.024, K_MARK, 0.0, 0.0)


func _ribbon(mb, a: Vector2, b: Vector2, hw: float, y: float, kind: float, sub: float, cum: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	d /= l
	var n := Vector2(-d.y, d.x) * hw
	mb.quad(Vector3(a.x - n.x, y, a.y - n.y), Vector3(b.x - n.x, y, b.y - n.y), Vector3(b.x + n.x, y, b.y + n.y), Vector3(a.x + n.x, y, a.y + n.y),
		Color(1, 1, 1, kind), Vector3.UP, Vector2(cum, -hw), Vector2(cum + l, -hw), Vector2(cum + l, hw), Vector2(cum, hw), Vector2(hw, sub))


func _disc(mb, c: Vector2, r: float, y: float, kind: float, sub: float) -> void:
	var seg := 10
	var base: int = mb.add_vertex(Vector3(c.x, y, c.y), Vector3.UP, Color(1, 1, 1, kind), Vector2.ZERO, Vector2(r, sub))
	for i in seg:
		var v := Vector2.from_angle(TAU * i / seg) * r
		mb.add_vertex(Vector3(c.x + v.x, y, c.y + v.y), Vector3.UP, Color(1, 1, 1, kind), Vector2.ZERO, Vector2(r, sub))
	for i in seg:
		mb.idx.append_array([base, base + 1 + i, base + 1 + (i + 1) % seg])


func _marks(mb, i: int, o: Vector2, hw: float, k: int) -> void:
	var a := seg_a(i)
	var b := seg_b(i)
	var d := (b - a).normalized()
	var l := a.distance_to(b)
	# przerwa w oznakowaniu przy skrzyzowaniach
	var t0 := 0.0
	var t1 := l
	if a.is_equal_approx(nodes[pi[i * 3 + 1]]) and _deg[pi[i * 3 + 1]] > 2:
		t0 = 1.4
	if b.is_equal_approx(nodes[pi[i * 3 + 2]]) and _deg[pi[i * 3 + 2]] > 2:
		t1 = l - 1.4
	if t1 - t0 < 0.2:
		return
	var cum := pf[i * 5 + 4]
	var y := 0.026
	var t := t0
	var step := 1.9
	var dash := 0.95
	var phase := fposmod(cum, step)
	t = t0 - fposmod(phase + t0, step)
	while t < t1 and not one_way(pi[i * 3]):
		var x0 := maxf(t, t0)
		var x1 := minf(t + dash, t1)
		if x1 > x0 + 0.02:
			_ribbon(mb, a + d * x0 - o, a + d * x1 - o, 0.022, y, K_MARK, 0.0, 0.0)
		t += step
	if k <= 1:
		var n := Vector2(-d.y, d.x) * (hw - 0.09)
		for sd in [-1.0, 1.0]:
			_ribbon(mb, a + d * t0 + n * sd - o, a + d * t1 + n * sd - o, 0.018, y, K_MARK, 0.0, 0.0)


## Przejscie dla pieszych w punkcie p (OSM highway=crossing).
func zebra(mb, p: Vector2, o: Vector2) -> void:
	var r := nearest(p, 1.2)
	if r.is_empty():
		return
	var hw := width(r["way"]) * 0.5
	var d: Vector2 = r["dir"]
	var n := Vector2(-d.y, d.x)
	var c: Vector2 = r["p"] - o
	var cnt := maxi(3, int(hw * 2.0 / 0.24))
	for i in cnt:
		var off := (i + 0.5) / cnt * 2.0 * hw - hw
		var q := c + n * off
		_ribbon(mb, q - d * 0.38, q + d * 0.38, 0.055, 0.028, K_MARK, 0.0, 0.0)
