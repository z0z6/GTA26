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
	g.roadlife._t = 1e9                                      # roboty i kontrole maja wlasny test
	g.roadlife._check_t = 1e9
	g.notorious.paused = true
	g.press.paused = true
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
	_roadlife()
	_town()
	_heroes()
	_office()
	_cars()
	_notorious()
	_demos()
	_press()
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
		g.player.ammo[id] = 500 if not id in ["piesci", "kamien"] else -1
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
	var p: Vector2 = g.world.on_road(g.world.place_pos("Osiedle Piechanowska"))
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
	var q: Vector2 = g.world.on_road(g.world.place_pos("Siemniewo") + Vector2(0, 150))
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
	_check(g.state == "dialog", "warsztat pyta, co zrobic")
	g.dialog_pick(0)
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
	var rt: PackedVector2Array = g.world.roads.route(a, g.world.place_pos("Tarniewo"))
	var q := a
	for p in rt:
		if g.world.gmina_at(p) != g.world.gmina_at(a):
			q = p
			break
	_check(q != a and g.world.gminas[g.world.gmina_at(q)][1] == "mąkowski", "granica gminy na drodze do Tarniewa: " + g.world.gminas[g.world.gmina_at(q)][0])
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
		"goto", "race", "collect", "act", "queue":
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


