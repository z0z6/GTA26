extends SceneTree
## Test dymny: mapa regionu, skala, siec drog, kolizje, frakcje, bronie i zlecenia.
## Uruchomienie: godot --headless --path . --script res://tests/smoke.gd

const Models := preload("res://scripts/models.gd")
const FlowScript := preload("res://scripts/flow.gd")
const Factions := preload("res://scripts/factions.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Missions := preload("res://scripts/missions.gd")
const Cfg := preload("res://scripts/scale_cfg.gd")

var ok := true


func _initialize() -> void:
	var world: Node3D = load("res://scripts/world.gd").new()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	world.setup()
	print("wczytanie mapy ms: ", Time.get_ticks_msec() - t0)
	var c := Vector2(world.w, world.h) * 0.5
	var r_m: float = float(world.meta["radius"]) * Cfg.METRES_PER_TILE
	_check(absf(r_m - 10000.0) < 60.0, "promien mapy to 10 km (%.0f m)" % r_m)
	_check(absf(float(world.meta["mpt"]) - Cfg.METRES_PER_TILE) < 0.02, "skala siatki zgodna z gra (%.3f m/kafel)" % world.meta["mpt"])
	_check(world.building_count() > 5000, "budynki (%d)" % world.building_count())
	_check(world.places.size() >= 50, "miejscowosci (%d)" % world.places.size())
	# odleglosci sprawdzone ze wspolrzednymi: Rynek - Zalew ok. 0,5 km, Karniewo ok. 8 km na zachod
	var ry: Vector2 = world.place_pos("Rynek")
	var ka: float = ry.distance_to(world.place_pos("Karniewo")) * Cfg.METRES_PER_TILE
	_check(ka > 7000.0 and ka < 9000.0, "Karniewo lezy %.1f km od Rynku" % (ka / 1000.0))
	# siec drog
	var roads = world.roads
	var seen := {}
	var st := [roads.nearest_node(ry)]
	seen[st[0]] = true
	while not st.is_empty():
		for o in roads.adj.get(st.pop_back(), []):
			if not seen.has(o[0]):
				seen[o[0]] = true
				st.append(o[0])
	_check(seen.size() > roads.adj.size() * 0.98, "siec drog jest spojna (%d z %d wezlow)" % [seen.size(), roads.adj.size()])
	for v in ["Karniewo", "Stary Szelków", "Szlasy-Łozino", "Czerwonka", "Dąbrówka", "Szwelice", "Chyliny"]:
		var rt: PackedVector2Array = roads.route(ry, world.place_pos(v))
		var L := 0.0
		for i in range(1, rt.size()):
			L += rt[i].distance_to(rt[i - 1])
		_check(rt.size() > 5 and L < ry.distance_to(world.place_pos(v)) * 1.7, "trasa Rynek - %s: %.1f km" % [v, L * Cfg.METRES_PER_TILE / 1000.0])
	var names := {}
	for w in roads.ways:
		names[w["n"]] = true
	for n in ["Przasnyska", "Adama Mickiewicza", "Warszawska", "Kolejowa"]:
		_check(names.has(n), "ulica " + n)
	# kolizje i chunki
	var s: Vector2 = world.find_start(Vector2i(ry))
	world.build_all_near(s)
	_check(not world.blocked(s, 0.13), "start nie jest w scianie")
	_check(world.is_solid_at(Vector2(-5, 10)) and world.is_solid_at(Vector2(30, 30)), "poza mapa jest lito")
	var inside := 0
	for b in world._bld_index[Vector2i(floori(s.x / 24), floori(s.y / 24))]:
		if b.has("q") and world.is_solid_at(Vector2(b["q"][0], b["q"][1])):
			inside += 1
	_check(inside > 3, "srodki budynkow sa lite (%d)" % inside)
	for j in [c + Vector2(900, 900), c - Vector2(1500, 300), c + Vector2(0, 2000)]:
		world.build_all_near(j)
	_check(world.chunk_count() <= 49, "chunki sa zwalniane (%d)" % world.chunk_count())
	world.build_all_near(s)
	var flow = FlowScript.new(world)
	flow.start(s)
	flow.step(100000, s)
	_check(flow.dist_at(s) == 0 and flow.next_target(s + Vector2(5, 0)) != Vector2.ZERO, "mapa odleglosci prowadzi do gracza")
	# proporcje: czlowiek, auto, droga krajowa
	var person_m: float = 0.70 * 1.25 * Cfg.PEOPLE * Cfg.METRES_PER_TILE
	_check(person_m > 1.6 and person_m < 1.9, "czlowiek ma %.2f m" % person_m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for bt in Models.BODY_NAMES.size():
		var m: Dictionary = Models.car(bt, rng)
		_check(absf(m["length"] * Cfg.METRES_PER_TILE - Models.CAR_REAL_M[bt]) < 0.05, "%s: %.1f m" % [Models.BODY_NAMES[bt], m["length"] * Cfg.METRES_PER_TILE])
	var rw: float = 0.0
	for w in roads.ways:
		if w["k"] == 0:
			rw = float(w["w"]) * Cfg.METRES_PER_TILE
			break
	_check(rw > 6.5 and rw < 10.0, "droga krajowa ma %.1f m jezdni" % rw)
	# zawartosc
	for f in Factions.ORDER:
		var L: Dictionary = Factions.LIST[f]
		_check(Models.person(f, rng)["mesh"].get_surface_count() == 1 and L["foes"].size() > 0, "frakcja " + L["name"])
		for g in L["guns"]:
			_check(Weapons.LIST.has(g), "  bron " + g)
	_check(Weapons.ORDER.size() >= 15, "bronie gracza (%d)" % Weapons.ORDER.size())
	var ids := {}
	var kinds := ["goto", "steal", "bring", "ko", "chase", "collect", "smash", "lose", "survive", "race"]
	for m in Missions.LIST:
		ids[m["id"]] = true
		var good := true
		for q in m["steps"]:
			good = good and kinds.has(q["t"])
			for k in ([q["at"]] if q.has("at") else []) + (q["pts"] if q.has("pts") else []):
				if not (k as String).begins_with("hq:"):
					good = good and _known(world, k)
		_check(good, "zlecenie „%s”" % m["title"])
	_check(ids.size() == Missions.LIST.size() and ids.size() >= 25, "zlecenia (%d)" % ids.size())
	print("WYNIK: ", "OK" if ok else "BLAD")
	quit(0 if ok else 1)


func _known(world, k: String) -> bool:
	for p in world.places + world.labels:
		if p[0] == k:
			return true
	return false


func _check(cond: bool, label: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + label)
	if not cond:
		ok = false
