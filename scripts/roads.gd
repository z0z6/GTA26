extends RefCounted
## Siec drog z OpenStreetMap jako graf (data/roads.json): ruch uliczny, wyznaczanie tras, nazwy ulic
## i siatki jezdni rysowane z wektorow, w realnej szerokosci.

const CELL := 24
const PIECE := 12.0                 # dlugie proste sa dzielone na kawalki, zeby trafialy do wlasciwych chunkow
# rodzaje: 0 krajowa, 1 wojewodzka, 2 powiatowa, 3 gminna, 4 osiedlowa, 5 strefa zamieszkania, 6 dojazd, 7 polna, 8 pieszy
const SPEED := [8.5, 8.0, 7.0, 5.5, 4.0, 3.0, 2.5, 2.5, 1.0]

var nodes := PackedVector2Array()
var ways: Array = []
var adj := {}                       # wezel -> [[sasiad, droga], ...] (tylko przejezdne)
var pieces := {}                    # Vector2i -> [[a, b, droga, wezelA, wezelB, dystans], ...]
var discs := {}                     # Vector2i -> [[p, droga], ...]
var astar := AStar2D.new()
var _deg := PackedInt32Array()


func load_data() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads.json"))
	var raw: Array = d["nodes"]
	nodes.resize(raw.size() / 2)
	for i in nodes.size():
		nodes[i] = Vector2(raw[i * 2], raw[i * 2 + 1])
	ways = d["ways"]
	_deg.resize(nodes.size())
	astar.reserve_space(nodes.size())
	for wi in ways.size():
		var w: Dictionary = ways[wi]
		var ii: Array = w["i"]
		w["k"] = int(w["k"])
		var drive: bool = int(w["d"]) == 1
		w["drive"] = drive
		var cum := 0.0
		for j in ii.size():
			var n := int(ii[j])
			var p := nodes[n]
			_push(discs, p, [p, wi])
			if j + 1 >= ii.size():
				break
			var m := int(ii[j + 1])
			var q := nodes[m]
			var L := p.distance_to(q)
			var cnt := maxi(1, int(ceil(L / PIECE)))
			for c in cnt:
				var a := p.lerp(q, float(c) / cnt)
				var b := p.lerp(q, float(c + 1) / cnt)
				_push(pieces, (a + b) * 0.5, [a, b, wi, n, m, cum + L * c / cnt])
			cum += L
			if drive:
				_deg[n] += 1
				_deg[m] += 1
				if not adj.has(n):
					adj[n] = []
				if not adj.has(m):
					adj[m] = []
				adj[n].append([m, wi])
				adj[m].append([n, wi])
				for z in [n, m]:
					if not astar.has_point(z):
						astar.add_point(z, nodes[z])
				astar.connect_points(n, m)


func _push(d: Dictionary, p: Vector2, v: Array) -> void:
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not d.has(key):
		d[key] = []
	d[key].append(v)


## Najblizsza droga: {p, dir, way, a, b, d} albo {}.
func nearest(p: Vector2, max_d := 40.0, drive_only := true) -> Dictionary:
	var best := {}
	var bd := max_d
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var r := clampi(int(ceil((max_d + PIECE * 0.5) / CELL)), 1, 14)
	for ring in range(0, r + 1):
		if not best.is_empty() and bd < (ring - 1) * CELL - PIECE * 0.5:
			break
		for dj in range(-ring, ring + 1):
			for di in range(-ring, ring + 1):
				if maxi(absi(di), absi(dj)) != ring:
					continue
				for s in pieces.get(Vector2i(c.x + di, c.y + dj), []):
					var w: Dictionary = ways[s[2]]
					if drive_only and not w["drive"]:
						continue
					var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
					var d := q.distance_to(p)
					if d < bd:
						bd = d
						best = {"p": q, "dir": (s[1] - s[0]).normalized(), "way": s[2], "a": s[3], "b": s[4], "d": d}
	return best


func width(wi: int) -> float:
	return float(ways[wi]["w"])


func way_name(wi: int) -> String:
	return ways[wi]["n"]