## Fotoradary, kontrole, lapowki, roboty drogowe i korki.
func _roadlife() -> void:
	var R = g.roadlife
	if g.world.region != "makow":
		g.load_region("makow")
	_clear()
	_heal()
	g.state = "play"
	g.missions.cur = {}
	g.hero = ""
	g.heat = 0.0
	R.tick(DT)
	var town: int = R.cams.filter(func(c): return g.world.built_up(c["pos"])).size()
	_check(R.cams.size() >= 25 and town >= R.cams.size() / 2, "fotoradary: %d, w zabudowie %d" % [R.cams.size(), town])
	for lim in [0, 60]:                                      # przepisowo i za szybko
		var c: Dictionary = R.cams[1]
		R.post.clear()
		c["cd"] = 0.0
		_tp(c["road"] - c["dir"] * 5.0)
		var v = g.spawn_vehicle(2, c["road"] - c["dir"] * 5.0, c["dir"].angle(), "parked")
		v.own = true
		g.enter_vehicle(v)
		for i in 60:
			v.ang = c["dir"].angle()
			v.vel = c["dir"] * (float(c["limit"]) + lim) / 11.2
			g._update(DT)
		_check(R.post.size() == (1 if lim > 0 else 0), "  przejazd %d km/h ponad limit: zdjec %d" % [lim, R.post.size()])
		g._leave_car()
		_clear()
	var d0: float = g.debt
	R.post[0][0] = 0.0
	g._update(DT)
	_check(g.debt > d0 + 90.0 and g.points > 0, "  mandat %d zl dopisany do dlugu, punkty %d" % [g.debt - d0, g.points])
	# kontrola: trzezwy, pijany, ucieczka
	for k in ["trzezwy", "pijany", "ucieczka"]:
		_clear()
		R._end_check()
		g.heat = 0.0
		g.drunk = 60.0 if k == "pijany" else 0.0
		g.hs.erase("nolic")
		var v = null
		for t in 60:
			var r: Dictionary = g.world.roads.nearest(g.world.center + Vector2.from_angle(t * 1.7) * (30.0 + t * 3.0), 30.0)
			if r.is_empty():
				continue
			_tp(r["p"])
			v = g.spawn_vehicle(2, r["p"], r["dir"].angle(), "parked")
			v.own = true
			g.enter_vehicle(v)
			if R.start_check(26.0):
				break
			g._leave_car()
			_clear()
		var c: Dictionary = R.check
		if c.is_empty():
			_check(false, "kontrola drogowa nie stanela")
			continue
		v.pos = c["pos"] - c["dir"] * 8.0
		v.ang = c["dir"].angle()
		v.vel = Vector2.ZERO
		g._update(DT)
		if k == "ucieczka":
			for i in 90:
				v.vel = c["dir"] * 7.0
				v.ang = c["dir"].angle()
				g._update(DT)
				if g.heat_level() > 0:
					break
			_check(g.heat_level() >= 2 and g.state == "play", "  przejazd przez kontrole daje dym %d" % g.heat_level())
		else:
			v.pos = c["pos"] - c["dir"] * 1.2
			g._update(DT)
			_check(g.state == "dialog", "  zatrzymanie do kontroli (%s)" % k)
			g.dialog_pick(0)
			if k == "pijany":
				_check(g.state == "dialog", "  alkomat: %s" % g.dlg.get("title", ""))
				d0 = g.debt
				g.dialog_pick(0)
				_check(g.debt == d0 + 600.0 and g.pcar == null and g.state == "play", "  mandat i dalej pieszo")
			else:
				_check(g.state == "play" and g.heat_level() == 0, "  trzezwy jedzie dalej")
		if g.pcar != null:
			g._leave_car()
	R._end_check()
	# lapowka
	var got := 0
	for i in 40:
		_clear()
		_heal()
		g.heat = 0.0
		g.wstyd = 0
		g.set_heat_min(1)
		g.cash = 1000.0
		g._bribe_cd = 0.0
		g.spawn_actor("policja", g.player.pos + Vector2(0.7, 0))
		g.try_bribe()
		got += 1 if g.heat_level() == 0 and g.cash < 1000.0 else 0
	_check(got > 14 and got < 38, "lapowki: udane %d z 40" % got)
	# roboty: zamkniecie z objazdem, wahadlo, korek
	g.heat = 0.0
	g.drunk = 0.0
	_clear()
	var c0: Vector2 = g.world.center
	var w := {}
	for i in 60:
		w = R.start_work("zamkniete", c0, 5.0, 120.0) if w.is_empty() else w
	_check(not w.is_empty() and g.world.roads.closed.has(g.world.roads.ekey(w["a"], w["b"])), "ulica zamknieta: %s" % w.get("name", "?"))
	if not w.is_empty():
		var rt: PackedVector2Array = g.world.roads.route(w["A"] - w["d"] * 1.0, w["B"] + w["d"] * 1.0)
		var L := 0.0
		for i in range(1, rt.size()):
			L += rt[i].distance_to(rt[i - 1])
		_check(L > w["l"] * 1.2, "  objazd %d m zamiast %d m" % [L * 4.32, w["l"] * 4.32])
		_tp(g.world.roadside(w["A"], 0.8))
		_sim(25.0)
		var inn: int = g.vehicles.filter(func(q): return q.mode == "traffic" and R.in_works(q.pos) and absf((q.pos - w["mid"]).dot(w["d"])) < w["l"] * 0.5 - 1.5).size()
		_check(w["node"] != null and inn == 0, "  zapory stoja, w wykopie aut: %d" % inn)
		_check(g.world.is_solid_at(w["mid"] + w["d"] * (w["l"] * 0.5 - 1.4)) or g.world.blocked(w["mid"] + w["d"] * (w["l"] * 0.5 - 1.4), 0.1), "  zapora zatrzymuje")
		R._end_work(w)
		_check(not g.world.roads.closed.has(g.world.roads.ekey(w["a"], w["b"])), "  po robotach ulica znow otwarta")
	for kind in ["wahadlo", "korek"]:
		_clear()
		w = {}
		for i in 90:
			w = R.start_work(kind, c0, 5.0, 200.0) if w.is_empty() else w
		if w.is_empty():
			_check(false, "nie znalazlo sie miejsce: " + kind)
			continue
		_tp(g.world.roadside(w["mid"] + Vector2(-w["d"].y, w["d"].x) * 30.0, 0.8))
		_sim(2.0)
		if kind == "korek":
			var n: int = g.vehicles.filter(func(q): return q.jam).size()
			_sim(10.0)
			var sl: int = g.vehicles.filter(func(q): return q.jam and q.vel.length() < 1.2).size()
			_check(n >= 5 and sl >= n / 2, "korek na %s: %d aut, wolnych %d" % [w["name"], n, sl])
		else:                                                # po jednym aucie z kazdej strony: oba przejada, zadne w wykopie
			var cars := []
			_clear()
			g._dir_t = 1e9
			for s in [true, false]:
				var p: Vector2 = w["mid"] - w["d"] * (w["l"] * 0.5 - 0.8) * (1.0 if s else -1.0)
				var v = g.spawn_vehicle(1, p, 0.0, "traffic")
				v.start_traffic({"p": p, "dir": w["d"], "way": w["way"], "a": w["a"], "b": w["b"]}, s)
				cars.append(v)
			var passed := [false, false]
			var worst := 9.0
			for i in int(60.0 / DT):
				g._update(DT)
				for j in 2:
					if is_instance_valid(cars[j]) and not passed[j]:
						cars[j].idle_t = 0.0                 # poza kadrem auto czekajace 9 s znika, a tu ma doczekac zielonego
						var rel: Vector2 = cars[j].pos - w["mid"]
						passed[j] = rel.dot(w["d"]) * (1.0 if j == 0 else -1.0) > 4.0
						if absf(rel.dot(w["d"])) < 2.6:
							worst = minf(worst, -rel.dot(Vector2(-w["d"].y, w["d"].x)))
			_check(passed[0] and passed[1] and worst > -0.15, "wahadlo na %s: oba kierunki przejechaly, odstep od wykopu %.2f" % [w["name"], worst])
	g._dir_t = 0.0
	while not R.works.is_empty():
		R._end_work(R.works[0])


