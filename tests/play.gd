extends SceneTree
## Test rozgrywki: bot przechodzi wszystkie zlecenia, sprawdza kazda bron, ruch uliczny, poscig, zatrzymanie i warsztat.
## Uruchomienie: godot --headless --path . --script res://tests/play.gd -- --seed=1 --demo=test

const DT := 1.0 / 30.0
var g
var ok := true


func _initialize() -> void:
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.rng.seed = 11
	g.start_game()
	_accounts()
	_weapons()
	_traffic()
	_chase()
	_arrest_and_garage()
	_borders()
	_debt()
	_events()
	_missions()
	_guest()
	print("WYNIK: ", "OK" if ok else "BLAD")
	quit(0 if ok else 1)


func _check(c: bool, t: String) -> void:
	print(("  ok   " if c else "  FAIL ") + t)
	ok = ok and c


func _sim(sec: float) -> void:
	for i in int(sec / DT):
		g._update(DT)


func _clear() -> void:
	for a in g.actors:
		a.free()
	g.actors.clear()
	for v in g.vehicles.duplicate():
		if v != g.pcar:
			g.vehicles.erase(v)
			v.free()
	g.combat.clear()
	g.crowd.clear()


func _tp(p: Vector2) -> void:
	if g.pcar != null:
		g.pcar.pos = g.world.on_road(p)
		g.pcar.vel = Vector2.ZERO
		g.pcar._sync()
	g.player.pos = p
	g.player._sync()
	g.cam_pos = p
	g.world.build_all_near(p)
	g.flow.start(p)
	g.flow.step(100000, p)


func _heal() -> void:
	g.player.hp = 100.0
	g.arrest = 0.0
	g.player.stun = 0.0
	if g.pcar != null:
		g.pcar.hp = g.pcar.hp_max


## Konta graczy: osobny postep, zapisy reczne, odczyt, usuwanie, przeniesienie starego zapisu, uszkodzony plik.
func _accounts() -> void:
	var A = g.accounts
	A.root = "user://konta_test"
	A.open("")
	for a in A.list.duplicate():
		A.remove(a["id"])
	var f := FileAccess.open("user://stary_test.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": 1, "cash": 321.0, "debt": 12480.0, "pos": [10, 10], "ammo": {"piesci": -1}}))
	f.close()
	A.open("user://stary_test.json")
	_check(A.list.size() == 1 and A.name_of(A.current) == "Gracz 1" and A.read("auto")["cash"] == 321.0, "stary zapis staje sie kontem „Gracz 1”")
	A.open("user://stary_test.json")
	_check(A.list.size() == 1, "  i nie przenosi sie drugi raz")
	DirAccess.remove_absolute("user://stary_test.json.przeniesiony")
	g.use_account(A.current)
	_check(g.cash == 321.0 and g.debt == 1000.0, "  z dlugiem najwyzej 1000 zl")
	_check(g.create_account("  Zenek  ") == "" and A.name_of(A.current) == "Zenek" and g.cash == 60.0 and g.missions.done.is_empty(), "nowe konto zaczyna od zera")
	_check(A.create("zenek") != "" and A.create("   ") != "", "powtorzona i pusta nazwa sa odrzucane")
	var zen: String = A.current
	g.start_game()
	# postep Zenka: inne miasto, pieniadze, zlecenie, szacun
	g.load_region("mlawa")
	g.cash = 777.0
	g.debt = 1500.0
	g.rep["kok"] = 33.0
	g.missions.done["kok1"] = true
	g.give("pistolet", 1.0)
	g.day = 9
	g.played = 4000.0
	var pos: Vector2 = g.player.pos
	_check(g.save_to("1"), "zapis w miejscu 1")
	g.cash = 5.0
	g.load_region("makow")
	g.save_game()
	_check(g.create_account("Halina") == "", "drugie konto")
	var hal: String = A.current
	g.start_game()
	g.cash = 42.0
	g.save_game()
	g.use_account(zen)
	_check(g.cash == 5.0 and g.world.region == "makow" and g.missions.done.has("kok1") and g.state == "menu", "powrot na konto Zenka: jego autozapis")
	g.start_game()
	g.missions.start(g.missions.LIST[0])
	g.enter_vehicle(g.missions.car)
	_check(g.load_from("1"), "odczyt miejsca 1 w trakcie jazdy i zlecenia")
	_check(g.cash == 777.0 and g.debt == 1500.0 and g.rep["kok"] == 33.0 and g.day == 9 and g.world.region == "mlawa" and g.player.ammo.has("pistolet") and not g.player.ammo.has("rakieta")
		and g.player.pos.distance_to(pos) < 3.0 and g.pcar == null and not g.missions.active() and g.player.visible and g.state == "play", "  caly stan wrocil")
	_sim(2.0)
	_check(not g.load_from("3"), "puste miejsce sie nie wczytuje")
	g.use_account(hal)
	_check(g.cash == 42.0 and not g.missions.done.has("kok1") and g.rep["kok"] == 0.0 and A.read("1").is_empty(), "konto Haliny nie widzi postepu Zenka")
	A.select(zen)
	g.save_to("1")
	f = FileAccess.open(A.path("1"), FileAccess.WRITE)
	f.store_string("{\"cash\": 7")
	f.close()
	_check(float(A.read("1").get("cash", 0.0)) == 777.0, "uszkodzony plik: czytana jest kopia poprzedniego zapisu")
	var B = g.AccountsScript.new()
	B.root = A.root
	B.open("")
	_check(B.list.size() == 3 and B.current == zen, "lista kont i ostatni wybor przetrwaly ponowne uruchomienie")
	g.remove_account(zen)
	_check(A.list.size() == 2 and not DirAccess.dir_exists_absolute(A.root + "/" + zen) and A.current != zen, "usuniecie konta razem z zapisami")
	for i in 20:
		A.create("Tlum %d" % i)
	_check(A.list.size() == A.MAX, "limit %d kont" % A.MAX)
	# menu: klikniecia we wszystkie ekrany
	g.state = "menu"
	for s in ["", "konta", "wczytaj", "nowe"]:
		g.hud.open_screen(s)
	g.hud.back()
	_check(g.hud.screen == "konta" and g.hud.back() and not g.hud.back(), "cofanie w menu")
	for a in A.list.duplicate():
		A.remove(a["id"])
	DirAccess.remove_absolute(A.root + "/konta.json")
	DirAccess.remove_absolute(A.root + "/konta.json.bak")
	DirAccess.remove_absolute(A.root)
	_check(not DirAccess.dir_exists_absolute(A.root), "po tescie nie zostaja pliki")
	g._restore({})
	g.start_game()


