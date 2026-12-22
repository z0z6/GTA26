extends SceneTree
## Test dymny: mapa regionu, skala, siec drog, kolizje, frakcje, bronie i zlecenia.
## Uruchomienie: godot --headless --path . --script res://tests/smoke.gd

const Models := preload("res://scripts/models.gd")
const FlowScript := preload("res://scripts/flow.gd")
const Factions := preload("res://scripts/factions.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Missions := preload("res://scripts/missions.gd")
const Heroes := preload("res://scripts/heroes.gd")
const Shops := preload("res://scripts/shops.gd")
const Cfg := preload("res://scripts/scale_cfg.gd")

var ok := true


func _initialize() -> void:
	var world: Node3D = load("res://scripts/world.gd").new()
	root.add_child(world)
	var t0 := Time.get_ticks_msec()
	world.setup()
	print("wczytanie mapy ms: ", Time.get_ticks_msec() - t0)
	var c: Vector2 = world.center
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
	var total := 0
	for i in roads.nodes.size():
		if roads._deg[i] > 0:
			total += 1
	var seen := {}
	var st := [roads.nearest_node(ry)]
	seen[st[0]] = true
	while not st.is_empty():
		for o in roads.neighbours(st.pop_back()):
			if not seen.has(o[0]):
				seen[o[0]] = true
				st.append(o[0])
	_check(seen.size() > total * 0.98, "siec drog jest spojna (%d z %d wezlow)" % [seen.size(), total])
	for v in ["Karniewo", "Stary Szelków", "Szlasy-Łozino", "Czerwonka Włościańska", "Krasnosielc", "Sypniewo", "Młynarze", "Rzewnie", "Płoniawy-Bramura", "Dąbrówka", "Szwelice", "Chyliny"]:
		var rt: PackedVector2Array = roads.route(ry, world.place_pos(v))
		var L := 0.0
		for i in range(1, rt.size()):
			L += rt[i].distance_to(rt[i - 1])
		_check(rt.size() > 5 and L < ry.distance_to(world.place_pos(v)) * 1.7, "trasa Rynek - %s: %.1f km" % [v, L * Cfg.METRES_PER_TILE / 1000.0])
	var names := {}
	for n in roads._names:
		names[n] = true
	for n in ["Przasnyska", "Adama Mickiewicza", "Warszawska", "Kolejowa"]:
		_check(names.has(n), "ulica " + n)
	# kolizje i chunki
	var s: Vector2 = world.find_start(Vector2i(ry))
	world.build_all_near(s)
	_check(not world.blocked(s, 0.13), "start nie jest w scianie")
	_check(world.is_solid_at(Vector2(-5, 10)) and world.is_solid_at(Vector2(30, 30)), "poza mapa jest lito")
	var inside := 0
	for b in world.buildings(Vector2i(floori(s.x / 32), floori(s.y / 32))):
		if b.has("q") and world.is_solid_at(Vector2(b["q"][0], b["q"][1])):
			inside += 1
	_check(inside > 3, "srodki budynkow sa lite (%d)" % inside)
	for j in [c + Vector2(900, 900), c - Vector2(1500, 300), c + Vector2(0, 2000)]:
		world.build_all_near(j)
	_check(world.chunk_count() <= 25, "chunki sa zwalniane (%d)" % world.chunk_count())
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
	for i in roads.way_count():
		if roads.kind(i) == 0 and not roads.one_way(i):
			rw = roads.width(i) * Cfg.METRES_PER_TILE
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
	var kinds := ["goto", "steal", "bring", "ko", "chase", "collect", "smash", "lose", "survive", "race", "bus", "act", "queue"]
	for m in Missions.LIST + Missions.GUEST + Missions.OFFICE:
		ids[m["id"]] = true
		var good := true
		for q in m["steps"]:
			good = good and kinds.has(q["t"])
			for k in ([q["at"]] if q.has("at") and not m.has("guest") else []) + (q["pts"] if q.has("pts") else []):
				if not (k as String).begins_with("hq:") and not (k as String).begins_with("office:"):
					good = good and _known(world, k)
		_check(good, "zlecenie „%s”" % m["title"])
	_check(ids.size() == Missions.LIST.size() + Missions.GUEST.size() + Missions.OFFICE.size() and ids.size() >= 39, "zlecenia (%d)" % ids.size())
	_check(world.poi.get("office", []).size() >= 3, "urzedy na mapie (%d)" % world.poi.get("office", []).size())
	_check(Weapons.START.size() == 2 and Weapons.START.has("piesci") and Weapons.START.has("kamien"), "na start piesci i kamienie")
	_check(Heroes.ORDER.size() == 10, "dziesiec postaci")
	for h in Heroes.ORDER:
		var L: Dictionary = Heroes.LIST[h]
		var good: bool = Models.HEROES.has(h) and Models.person(h, rng)["mesh"].get_surface_count() == 1
		for o in L["op"]:
			good = good and Heroes.OPS.has(o)
		_check(good, "postac " + L["name"])
	for ch in Shops.CHAINS:
		_check(Shops.goods(ch, 3).size() >= 9 and Shops.goods(ch, 3).filter(func(q): return q[4]).size() == 1, "sklep " + Shops.CHAINS[ch][0])
	_regions(world)
	print("WYNIK: ", "OK" if ok else "BLAD")
	quit(0 if ok else 1)


## Kazde miasto: promien 10 km, spojna siec drog, dworzec przy drodze, ludzie, zabudowa, trasy autobusow do wszystkich pozostalych.
func _regions(world) -> void:
	var rt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json"))
	var ids := ["makow", "pultusk", "przasnysz", "ciechanow", "rozan", "ostroleka", "mlawa", "serock"]
	_check(rt.size() == 28, "trasy autobusow miedzy wszystkimi parami miast (%d)" % rt.size())
	var gm := {}
	for g in world.gminas:
		if g is Array and g[1] == "makowski":
			gm[g[0]] = true
	_check(gm.size() == 10, "gminy powiatu makowskiego na mapie: %s" % ", ".join(gm.keys()))
	for id in ids:
		var t0 := Time.get_ticks_msec()
		world.set_region(id)
		var ms := Time.get_ticks_msec() - t0
		var good := 0
		for k in 48:                                        # czy teren siega 10 km w kazda strone
			var q: Vector2 = world.center + Vector2.from_angle(TAU * k / 48.0) * (9900.0 / 4.32)
			if world.class_at(q) != 13:
				good += 1
		_check(good >= (44 if id == "makow" else 48), "%s: teren w promieniu 10 km (%d/48 kierunkow), %d budynkow, %d km drog, %d miejscowosci, wczytanie %d ms" % [
			world.meta["name"], good, world.building_count(), world.meta["km"], world.places.size(), ms])
		var s: Vector2 = world.roadside(world.station, 0.9)
		world.build_all_near(s)
		_check(not world.blocked(s, 0.12) and s.distance_to(world.center) * 4.32 < 5000.0, "  dworzec %.1f km od centrum" % (s.distance_to(world.center) * 0.00432))
		var far := 0
		for p in world.places:
			if world.roads.route(s, p[1]).size() > 2:
				far += 1
		_check(far >= world.places.size() * 0.97, "  dojazd do miejscowosci: %d z %d" % [far, world.places.size()])
		_check(world.poi.has("church") and world.poi.has("shop") and world.poi.has("pitch") and world.poi.has("bar"), "  koscioly, sklepy, boiska, bary")


func _known(world, k: String) -> bool:
	if k.begins_with("poi:"):                                # miejsca z mapy; warsztat to punkt gry
		return k == "poi:garage" or not world.poi.get(k.substr(4), []).is_empty()
	for p in world.places + world.labels:
		if p[0] == k:
			return true
	return false


func _check(cond: bool, label: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + label)
	if not cond:
		ok = false