## Sklep z bronia, przychodnia, dyskonty.
func _town() -> void:
	for id in ["makow", "ostroleka"]:
		if g.world.region != id:
			g.load_region(id)
		_clear()
		_heal()
		g.heat = 0.0
		var by := {}
		for s in g.spots:
			by[s["kind"]] = by.get(s["kind"], []) + [s]
		_check(by.has("bron") and by.has("clinic") and by.get("disc", []).size() >= 5, "%s: sklep z bronia, przychodnia, dyskontow %d" % [id, by.get("disc", []).size()])
		for k in ["bron", "clinic", "disc"]:
			_check(not g.world.blocked(by[k][0]["pos"] + Vector2(0, 0.45), 0.12) or not g.world.blocked(by[k][0]["pos"], 0.12), "  da sie podejsc: " + k)
	g.load_region("makow")
	g.player.ammo = g.Weapons.START.duplicate()
	g.shop_kind = "bron"
	g.cash = 10000.0
	g.buy("pistolet")
	var c1: float = 10000.0 - g.cash
	g.buy("pistolet")
	_check(g.player.ammo.has("pistolet") and 10000.0 - g.cash - c1 < c1 * 0.5, "bron %d zl, potem sama amunicja %d zl" % [c1, 10000.0 - g.cash - c1])
	g.player.hp = 15.0
	g._clinic()
	var cost: int = g.clinic_cost()
	g.dialog_pick(0)
	_check(g.player.hp == 100.0 and g.recover > 80.0 and cost >= 500, "leczenie za %d zl" % cost)
	g._update(DT)
	_check(g.player.k_walk < 0.65 and g.player.k_run < 0.4, "  po leczeniu wolny chod")
	_sim(95.0)
	_heal()
	g._update(DT)
	_check(g.player.k_walk == 1.0, "  i powrot do formy po poltorej minuty")
	_check(g.Shops.is_open("stonka", 12.0, 2) and not g.Shops.is_open("stonka", 12.0, 6) and g.Shops.is_open("ropucha", 12.0, 6), "niedziela: Stonka zamknieta, Ropucha otwarta")
	g.shop_kind = "disc:ropucha"
	g.drunk = 0.0
	g.buy("piwo")
	_check(g.drunk > 10.0 and g.promile() > 0.2, "piwo: %.2f promila" % g.promile())
	g.buy("kawa")
	_check(g.drunk == 0.0, "  kawa trzezwi")