func _weapons() -> void:
	_tp(g.world.find_start(Vector2i(g.world.place_pos("Rynek"))))
	for id in g.Weapons.ORDER:
		if id in ["magnes", "fotoradar"]:
			continue
		_clear()
		g._dir_t = 1e9
		g.crowd._t = 1e9                    # bez przechodniow na linii strzalu
		var d: float = 0.45 if id == "piesci" else 1.7
		var a = g.spawn_actor("ferajna", g.player.pos + Vector2(d, 0))
		a.spd = 0.0
		var p0: Vector2 = a.pos
		g.player.weapon = id
		g.player.ammo[id] = 500 if id != "piesci" else -1
		var eff := false
		var t := 0.0
		while t < 10.0 and not eff:
			if id in ["piesci", "megafon"]:
				a.pos = p0                          # odrzut nie moze wyniesc celu poza zasieg testu
			g.player.facing = (a.pos - g.player.pos).normalized()
			g.player.cd = maxf(0.0, g.player.cd)
			g.attack()
			g._update(DT)
			_heal()
			t += DT
			eff = a.state == "ko" or a.stone > 0.0 or (id == "dmuchawa" and a.pos.distance_to(p0) > 1.0)
		_check(eff, "bron %s: skutek po %.1f s" % [g.Weapons.LIST[id]["name"], t])
	# magnes: przyciaga i rzuca autem
	_clear()
	var v = g.spawn_vehicle(1, g.player.pos + Vector2(4, 0), 0.0, "parked")
	g.player.weapon = "magnes"
	g.player.ammo["magnes"] = 500
	g.player.facing = Vector2(1, 0)
	for i in 45:
		g.player.facing = (v.pos - g.player.pos).normalized()
		g.attack()
		g._update(DT)
	var near: float = v.pos.distance_to(g.player.pos)
	_sim(0.4)
	_check(near < 2.6 and v.vel.length() > 3.0, "magnes: auto przyciagniete na %.1f kafla i rzucone (%.1f)" % [near, v.vel.length()])
	# fotoradar
	_clear()
	g.combat.mines.append({"pos": g.player.pos + Vector2(0, 1.5), "t": 60.0, "n": 3, "cd": 0.0, "by": g.player, "node": g.combat._node(g.combat._mesh["fotoradar"])})
	v = g.spawn_vehicle(1, g.player.pos + Vector2(-2.5, 1.5), 0.0, "parked")
	v.vel = Vector2(6, 0)
	var c0: float = g.cash
	_sim(0.3)
	_check(v.stall > 0.0 and g.cash > c0, "fotoradar zatrzymuje auto i placi")
	g.heat = 0.0
	g._dir_t = 0.0
	g.crowd._t = 0.0


