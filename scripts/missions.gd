extends RefCounted
## Zlecenia. Dane (LIST) + prosty silnik krokow. Zlecenia bierze sie z tablicy ogloszen przy siedzibie frakcji.
## Krok: {"t": rodzaj, "at": miejsce, "txt": opis, "time": limit s (opcjonalnie), ...}
##   goto   dojedz/dojdz              steal  ukradnij konkretne auto (body)     bring  dostarcz to auto
##   ko     poloz n ludzi frakcji fac  chase  dogon i rozbij uciekajace auto     collect  zbierz n rzeczy w promieniu rad
##   smash  rozwal n obiektow          lose   zgub sluzby (heat = minimalny dym)  survive  wytrzymaj time sekund z falami fac
##   race   przejedz punkty pts w czasie time

const LIST := [
	{"id": "fer1", "fac": "ferajna", "tier": 1, "title": "Zimny łokieć", "pay": 900, "intro": "Pod Zalewem stoi furgon bez opieki. Przyprowadź go na rampę, zanim ktoś go zje.",
		"steps": [{"t": "steal", "at": "Zalew", "body": 5, "txt": "Zabierz furgon spod Zalewu"}, {"t": "bring", "at": "hq:ferajna", "txt": "Odstaw furgon na rampę"}]},
	{"id": "fer2", "fac": "ferajna", "tier": 2, "title": "Rampa numer cztery", "pay": 1900, "intro": "Widłaki rozładowały naszą paletę na swoim polu. Przypomnij im, czyja jest logistyka.",
		"steps": [{"t": "ko", "at": "Słoniawy", "fac": "widlaki", "n": 5, "txt": "Połóż Widłaków w Słoniawach"}, {"t": "lose", "heat": 2, "txt": "Zgub służby"}, {"t": "goto", "at": "hq:ferajna", "txt": "Wróć na rampę"}]},
	{"id": "fer3", "fac": "ferajna", "tier": 3, "title": "Konwój z Karniewa", "pay": 4200, "intro": "Z Karniewa rusza ciężarówka pełna cudzego sera. Zatrzymaj ją trwale i pozbieraj, co wypadnie.",
		"steps": [{"t": "chase", "at": "Karniewo", "body": 7, "fac": "widlaki", "txt": "Rozbij ciężarówkę"}, {"t": "collect", "at": "Karniewo", "rad": 45, "n": 5, "item": "krąg sera", "txt": "Pozbieraj kręgi sera"}, {"t": "goto", "at": "hq:ferajna", "txt": "Zawieź ser na rampę", "time": 390}]},
	{"id": "wid1", "fac": "widlaki", "tier": 1, "title": "Traktor marnotrawny", "pay": 900, "intro": "Nasz traktor został w Chylinach po weselu. Tęskni. Przyprowadź go do domu.",
		"steps": [{"t": "steal", "at": "Chyliny", "body": 9, "txt": "Znajdź traktor w Chylinach"}, {"t": "bring", "at": "hq:widlaki", "txt": "Odprowadź traktor do Słoniaw"}]},
	{"id": "wid2", "fac": "widlaki", "tier": 2, "title": "Buraczana sprawiedliwość", "pay": 1800, "intro": "Worki buraków pospadały przy Żabinie. Każdy ma numer. Liczymy na ciebie i liczymy worki.",
		"steps": [{"t": "collect", "at": "Żabin", "rad": 70, "n": 6, "item": "worek buraków", "txt": "Zbierz worki buraków koło Żabina"}, {"t": "goto", "at": "hq:widlaki", "txt": "Odwieź buraki", "time": 240}]},
	{"id": "wid3", "fac": "widlaki", "tier": 3, "title": "Dożynki", "pay": 4000, "intro": "Krasnale szykują najazd na święto plonów. Ma zostać plon, a nie krasnale.",
		"steps": [{"t": "goto", "at": "hq:widlaki", "txt": "Stań na placu dożynek"}, {"t": "survive", "fac": "krasnale", "time": 70, "txt": "Obroń dożynki"}, {"t": "ko", "at": "Jankowo", "fac": "krasnale", "n": 7, "boss": true, "txt": "Znajdź Gipsowego Edka w Jankowie"}]},
	{"id": "bra1", "fac": "bractwo", "tier": 1, "title": "Dostawa na gorąco", "pay": 1000, "intro": "Pięć zapiekanek, pięć adresów, jeden termos. Zimna zapiekanka to herezja.",
		"steps": [{"t": "race", "pts": ["Liceum", "Szpital", "Osiedle Polna", "Stadion", "Rynek"], "time": 255, "txt": "Rozwieź zapiekanki, póki ciepłe"}]},
	{"id": "bra2", "fac": "bractwo", "tier": 2, "title": "Ser się ciągnie", "pay": 1900, "intro": "Zakon ukradł święty ser i rozrzucił go po parku. Zbierz okruchy, potem porozmawiaj z Zakonem.",
		"steps": [{"t": "collect", "at": "Park Sapera", "rad": 30, "n": 6, "item": "plaster sera", "txt": "Zbierz święty ser"}, {"t": "ko", "at": "hq:zakon", "fac": "zakon", "n": 4, "txt": "Rozlicz Zakon"}]},
	{"id": "bra3", "fac": "bractwo", "tier": 3, "title": "Wielkie Zapieczenie", "pay": 4300, "intro": "Zakon ustawił mikrofalówki. Mikrofalówki! Rozwal je i wytrzymaj ich gniew.",
		"steps": [{"t": "smash", "at": "Osiedle Grzanka", "rad": 40, "n": 4, "item": "mikrofalówka", "txt": "Rozwal mikrofalówki"}, {"t": "survive", "fac": "zakon", "time": 60, "txt": "Wytrzymaj gniew Zakonu"}, {"t": "goto", "at": "hq:bractwo", "txt": "Wróć po błogosławieństwo z sosem"}]},
	{"id": "zak1", "fac": "zakon", "tier": 1, "title": "Zwarcie", "pay": 1000, "intro": "Trzy skrzynki przy szpitalu szumią nie w tej tonacji. Ucisz je.",
		"steps": [{"t": "smash", "at": "Szpital", "rad": 40, "n": 3, "item": "skrzynka elektryczna", "txt": "Rozwal fałszujące skrzynki"}, {"t": "goto", "at": "hq:zakon", "txt": "Zdaj raport"}]},
	{"id": "zak2", "fac": "zakon", "tier": 2, "title": "Pielgrzymka do słupa", "pay": 2300, "intro": "W Czerwonce stoi najpiękniejszy słup w powiecie. Zdobądź autobus i zawieź wiernych.",
		"steps": [{"t": "steal", "at": "Rynek", "body": 8, "txt": "Pożycz autobus z Rynku"}, {"t": "bring", "at": "hq:zakon", "txt": "Zabierz wiernych z Grzanki"}, {"t": "bring", "at": "Czerwonka", "txt": "Zawieź pielgrzymkę do Czerwonki", "time": 420}]},
	{"id": "zak3", "fac": "zakon", "tier": 3, "title": "Pełna moc", "pay": 4400, "intro": "Potrzebujemy, żeby całe miasto patrzyło w drugą stronę. Narób dymu, a potem zgaś Bractwo.",
		"steps": [{"t": "lose", "heat": 3, "txt": "Narobiłeś dymu. Teraz zgub służby"}, {"t": "ko", "at": "hq:bractwo", "fac": "bractwo", "n": 7, "boss": true, "txt": "Zgaś piec Bractwa"}]},
	{"id": "pss1", "fac": "pss", "tier": 1, "title": "Cisza nocna", "pay": 950, "intro": "Ruch Ronda gra marsze z głośników przy rondzie. Proszę je wyłączyć. Młotkiem.",
		"steps": [{"t": "smash", "at": "hq:rrr", "rad": 28, "n": 4, "item": "głośnik", "txt": "Rozwal głośniki przy rondzie"}, {"t": "goto", "at": "hq:pss", "txt": "Wróć na paluszkach"}]},
	{"id": "pss2", "fac": "pss", "tier": 2, "title": "Kto tak trąbi?", "pay": 2000, "intro": "Ktoś jeździ po Makowicy i trąbi. Bez powodu. Spraw, żeby auto zamilkło.",
		"steps": [{"t": "chase", "at": "Makowica", "body": 2, "fac": "rrr", "txt": "Ucisz trąbiące auto"}, {"t": "lose", "heat": 1, "txt": "Oddal się bez szumu"}]},
	{"id": "pss3", "fac": "pss", "tier": 3, "title": "Osiem podpisów", "pay": 4000, "intro": "Do uchwały o zakazie kichania brakuje ośmiu podpisów. Wiatr je rozwiał po Szlasach. Ruch Ronda też szuka.",
		"steps": [{"t": "collect", "at": "Szlasy-Łozino", "rad": 60, "n": 8, "item": "podpis", "txt": "Zbierz podpisy w Szlasach-Łozinie"}, {"t": "survive", "fac": "rrr", "time": 55, "txt": "Odeprzyj zwolenników ronda"}, {"t": "goto", "at": "hq:pss", "txt": "Dostarcz podpisy", "time": 420}]},
	{"id": "rrr1", "fac": "rrr", "tier": 1, "title": "Objazd", "pay": 1000, "intro": "Pokaż miastu, że w kółko jest szybciej. Sześć punktów, jedno okrążenie.",
		"steps": [{"t": "race", "pts": ["Stadion", "Park Sapera", "Osiedle Polna", "Szpital", "Osiedle Rzemiosła", "hq:rrr"], "time": 330, "txt": "Objedź miasto dookoła"}]},
	{"id": "rrr2", "fac": "rrr", "tier": 2, "title": "Rondo tam, gdzie go nie ma", "pay": 2400, "intro": "W Szwelicach mają zwykłe skrzyżowanie. Wstyd. Zawieź im ciężarówkę z wyspą centralną.",
		"steps": [{"t": "steal", "at": "Stacja wąskotorowa", "body": 7, "txt": "Weź ciężarówkę spod dawnej stacji"}, {"t": "bring", "at": "Szwelice", "txt": "Dowieź wyspę do Szwelic", "time": 560}]},
	{"id": "rrr3", "fac": "rrr", "tier": 3, "title": "Siódmy zjazd", "pay": 4100, "intro": "Partia Spokoju chce wyprostować nasze rondo. Stań na środku i nie daj się wyprostować.",
		"steps": [{"t": "goto", "at": "hq:rrr", "txt": "Zajmij rondo"}, {"t": "survive", "fac": "pss", "time": 75, "txt": "Broń ronda"}, {"t": "ko", "at": "hq:pss", "fac": "pss", "n": 6, "boss": true, "txt": "Odwiedź Prezesa Szeptuna"}]},
	{"id": "kok1", "fac": "kok", "tier": 1, "title": "Woda dla kałuży", "pay": 950, "intro": "Trzy kałuże w okolicy wysychają. Weź pickupa z beczką i podlej je po kolei.",
		"steps": [{"t": "steal", "at": "Zalew", "body": 6, "txt": "Weź pickupa z beczką"}, {"t": "bring", "at": "Makowica", "txt": "Podlej kałużę w Makowicy"}, {"t": "bring", "at": "Grzanka", "txt": "Podlej kałużę w Grzance"}, {"t": "bring", "at": "hq:kok", "txt": "Wróć do parku"}]},
	{"id": "kok2", "fac": "kok", "tier": 2, "title": "Asfalt precz", "pay": 2000, "intro": "Na Kolejowej wysypali kruszywo. To groźba. Rozwal pryzmy i zniknij.",
		"steps": [{"t": "smash", "at": "Stacja wąskotorowa", "rad": 40, "n": 4, "item": "pryzma kruszywa", "txt": "Rozwal pryzmy kruszywa"}, {"t": "lose", "heat": 2, "txt": "Zgub służby"}]},
	{"id": "kok3", "fac": "kok", "tier": 3, "title": "Potop", "pay": 4200, "intro": "Ferajna chce zasypać Zalew paletami. Złóż im wizytę, a potem dogoń ich szefa.",
		"steps": [{"t": "ko", "at": "hq:ferajna", "fac": "ferajna", "n": 7, "boss": true, "txt": "Rozbij Ferajnę na rampie"}, {"t": "chase", "at": "Młodzianowo", "body": 4, "fac": "ferajna", "txt": "Zatrzymaj wóz z łopatami"}]},
	{"id": "kra1", "fac": "krasnale", "tier": 1, "title": "Drobne do drobnych", "pay": 900, "intro": "Komuś pękła skarbonka na Rynku. Osiem monet, dwie i pół minuty. My nie sięgamy.",
		"steps": [{"t": "collect", "at": "Rynek", "rad": 28, "n": 8, "item": "moneta", "time": 150, "txt": "Zbierz monety z Rynku"}]},
	{"id": "kra2", "fac": "krasnale", "tier": 2, "title": "Ogród wyzwolony", "pay": 1900, "intro": "W Obiecanowie zatrudnili plastikowe flamingi. Na naszych etatach! Zwolnij je.",
		"steps": [{"t": "smash", "at": "Obiecanowo", "rad": 50, "n": 5, "item": "plastikowy flaming", "txt": "Zwolnij flamingi w Obiecanowie"}, {"t": "goto", "at": "hq:krasnale", "txt": "Wróć do Jankowa"}]},
	{"id": "kra3", "fac": "krasnale", "tier": 3, "title": "Wielka ucieczka", "pay": 4500, "intro": "Uciekamy z ogródków wszyscy naraz. Ściągnij na siebie całe służby powiatu i przeżyj.",
		"steps": [{"t": "survive", "fac": "", "heat": 4, "time": 60, "txt": "Odciągnij służby od krasnali"}, {"t": "lose", "heat": 3, "txt": "A teraz zniknij"}]},
	{"id": "fin", "fac": "", "tier": 9, "title": "Układ zamknięty", "pay": 10000, "intro": "Dług spłacony, a Naczelnik Odsetka nie umie się z tym pogodzić. Czas zamknąć tę teczkę.",
		"steps": [{"t": "goto", "at": "Rynek", "txt": "Spotkaj się z Naczelnikiem na Rynku"}, {"t": "survive", "fac": "windyk", "time": 70, "txt": "To pułapka! Wytrzymaj"}, {"t": "chase", "at": "Zakliczewo", "body": 4, "fac": "windyk", "txt": "Naczelnik ucieka. Dogoń go!"}, {"t": "ko", "at": "Stary Szelków", "fac": "windyk", "n": 8, "boss": true, "txt": "Ostatnia narada w Starym Szelkowie"}]},
]