## Kazda postac znajduje i wykorzystuje swoje okazje.
func _heroes() -> void:
	var H = g.heroes
	for h in H.ORDER:
		_clear()
		H.clear()
		if g.pcar != null:
			g._leave_car()
		g.hs = {}
		g.hero = h
		g.player.dress(h)
		g.heat = 0.0
		g.day = 1
		g.clock = 0.5
		var seen := {}
		var c0: float = g.cash
		var t := 0.0
		var i := 0
		var spots: Array = ["Rynek", "poi:atm", "poi:park", "poi:clinic", "poi:shop", "poi:school", "poi:pharm", "poi:bar"]
		while t < 150.0 and seen.size() < _kinds(H.LIST[h]["op"]):
			if int(t / 9.0) >= i:                             # co kilka sekund w innym miejscu
				_tp(g.world.find_start(Vector2i(g.act_place(spots[i % spots.size()]))))
				i += 1
			H.hold = true
			g.state = "play"
			_heal()
			g.heat = 0.0
			g.player.hp = 50.0
			g.cash = maxf(g.cash, 300.0)
			var b: Array = H.opps.map(func(o): return o["k"])
			if not H.opps.is_empty():
				g.player.pos = H.opps[0]["pos"] + Vector2(0.3, 0)
			g._update(DT)
			t += DT
			for k in b:
				if H.opps.filter(func(o): return o["k"] == k).size() < b.count(k) and g.player.pos != Vector2.ZERO:
					seen[k] = true
			if g.pcar != null:
				g.pcar.vel = Vector2.ZERO
				g._leave_car()
		H.hold = false
		_check(seen.size() == _kinds(H.LIST[h]["op"]), "%s: okazje %s po %.0f s" % [H.LIST[h]["name"], ", ".join(seen.keys()), t])
	g.hero = "kukiryniarz"
	H.clear()
	g.heat = 0.0
	var rr: Dictionary = g.world.roads.nearest(g.world.place_pos("Siemniewo") + Vector2(0, 150), 60.0)
	_tp(rr["p"])
	g.player.facing = rr["dir"]
	H.press()
	_check(g.pcar != null and g.pcar.body == 13 and g.player.visible, "hulajnoga na zawolanie, jezdziec widoczny")
	for i in 60:
		g.pcar.physics(DT, 1.0, 0.0, false)
	_check(g.pcar.speed > 3.5, "  jedzie %.0f km/h" % (g.pcar.speed * 11.2))
	g._leave_car()
	g.hero = "gruz"
	var v = g.spawn_vehicle(1, g.player.pos, 0.0, "parked")
	v.own = true
	g.enter_vehicle(v)
	g.cash = 0.0
	g._garage_menu()
	g.dialog_pick(1)
	_check(g.cash > 100.0 and g.pcar == null, "handlarzyk sprzedaje auto za %d zl" % g.cash)
	# postac w zapisie
	var d: Dictionary = g._snapshot()
	g.hero = "rencista"
	g._restore(JSON.parse_string(JSON.stringify(d)))
	_check(g.hero == "gruz", "postac wraca z zapisem")
	g.state = "play"


func _kinds(a: Array) -> int:
	var u := {}
	for k in a:
		u[k] = true
	return u.size()


## Sprawy urzedowe: dlugie i z problemami, ale kazda da sie skonczyc, takze zaczeta w nocy albo w weekend.
func _office() -> void:
	g.hero = ""
	g.world.region == "makow" or g.load_region("makow")
	for n in g.missions.OFFICE.size():
		var m: Dictionary = g.missions.OFFICE[n]
		_clear()
		if g.pcar != null:
			g._leave_car()
		g.state = "play"
		g.heat = 0.0
		g.debt = 1000.0
		g.points = 30
		g.hs["nolic"] = true
		g.day = [1, 5, 2, 6, 3, 4][n]
		g.clock = [0.5, 0.5, 0.95, 0.1, 0.4, 0.62][n]
		g.missions.start(m)
		var t := 0.0
		var waits := 0
		while g.missions.active() and t < 1200.0:
			if g.state == "dialog":
				g.dialog_pick(0)
				waits += 1
			_bot()
			g._update(DT)
			t += DT
			_heal()
		_check(g.missions.done.has(m["id"]), "sprawa „%s”: %.0f s, czekania na otwarcie: %d" % [m["title"], t, waits])
		if m.get("clear", "") == "points":
			_check(g.points == 0 and not g.hs.has("nolic"), "  prawo jazdy odzyskane")
		if m.get("clear", "") == "debt":
			_check(g.debt < 600.0, "  dlug po umorzeniu: %d zl" % g.debt)
		if g.missions.active():
			g.missions.fail("test")


## Kazdy typ pojazdu jezdzi, da sie nim wsiasc i wysiasc, a warsztat oddaje ten sam model.
func _cars() -> void:
	if g.world.region != "makow":
		g.load_region("makow")
	_clear()
	_heal()
	g.state = "play"
	g.heat = 0.0
	g.drunk = 0.0
	g._dir_t = 1e9
	g.crowd._t = 1e9
	var r: Dictionary = g.world.roads.nearest(g.world.on_road(g.world.place_pos("Siemniewo") + Vector2(0, 150)), 20.0)
	var bad := []
	for b in g.Cars.LIST.size():
		_tp(r["p"])
		var v = g.spawn_vehicle(b, r["p"], (r["dir"] as Vector2).angle(), "parked")
		v.own = true
		g.enter_vehicle(v)
		for i in 60:
			v.physics(DT, 1.0, 0.0, false)
		if v.speed < v.spec[0] * 0.35 or not is_finite(v.pos.x) or g.pcar != v or v.car_name == "":
			bad.append("%s %.1f/%.1f" % [v.car_name, v.speed, v.spec[0]])
		var nm: String = v.car_name
		var sc: float = v.mesh_i.scale.x
		if not g.Cars.two_wheels(b):
			g.cash = 1000.0
			g._garage()
			if v.car_name != nm or v.mesh_i.scale.x != sc:
				bad.append("warsztat " + nm)
		if g.pcar != null:
			g._leave_car()
		_clear()
	_check(bad.is_empty(), "jazda probna: %d typow %s" % [g.Cars.LIST.size(), ", ".join(bad)])
	g._dir_t = 0.0
	g.crowd._t = 0.0