func _traffic() -> void:
	_clear()
	_tp(g.world.on_road(g.world.place_pos("Liceum")) + Vector2(0.0, 0.0))
	g.player.pos = g.world.roadside(g.player.pos, 1.2)
	_sim(40.0)
	var n := 0
	var moving := 0
	var on := 0
	for v in g.vehicles:
		if v.mode == "traffic":
			n += 1
			if v.vel.length() > 0.6:
				moving += 1
			if not g.world.roads.nearest(v.pos, 1.3).is_empty():
				on += 1
	_check(n >= 6 and moving >= n * 0.55, "ruch uliczny: %d aut, w ruchu %d" % [n, moving])
	_check(on >= n * 0.9, "auta trzymaja sie jezdni (%d z %d)" % [on, n])


func _chase() -> void:
	_clear()
	var p: Vector2 = g.world.on_road(g.world.place_pos("Osiedle Ciechanowska"))
	_tp(p)
	var v = g.spawn_vehicle(2, p, 0.0, "parked")
	g.enter_vehicle(v)
	_check(g.pcar == v, "wsiadanie do auta")
	g.heat = 50.0
	var best := 99.0
	var t := 0.0
	while t < 45.0 and best > 3.0:
		g.heat = maxf(g.heat, 50.0)
		g._update(DT)
		_heal()
		t += DT
		for c in g.vehicles:
			if c.mode == "chase":
				best = minf(best, c.pos.distance_to(g.pcar.pos))
		for a in g.actors:
			if a.is_law():
				best = minf(best, a.pos.distance_to(g.pcar.pos))
	_check(best <= 3.0, "poscig dopada stojace auto po %.0f s" % t)
	g.use()
	_check(g.pcar == null, "wysiadanie")
	# przejazd: gaz do dechy po prostej, auto sie rozpedza
	_clear()
	g.heat = 0.0
	var q: Vector2 = g.world.on_road(g.world.place_pos("Ciemniewo") + Vector2(0, 150))
	_tp(q)
	var r: Dictionary = g.world.roads.nearest(q, 20.0)
	v = g.spawn_vehicle(2, r["p"], (r["dir"] as Vector2).angle(), "parked")
	g.enter_vehicle(v)
	for i in int(4.0 / DT):
		v.physics(DT, 1.0, 0.0, false)
	_check(v.speed > 9.0, "sedan rozpedza sie do %.0f m/s" % (v.speed * 4.32))
	g._leave_car()


func _arrest_and_garage() -> void:
	_clear()
	_tp(g.world.find_start(Vector2i(g.world.place_pos("Rynek"))))
	g.heat = 10.0
	g.player.hp = 100.0
	var a = g.spawn_actor("straz", g.player.pos + Vector2(0.4, 0))
	var t := 0.0
	while g.state == "play" and t < 12.0:
		g.heat = maxf(g.heat, 10.0)
		a.stun = 0.0
		g._update(DT)
		g.player.hp = 100.0
		t += DT
	_check(g.state == "down" and g.down_kind == "dolek", "zatrzymanie po %.1f s" % t)
	_sim(5.0)
	_check(g.state == "play" and g.heat == 0.0, "powrot z dolka")
	g.player.armor = 0.0
	g.hurt_player(500.0, g.player.pos + Vector2(1, 0), null)
	_sim(5.0)
	_check(g.state == "play" and g.player.hp > 90.0, "powrot z SOR-u")
	var s := {}
	for q in g.spots:
		if q["kind"] == "garage":
			s = q
			break
	_tp(s["pos"])
	var v = g.spawn_vehicle(1, s["pos"], 0.0, "parked")
	g.enter_vehicle(v)
	v.pos = s["pos"]
	v.vel = Vector2.ZERO
	g.heat = 50.0
	g.cash = 1000.0
	g.use()
	_check(g.heat == 0.0 and g.cash == 750.0 and g.pcar == v, "warsztat gubi dym")
	g._leave_car()
	g.debt = 0.0