var game
var cur := {}                       # aktywne zlecenie (kopia danych) albo {}
var step := -1
var st := {}                        # stan kroku
var target := Vector2.INF
var car = null
var timer := -1.0
var done := {}                      # id -> true


func active() -> bool:
	return not cur.is_empty()


func step_data() -> Dictionary:
	return cur["steps"][step] if active() and step >= 0 else {}


## Zlecenia dostepne u frakcji: pierwsze nieukonczone, gdy szacun wystarcza.
func offer(fac: String) -> Dictionary:
	for m in LIST:
		if m["fac"] == fac and not done.has(m["id"]):
			return m
	# po wszystkich zleceniach mozna powtarzac dowolne za mniejsza stawke
	var again := []
	for m in LIST:
		if m["fac"] == fac:
			again.append(m)
	if again.is_empty():
		return {}
	var r: Dictionary = again[game.rng.randi() % again.size()].duplicate(true)
	r["pay"] = int(r["pay"] * 0.6)
	r["tier"] = 1
	r["again"] = true
	return r


static func need(tier: int) -> int:
	return [-15, -15, 20, 50][clampi(tier, 0, 3)]


func start(m: Dictionary) -> void:
	cur = m.duplicate(true)
	step = -1
	car = null
	game.hud.headline(cur["title"], cur["intro"])
	game.sfx.play("notify")
	_next()