## Znani i nielubiani: kazdy robi swoje, rozmowy, podpisy, wybory, zapis i wylacznik.
func _notorious() -> void:
	var N = g.notorious
	var W: Dictionary = N.WHO
	g._dir_t = 1e9
	g.hs = {}
	var quiet := func():
		_clear()
		_heal()
		g.player.stun = 0.0
		g.heat = 0.0
		g.wstyd = 0
		g.state = "play"
		g.clock = 0.5
		N.paused = false
		N._t = 1e9
		N._demo_t = 1e9
		g.crowd._t = 1e9
	quiet.call()
	_tp(g.world.find_start(Vector2i(g.world.place_pos("Rynek"))))
	var P: Vector2 = g.player.pos
	var put := func(id: String, off: Vector2):
		return g.spawn_actor("ped", g._free_near(P + off, 0.3), N.opt(id))
	# zlodziej: okrada gracza, a po nokaucie oddaje lup
	g.cash = 200.0
	var a = put.call("raczka", Vector2(2.5, 0))
	var t := 0.0
	while g.cash >= 200.0 and t < 15.0:
		g._update(DT)
		t += DT
	_check(g.cash < 200.0 and a.state == "flee", "Rysiek zabral %d zl po %.0f s i ucieka" % [200.0 - g.cash, t])
	var n0: int = g.pickups.size()
	a.hurt(500.0, P, g.player)
	_check(a.state == "ko" and g.pickups.size() > n0 and g.heat_level() == 0, "  po nokaucie lup lezy na ziemi, bez poscigu")
	# awanturnik: bije, ale nie zabija
	quiet.call()
	g.player.pos = P
	a = put.call("zadyma", Vector2(1.5, 0))
	a.sd["mad"] = 8.0
	g.player.hp = 100.0
	for i in int(25.0 / DT):
		g._update(DT)
	_check(g.player.hp < 100.0 and g.player.hp > 40.0 and g.state == "play", "Zdzichu poturbowal gracza do %d zdrowia i dal spokoj" % g.player.hp)
	a.sd["leave"] = 0.0
	a.hurt(5.0, P, g.player)
	_check(a.sd.get("mad", 0.0) > 0.0, "  uderzony oddaje")
	# przechodnie: ofiara wsrod tlumu, dzieci bezpieczne
	quiet.call()
	g.player.pos = P + Vector2(0, 40)
	for i in 8:
		g.crowd.add(g._free_near(P + Vector2(2.0 + i * 0.4, 0), 0.6), i, "x", "idle").goal = P
	a = put.call("piorun", Vector2(0, 0))
	g.cam_pos = P
	var f0: int = N._file("piorun")[1]
	for i in int(25.0 / DT):
		for w in g.crowd.people:
			w.t = maxf(w.t, 1.0)
		a.tick(DT)
	_check(int(N._file("piorun")[1]) > f0 and N.dislike("piorun") > 58, "Mariola zaczepia przechodniow, niechec %d%%" % N.dislike("piorun"))
	# konfrontacyjna: staje na jezdni, auta czekaja
	quiet.call()
	var r: Dictionary = g.world.roads.nearest(g.world.on_road(g.world.place_pos("Liceum")), 20.0)
	_tp(r["p"] + Vector2(0, 14))
	a = g.spawn_actor("ped", r["p"], N.opt("szlaban"))
	a.sd["block"] = 12.0
	var v = g.spawn_vehicle(2, r["p"] - r["dir"] * 5.0, 0.0, "traffic")
	v.start_traffic({"p": r["p"] - r["dir"] * 5.0, "dir": r["dir"], "way": r["way"], "a": r["a"], "b": r["b"]}, true)
	a.pos = v.pos + v.dir * 4.0
	var p0: Vector2 = a.pos
	for i in int(8.0 / DT):
		g._update(DT)
	_check(a.state != "ko" and a.pos.distance_to(p0) < 0.4 and v.vel.length() < 0.5, "Wiesia stoi na jezdni, auto czeka %.1f kafla przed nia" % v.pos.distance_to(a.pos))
	# samorzadowiec: sam podchodzi, obiecuje, podpis, drugi kandydat, wybory
	quiet.call()
	_tp(P)
	g.day = 8
	a = put.call("bulwa", Vector2(4, 0))
	t = 0.0
	while N.near() == null and t < 12.0:
		g._update(DT)
		t += DT
	_check(N.near() == a and a.sd.has("prom"), "radny Bulwa dopadl wyborce po %.0f s: %s" % [t, a.sd.get("prom", "")])
	g.use()
	_check(g.state == "dialog" and g.dlg["title"] == W["bulwa"]["name"], "  rozmowa pod E")
	g.dialog_pick(1)
	_check(g.state == "dialog", "  pytanie o pieniadze: nowa obietnica")
	g.dialog_pick(0)
	_check(g.state == "play" and g.hs["popar"].has("bulwa") and g.hs["obiet"].size() == 1, "  deklaracja podpisana")
	var w0: int = g.wstyd
	quiet.call()
	g.player.pos = P
	a = put.call("wstega", Vector2(0.6, 0))
	N._support(a, "x")
	_check(g.wstyd > w0 and g.hs["popar"].size() == 2, "  poparcie dwojga naraz: wstyd %d" % g.wstyd)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(g._snapshot()))
	N._elections()
	_check(g.hs["popar"].size() == 2, "  przed terminem nic sie nie dzieje (zostalo %d dni)" % N.days_left())
	g.day = 13
	g.clock = 0.9
	N._elections()
	_check(g.hs["popar"].is_empty() and g.hud._head == "Wybory samorządowe", "  wybory: %s" % g.hud._head_sub)
	g._apply(snap)
	_check(int(g.hs["popar"]["bulwa"]) == 1 and N.met("bulwa") and N.dislike("bulwa") >= 41, "  podpisy i kartoteka wracaja z zapisu")
	# nuworysz: napiwek tylko raz, auto na firme
	quiet.call()
	_tp(P)
	a = put.call("hektar", Vector2(0.7, 0))
	g.cash = 50.0
	for k in 2:
		N.talk(a)
		g.dialog_pick(0)
	_check(g.cash > 50.0 and g.cash <= 110.0, "Hektar rzucil napiwek raz: %d zl" % (g.cash - 50.0))
	N.talk(a)
	g.dialog_pick(1)
	_check(g.state == "dialog" and (g.dlg["text"] as String).contains("basenem"), "  pytanie o hektary")
	g.dialog_pick(1)
	var o: Dictionary = N.rich_ride()
	v = g.spawn_vehicle(o["body"], r["p"], 0.0, "traffic", "", o)
	v.start_traffic(r, true)
	v.vel = Vector2.ZERO
	g.player.pos = v.pos + v.perp() * 0.5
	g.enter_vehicle(v)
	_check(g.pcar == v and N.live("now").any(func(q): return q.star == o["star"]), "  %s: wlasciciel wysiadl i krzyczy" % v.car_name)
	g._leave_car()
	# samo sie dzieje: w kwadrans gry pojawia sie kazda grupa; wylacznik sprzata
	quiet.call()
	_tp(P)
	N._t = 0.0
	g._dir_t = 0.0
	g.crowd._t = 0.0
	var seen := {}
	for i in int(150.0 / DT):
		g._update(DT)
		_heal()
		g.state = "play"
		if i % 30 == 0:
			for q in N.live():
				seen[W[q.star]["g"]] = true
	_check(seen.size() == 3, "w dwie i pol minuty widac wszystkie grupy: %s" % ", ".join(seen.keys()))
	N.toggle()
	_check(not N.on() and N.live().is_empty(), "wylacznik w pauzie usuwa wszystkich")
	N.toggle()
	_check(N.on(), "  i przywraca")
	for id in W:
		var D: Dictionary = W[id]
		if D["say"].size() < 3 or N._look(id)["mesh"].get_surface_count() != 1 or not N.GROUPS.has(D["g"]):
			_check(false, "niepelna postac " + id)
	_check(W.size() == 20 and N.DEMOS.size() == 15, "20 postaci i 15 manifestacji")