## Limity czasu: droga po prawdziwych ulicach przy sredniej 6,5 kafla/s (ok. 100 km/h w skali gry) + 12 s zapasu.
func _limits() -> void:
	for m in g.missions.LIST:
		var from: Vector2 = g.hq[m["fac"]] if m["fac"] != "" else g.world.place_pos("Rynek")
		for s in m["steps"]:
			var pts := []
			if s.has("pts"):
				pts = s["pts"].map(func(k): return g.resolve(k))
			elif s.has("at"):
				pts = [g.resolve(s["at"])]
			var L := 0.0
			var q := from
			for p in pts:
				var r: PackedVector2Array = g.world.roads.route(q, p)
				for i in range(1, r.size()):
					L += r[i].distance_to(r[i - 1])
				q = p
			if s.has("rad") and s["t"] == "collect":
				L += float(s["rad"]) * 3.0
			if s.has("time") and s["t"] != "survive":
				var need := L / 6.5 + 12.0
				_check(float(s["time"]) >= need, "limit „%s”: %d s na %.1f km (potrzeba ok. %d s)" % [m["title"], s["time"], L * 0.00432, need])
			from = q


## Granica gminy: Straz Gminna odpuszcza.
func _borders() -> void:
	_clear()
	var a: Vector2 = g.world.place_pos("Rynek")
	var rt: PackedVector2Array = g.world.roads.route(a, g.world.place_pos("Karniewo"))
	var q := a
	for p in rt:
		if g.world.gmina_at(p) != g.world.gmina_at(a):
			q = p
			break
	_check(q != a and g.world.gminas[g.world.gmina_at(q)][1] == "makowski", "granica gminy na drodze do Karniewa: " + g.world.gminas[g.world.gmina_at(q)][0])
	_tp(a)
	g._update(DT)
	g.heat = 10.0
	var s = g.spawn_actor("straz", a + Vector2(2, 0))
	_tp(q)
	g._update(DT)
	_check(g.heat_level() == 0 and s.state == "flee", "Straz Gminna zawraca na granicy gminy")


## Dlug: 1000 zl, rosnie powoli, bez konca gry.
func _debt() -> void:
	_check(g.DEBT_START == 1000.0, "dlug poczatkowy 1000 zl")
	g.debt = 1000.0
	g._wind_t = 1e9
	_sim(60.0)
	_check(g.debt > 1000.5 and g.debt < 1010.0, "po minucie dlug wynosi %.1f zl" % g.debt)
	g.debt = 5.0e7
	_sim(5.0)
	_check(g.debt > 5.0e7 and g.state == "play", "ogromny dlug nie konczy gry")
	g.debt = 0.0
	g._wind_t = 100.0


## Wydarzenia i ludzie w miejscach publicznych w kolejnych miastach.
func _events() -> void:
	for q in [["makow", 4, 9.0, "jarmark"], ["makow", 5, 14.0, "mecz"], ["makow", 6, 15.0, "festyn"], ["makow", 0, 16.0, "wiec"], ["ostroleka", 2, 14.0, ""], ["mlawa", 3, 18.0, ""]]:
		if g.world.region != q[0]:
			g.load_region(q[0])
		g.day = q[1]
		var kind: String = q[3]
		if kind == "":
			kind = g.EventsScript.plan(q[0], g.day)[0][0]
		g.clock = float(q[2]) / 24.0
		g.events.tick(0.0)
		var e := {}
		for x in g.events.today:
			if x["kind"] == kind:
				e = x
		g.clock = (e["h0"] + 0.5) / 24.0
		_clear()
		_tp(g.world.find_start(Vector2i(e["pos"] + Vector2(3, 3))))
		_sim(8.0)
		var n := 0
		for w in g.crowd.people:
			if w.own == "ev:" + kind:
				n += 1
		_check(e["on"] and n >= 25, "%s, %s: %d uczestnikow" % [q[0], kind, n])
		if kind == "mecz":
			for i in int(150.0 / DT):
				g.events._match(e, DT)
			_check(e["score"][0] + e["score"][1] > 0 and absf(e["ball"].x) < 20.0, "  wynik meczu po 2,5 minuty: %d:%d" % e["score"])
		var c0: int = g.actors.size()
		g.crowd.alarm(e["pos"], 12.0)
		_check(g.actors.size() > c0, "  halas ploszy ludzi")
	g.load_region("makow")
	for q in [["school", 1, 8.0], ["church", 6, 10.0], ["hospital", 2, 12.0], ["arcade", 2, 12.0], ["school", 1, 2.0]]:
		g.day = q[1]
		g.clock = q[2] / 24.0
		_tp(g.crowd.door(g.world.poi_pos(q[0])))
		g._teleport_cleanup()
		var n := 0
		for w in g.crowd.people:
			if (w.own as String).begins_with(q[0]):
				n += 1
		_check(n >= 18 if q[2] > 5.0 else n == 0, "%s, godzina %d: %d osob" % [q[0], q[2], n])