func _next() -> void:
	step += 1
	st = {}
	timer = -1.0
	target = Vector2.INF
	if step >= (cur["steps"] as Array).size():
		_win()
		return
	var s := step_data()
	if s.has("time") and s["t"] != "survive":
		timer = float(s["time"])
	if s.has("at"):
		target = game.resolve(s["at"])
	match s["t"]:
		"steal":
			var p: Vector2 = game.world.roadside(target, 0.5)
			var r: Dictionary = game.world.roads.nearest(p, 60.0)
			car = game.spawn_vehicle(int(s["body"]), p, (r["dir"] as Vector2).angle() if not r.is_empty() else 0.0, "parked")
			car.keep = true
			target = car.pos
		"collect":
			var pts := []
			for i in int(s["n"]):
				var a: float = TAU * i / float(s["n"]) + game.rng.randf() * 0.7
				var q: Vector2 = target + Vector2.from_angle(a) * float(s["rad"]) * game.rng.randf_range(0.35, 1.0)
				pts.append(game.spawn_mission_item(game.world.roadside(q, 0.4), s["item"]))
			st["items"] = pts
		"smash":
			var list := []
			for i in int(s["n"]):
				var a: float = TAU * i / float(s["n"]) + game.rng.randf() * 0.7
				var q: Vector2 = target + Vector2.from_angle(a) * float(s["rad"]) * game.rng.randf_range(0.3, 1.0)
				list.append(game.spawn_prop(game.world.roadside(q, 0.8), s["item"]))
			st["props"] = list
		"ko":
			st["left"] = int(s["n"])
			st["spawned"] = false
		"chase":
			st["spawned"] = false
		"lose":
			game.set_heat_min(int(s["heat"]))
		"survive":
			timer = float(s["time"])
			st["wave"] = 0.0
			if s.has("heat"):
				game.set_heat_min(int(s["heat"]))
		"race":
			st["i"] = 0
			target = game.resolve(s["pts"][0])
	game.hud.objective_flash()