## Manifestacje: na pasach, na rondzie i przemarsz. Auta czekaja, nikt nie wjezdza w ludzi, potem ruch wraca.
func _demos() -> void:
	var N = g.notorious
	N.paused = false
	for c in [["makow", "pasy"], ["makow", "przemarsz"], ["pultusk", "rondo"]]:
		if g.world.region != c[0]:
			g.load_region(c[0])
		_clear()
		_heal()
		g.state = "play"
		g.heat = 0.0
		g.clock = 0.45
		g.day = 2
		N.end_demo()
		N._demo_t = 1e9
		N._t = 1e9
		g._dir_t = 0.0
		g.crowd._t = 0.0
		N.tick(0.0)
		var ok2 := false
		for i in 60:
			ok2 = ok2 or N.start_demo(c[1], g.world.center, 0.0, 700.0)
		_check(ok2 and N.demo["kind"] == c[1], "%s: %s" % [c[1], N.demo.get("where", "brak miejsca")])
		if not ok2:
			continue
		N.demo["ttl"] = 75.0
		var node: int = N.demo["nodes"][0]
		_tp(g.world.roadside(N.demo["pos"] + Vector2(6, 6), 1.0))
		g.player.pos = g._free_near(g.player.pos, 0.6)
		var most := 0
		var worst := 0
		var t := 0.0
		while not N.demo.is_empty() and t < 100.0:
			g._update(DT)
			_heal()
			g.player.pos = g.player.pos
			t += DT
			most = maxi(most, N.held())
			if t > 6.0:
				var hit := 0
				for w in N._crowd:
					for v in g.vehicles:
						if v.mode == "traffic" and v.vel.length() > 0.5 and v.overlaps(w.pos, -0.06):
							hit += 1
				worst = maxi(worst, hit)
		_check(most >= 3 and worst <= 1, "  stalo aut: %d, najechan w jednej chwili: %d" % [most, worst])
		_check(N.demo.is_empty() and g.world.roads.astar.get_point_weight_scale(node) == 1.0 and not g.spots.any(func(s): return s["kind"] == "demo"), "  rozeszla sie po %.0f s, nawigacja odblokowana" % t)
		_sim(25.0)
		var mv: int = g.vehicles.filter(func(q): return q.mode == "traffic" and q.vel.length() > 0.6).size()
		var all: int = g.vehicles.filter(func(q): return q.mode == "traffic").size()
		_check(mv >= all * 0.5, "  ruch wrocil: jedzie %d z %d" % [mv, all])
	# rozmowa, kielbasa i halas
	for i in 60:
		if N.start_demo("rondo", g.world.center, 0.0, 700.0):
			break
	_tp(g.world.roadside(N.demo["pos"], 0.6))
	_sim(3.0)
	N.demo_dialog()
	_check(g.state == "dialog" and g.dlg["opts"].size() == 4, "rozmowa z manifestujacymi")
	g.dialog_pick(0)
	g.cash = 100.0
	N.demo_dialog()
	g.dialog_pick(2)
	_check(N.demo.is_empty() and g.cash == 40.0, "  kielbasa za 60 zl konczy blokade")
	for i in 60:
		if N.start_demo("rondo", g.player.pos, 0.0, 60.0):
			break
	_sim(1.0)
	g.crowd.alarm(N.demo["pos"], 12.0)
	_sim(0.3)
	_check(g.crowd.people.filter(func(w): return w.own == "ev:demo" and w.mode == "flee").size() > 2, "  strzaly rozganiaja tlum")
	N.end_demo()
	N.paused = true