## Trasa po drogach z a do b (punkty). Pusta, gdy nie ma drogi w poblizu.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var na := nearest(a, 300.0)
	var nb := nearest(b, 300.0)
	if na.is_empty() or nb.is_empty():
		return PackedVector2Array()
	var ia: int = na["a"] if nodes[na["a"]].distance_to(b) < nodes[na["b"]].distance_to(b) else na["b"]
	var ib: int = nb["a"] if nodes[nb["a"]].distance_to(a) < nodes[nb["b"]].distance_to(a) else nb["b"]
	var r := astar.get_point_path(ia, ib)
	var out := PackedVector2Array([na["p"]])
	out.append_array(r)
	out.append(nb["p"])
	return out


func nearest_node(p: Vector2) -> int:
	var n := nearest(p, 200.0)
	if n.is_empty():
		return -1
	return n["a"] if nodes[n["a"]].distance_to(p) < nodes[n["b"]].distance_to(p) else n["b"]


## Kolejny wezel dla ruchu ulicznego: raczej prosto i raczej wieksza droga.
func next_node(from: int, cur: int, rng: RandomNumberGenerator) -> Array:
	var opts: Array = adj.get(cur, [])
	if opts.is_empty():
		return []
	var din := (nodes[cur] - nodes[from]).normalized()
	var tot := 0.0
	var ws := []
	for o in opts:
		var k := 0.0
		if o[0] != from:
			var dd := (nodes[o[0]] - nodes[cur]).normalized()
			var kind: int = ways[o[1]]["k"]
			k = 0.15 + pow(maxf(0.0, din.dot(dd) * 0.5 + 0.5), 2.0)
			k *= [1.6, 1.4, 1.2, 0.8, 0.8, 0.5, 0.12, 0.05, 0.0][kind]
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
	var ps: Array = pieces.get(key, [])
	var ds: Array = discs.get(key, [])
	for s in ps:
		var w: Dictionary = ways[s[2]]
		var k: int = w["k"]
		var hw: float = w["w"] * 0.5
		if k >= 7:
			_ribbon(mb, s[0] - o, s[1] - o, hw, 0.006, K_DIRT, k, s[5])
			continue
		var u: int = world.under_at((s[0] + s[1]) * 0.5)
		var walk: bool = (u == 1 or u == 2 or u == 3) and k != 6
		_ribbon(mb, s[0] - o, s[1] - o, hw + (0.42 if walk else 0.22), 0.010, K_WALK, 1.0 if walk else 0.0, s[5])
		_ribbon(mb, s[0] - o, s[1] - o, hw, 0.0180 + (6 - k) * 0.0006, K_ASPHALT, k, s[5])
		if k <= 2:
			_marks(mb, s, o, hw, k)
	for q in ds:
		var w: Dictionary = ways[q[1]]
		var k: int = w["k"]
		var hw: float = w["w"] * 0.5
		if k >= 7:
			_disc(mb, q[0] - o, hw, 0.006, K_DIRT, k)
			continue
		var u: int = world.under_at(q[0])
		var walk: bool = (u == 1 or u == 2 or u == 3) and k != 6
		_disc(mb, q[0] - o, hw + (0.42 if walk else 0.22), 0.0088, K_WALK, 1.0 if walk else 0.0)
		_disc(mb, q[0] - o, hw, 0.0172 + (6 - k) * 0.0001, K_ASPHALT, k)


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


func _marks(mb, s: Array, o: Vector2, hw: float, k: int) -> void:
	var a: Vector2 = s[0]
	var b: Vector2 = s[1]
	var d := (b - a).normalized()
	var l := a.distance_to(b)
	# przerwa w oznakowaniu przy skrzyzowaniach
	var t0 := 0.0
	var t1 := l
	if a.is_equal_approx(nodes[s[3]]) and _deg[s[3]] > 2:
		t0 = 1.4
	if b.is_equal_approx(nodes[s[4]]) and _deg[s[4]] > 2:
		t1 = l - 1.4
	if t1 - t0 < 0.2:
		return
	var cum: float = s[5]
	var y := 0.026
	var t := t0
	var step := 1.9
	var dash := 0.95
	var phase := fposmod(cum, step)
	t = t0 - fposmod(phase + t0, step)
	while t < t1:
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