func tick(dt: float) -> void:
	if not active():
		return
	var s := step_data()
	var p: Vector2 = game.player_pos()
	if timer >= 0.0:
		timer -= dt
		if timer <= 0.0:
			if s["t"] == "survive":
				_next()
			else:
				fail("Czas minął")
			return
	match s["t"]:
		"goto":
			if p.distance_to(target) < 2.4:
				_next()
		"steal":
			if not is_instance_valid(car) or car.mode == "wreck":
				fail("Auto poszło na złom")
			else:
				target = car.pos
				if game.pcar == car:
					_next()
		"bring":
			if not is_instance_valid(car) or car.mode == "wreck":
				fail("Auto poszło na złom")
			elif game.pcar != car:
				st["wp"] = car.pos
			else:
				st.erase("wp")
				if car.pos.distance_to(target) < 2.8 and car.vel.length() < 5.0:
					_next()
		"ko":
			if not st["spawned"] and p.distance_to(target) < 32.0:
				st["spawned"] = true
				for i in int(s["n"]):
					var boss: bool = s.get("boss", false) and i == 0
					game.spawn_fighter(s["fac"], target + Vector2.from_angle(TAU * i / float(s["n"])) * game.rng.randf_range(1.0, 5.0), {"mission": true, "boss": boss})
			if st["left"] <= 0:
				_next()
		"chase":
			if not st["spawned"]:
				if p.distance_to(target) < 38.0:
					st["spawned"] = true
					car = game.spawn_vehicle(int(s["body"]), game.world.on_road(target), 0.0, "flee", s["fac"])
					car.keep = true
					game.sfx.play("horn")
			elif not is_instance_valid(car) or car.mode == "wreck":
				_next()
			else:
				target = car.pos
		"collect":
			var best := 1e9
			for it in (st["items"] as Array).duplicate():
				var d: float = p.distance_to(it["pos"])
				if d < 0.75 + (0.5 if game.pcar != null else 0.0):
					it["node"].queue_free()
					st["items"].erase(it)
					game.sfx.play("coin")
					game.add_float("%s (%d)" % [s["item"], int(s["n"]) - st["items"].size()], it["pos"], Color("#ffe066"))
				elif d < best:
					best = d
					target = it["pos"]
			if st["items"].is_empty():
				_next()
		"smash":
			var bd := 1e9
			for pr in (st["props"] as Array).duplicate():
				if pr["hp"] <= 0.0:
					st["props"].erase(pr)
				elif p.distance_to(pr["pos"]) < bd:
					bd = p.distance_to(pr["pos"])
					target = pr["pos"]
			if st["props"].is_empty():
				_next()
		"lose":
			if game.heat_level() == 0:
				_next()
		"survive":
			st["wave"] -= dt
			if s["fac"] != "" and st["wave"] <= 0.0:
				st["wave"] = 4.5
				if game.count_mission_foes() < 6:
					for i in 2:
						game.spawn_fighter_near(s["fac"], {"mission": true})
		"race":
			if p.distance_to(target) < 3.0:
				st["i"] += 1
				game.sfx.play("coin")
				if st["i"] >= (s["pts"] as Array).size():
					_next()
				else:
					target = game.resolve(s["pts"][st["i"]])