## Na goscinnych wystepach: cale wyjazdy autobusem tam i z powrotem.
func _guest() -> void:
	for m in g.missions.GUEST:
		_clear()
		g.heat = 0.0
		g.state = "play"
		g.drunk = 0.0
		_heal()
		if g.world.region != "makow":
			g.load_region("makow")
		var c0: float = g.cash
		g.missions.start(m)
		var t := 0.0
		var rides := 0
		while g.missions.active() and t < 500.0:
			if g.missions.step_data()["t"] == "bus" and g.state == "play":
				g.heat = 0.0
				g.bus_to(g.missions.step_data()["to"])
				rides += 1
				var bt := 0.0
				while g.state == "bus" and bt < 60.0:
					g._bus_tick(DT)
					bt += DT
				_check(g.state == "play" and bt > 8.0 and bt < 40.0, "  autobus do %s: %.0f s" % [g.CITY[g.world.region][1], bt])
			_bot()
			g._update(DT)
			t += DT
			_heal()
		_check(g.missions.done.has(m["id"]) and rides >= 2, "wystep „%s” przejsciowy (%.0f s, %d kursow, wstyd %d)" % [m["title"], t, rides, g.wstyd])
		if g.missions.active():
			g.missions.fail("test")


func _missions() -> void:
	_limits()
	for m in g.missions.LIST:
		_clear()
		if g.pcar != null:
			g._leave_car()
		g.heat = 0.0
		g.state = "play"
		_heal()
		_tp(g.hq[m["fac"]] if m["fac"] != "" else g.world.roadside(g.world.place_pos("Rynek"), 0.8))
		var c0: float = g.cash
		g.missions.start(m)
		var t := 0.0
		var last := -1
		while g.missions.active() and t < 700.0:
			_bot()
			g._update(DT)
			t += DT
			_heal()
			last = maxi(last, g.missions.step)
		_check(g.missions.done.has(m["id"]) and g.cash > c0, "zlecenie „%s” przejsciowe (%.0f s, krok %d/%d)" % [m["title"], t, last + 1, m["steps"].size()])
		if g.missions.active():
			g.missions.fail("test")


## Bot: przenosi sie na cel i robi to, czego wymaga krok. Sprawdza logike zlecen, nie zrecznosc.
func _bot() -> void:
	var M = g.missions
	var s: Dictionary = M.step_data()
	if g.state != "play":
		return
	match s["t"]:
		"goto", "race", "collect", "act":
			if g.player_pos().distance_to(M.target) > 0.5:
				if g.pcar != null:
					g._leave_car()
				_tp(M.target)
		"steal":
			if g.player.pos.distance_to(M.car.pos) > 0.9:
				_tp(M.car.pos + M.car.perp() * 0.5)
			g.enter_vehicle(M.car)
		"bring":
			if g.pcar == null:
				g.enter_vehicle(M.car)
			elif g.pcar.pos.distance_to(M.target) > 2.0:
				_tp(M.target)
		"ko":
			if not M.st["spawned"]:
				_tp(M.target)
			else:
				for a in g.actors:
					if a.mission and a.state != "ko":
						a.hurt(40.0, a.pos + Vector2(0.1, 0), g.player)
						break
		"chase":
			if not M.st["spawned"]:
				_tp(M.target)
			elif is_instance_valid(M.car):
				M.car.damage(3.0, g.player)
				if M.car.pos.distance_to(g.player_pos()) > 15.0:
					_tp(M.car.pos + Vector2(3, 3))
		"smash":
			for p in M.st.get("props", []):
				g.hurt_prop(p, 5.0)
				break
		"lose", "survive":
			if s["t"] == "lose":
				for a in g.actors.duplicate():
					if a.is_law():
						g.actors.erase(a)
						a.free()
				for v in g.vehicles.duplicate():
					if v.mode == "chase" or v.mode == "block":
						g.vehicles.erase(v)
						v.free()