## Prasowka: notki mieszcza sie na karcie, reaguja na zdarzenia, nie powtarzaja sie, daja sie schowac, wylaczyc i zapisac.
func _press() -> void:
	var P = g.press
	var Card = g.HudScript.PressCard
	if g.world.region != "makow":
		g.load_region("makow")
	_clear()
	_heal()
	g.state = "play"
	g.hs = {}
	g.heat = 0.0
	g.missions.cur = {}
	g.debt = 1000.0
	g.cash = 60.0
	g.hud._head_t = 0.0
	var ctx := {"auto": "Tuningowany gruz Dzięcioł Komfort", "n": 124, "kto": "Rodzice z wózkami i osoby na wózkach", "frakcja": "Bractwo Wiecznej Zapiekanki", "tytul": "Zaświadczenie o braku zaświadczeń", "kwota": "12 400",
		"v": 143, "lim": 50, "dym": 4, "bron": "Granat z kiszonką", "pm": "2,14", "opinia": "Rozpoznawalny", "haslo": "SKARPETA DO SANDAŁA: LEGALNIE", "miejsce": "rondo na Rondo Meteorytu Bułtusk 1868", "gdzie": "ul. Adama Mickiewicza"}
	var bad := []
	var tall := 0.0
	for h in ["blachara", "kukiryniarz"]:
		g.hero = h
		for reg in ["makow", "ostroleka"]:
			g.world.region = reg
			for k in P.STORIES:
				for i in P.STORIES[k].size():
					var s: Dictionary = P.compose(k, i, ctx)
					for t in [s["h"], s["t"], s["x"], s["out"]]:
						if t.contains("{") or t.contains("[") or t.contains("|"):
							bad.append(k + ": " + t)
					var L: Dictionary = Card.layout(g.hud, s, 580.0)
					tall = maxf(tall, L["h"])
					if L["h"] > 172.0 or L["H"].size() > 3:
						bad.append("za dluga: %s%d (%d)" % [k, i, L["h"]])
					if Card.layout(g.hud, s, 740.0, true)["h"] > 300.0:
						bad.append("archiwum: %s%d" % [k, i])
	g.world.region = "makow"
	_check(bad.is_empty(), "notki sa kompletne i mieszcza sie na karcie, najwyzsza %d px z 540 %s" % [tall, "; ".join(bad.slice(0, 6))])
	g.hero = "blachara"
	_check((P.compose("dolek", 0)["t"] as String).contains("spędziła") and not (P.compose("dolek", 0)["t"] as String).contains("spędził "), "  odmiana przez rodzaj")
	g.hero = "gruz"
	_check(P.fill("{n#auto|auta|aut}", {"n": 22}) == "22 auta", "  odmiana przez liczbe")
	# zdarzenie -> notka
	P.paused = false
	P.reset()
	P._since = 99.0
	var v = g.spawn_vehicle(1, g.player.pos + Vector2(3, 0), 0.0, "parked")
	v.explode()
	var t := 0.0
	while P.cur.is_empty() and t < 20.0:
		g._update(DT)
		_heal()
		g.heat = 0.0
		g.state = "play"
		t += DT
	_check(not P.cur.is_empty() and P.cur["kind"] == "wybuch", "wybuch: po %.0f s pisze %s: %s" % [t, P.cur.get("out", ""), P.cur.get("h", "")])
	P.dismiss()
	for i in 30:
		g._update(DT)
	_check(P.cur.is_empty(), "  karta schowana na zyczenie")
	# dluga gra: rozsadna czestotliwosc i bez powtorek
	P.reset()
	var got := []
	var nr0 := int(g.hs["prasa_nr"])
	g._dir_t = 1e9
	g.crowd._t = 1e9
	for i in int(900.0 / DT):
		P.tick(DT)
		if not P.cur.is_empty() and (got.is_empty() or got.back() != P.cur["h"]):
			got.append(P.cur["h"])
	var uniq := {}
	for h in got:
		uniq[h] = true
	_check(got.size() >= 9 and got.size() <= 19 and uniq.size() >= got.size() - 2, "kwadrans spokoju: %d notek, roznych %d" % [got.size(), uniq.size()])
	_check(g.hs["prasa"].size() <= P.KEEP and int(g.hs["prasa_nr"]) >= nr0 + got.size(), "  archiwum trzyma %d ostatnich" % g.hs["prasa"].size())
	# progi: tylko nowe rekordy
	g.hs.erase("prasa_m")
	for k in g.stats:
		g.stats[k] = 0
	g.stats["ko"] = 9
	P._miles()
	P.pool.clear()
	g.stats["ko"] = 10
	P._miles()
	_check(P.pool.size() == 1 and P.pool[0]["kind"] == "ko", "dziesiaty nokaut trafia do gazety")
	P.pool.clear()
	P._miles()
	_check(P.pool.is_empty(), "  ale tylko raz")
	# zapis i odczyt, tryby
	var snap: Dictionary = JSON.parse_string(JSON.stringify(g._snapshot()))
	g._restore(snap)
	_check(g.hs["prasa"].size() > 3 and P.cur.is_empty() and int(g.hs["prasa_m"]["ko"]) == 10, "archiwum wraca z zapisu")
	for i in g.hs["prasa"].size():
		Card.layout(g.hud, g.hs["prasa"][i], 740.0, true)
	g.state = "play"
	P.cycle_mode()
	_check(P.mode() == 1, "tryb rzadki")
	P.cycle_mode()
	P.hint("wybuch")
	for i in int(200.0 / DT):
		P.tick(DT)
	_check(P.mode() == 2 and P.cur.is_empty() and P.pool.is_empty(), "wylaczona prasa milczy")
	P.cycle_mode()
	P.paused = true
	g._dir_t = 0.0
	g.crowd._t = 0.0