func on_ko(a) -> void:
	if active() and a.mission and step_data()["t"] == "ko" and st.get("spawned", false):
		st["left"] -= 1


## Punkt, na ktory wskazuje strzalka i trasa.
func waypoint() -> Vector2:
	return st.get("wp", target)


func objective() -> String:
	if not active():
		return ""
	var s := step_data()
	var t: String = s["txt"]
	match s["t"]:
		"ko":
			t += "  ·  zostało %d" % maxi(0, st["left"])
		"collect":
			t += "  ·  %d/%d" % [int(s["n"]) - st["items"].size(), int(s["n"])]
		"smash":
			t += "  ·  %d/%d" % [int(s["n"]) - st["props"].size(), int(s["n"])]
		"race":
			t += "  ·  %d/%d" % [st["i"], (s["pts"] as Array).size()]
		"bring":
			if st.has("wp"):
				t = "Wróć do auta"
	return t


func _cleanup() -> void:
	for it in st.get("items", []):
		it["node"].queue_free()
	for pr in st.get("props", []):
		game.remove_prop(pr)
	if is_instance_valid(car):
		car.keep = false
	game.release_mission_foes()
	car = null
	cur = {}
	step = -1
	st = {}
	timer = -1.0
	target = Vector2.INF


func _win() -> void:
	var m := cur
	_cleanup()
	if not m.get("again", false):
		done[m["id"]] = true
	game.on_mission_won(m)


func fail(why: String) -> void:
	if not active():
		return
	var m := cur
	_cleanup()
	game.on_mission_failed(m, why)
