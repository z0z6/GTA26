extends RefCounted
## Dziesiec postaci do wyboru. mod = mnozniki i dodatki czytane przez game.mod(), look = model w grze (models.gd), op = okazje, ktorych wypatruje.
## Okazja: znacznik nad przechodniem, autem albo miejscem; przytrzymanie G (na telefonie OKAZJA) ja wykorzystuje.

const ORDER := ["dilerek", "zasilki", "gruz", "obszczymurek", "krysztal", "blachara", "rencista", "kukiryniarz", "wariatuncio", "jumkarz"]
const LIST := {
	"dilerek": {"name": "Drobny dilerek", "tag": "Towar jest, tylko kolega zapomniał przynieść.", "col": "#b0508a",
		"plus": ["Łapówki tańsze i częściej skuteczne", "Klienci sami cię szukają"], "minus": ["Kontrole drogowe częściej grzebią w aucie", "Co szósty klient to tajniak"],
		"dom": "Klienci wśród przechodniów: dyskretna wymiana za gotówkę. Zapas odnawia się co rano.",
		"mod": {"bribe": 0.65, "bribe_p": 0.15, "search": 0.30}, "op": ["klient"]},
	"zasilki": {"name": "Kolekcjoner zasiłków", "tag": "Pracowałem raz. We wtorek. Nie polecam.", "col": "#1f9a9f",
		"plus": ["Kolejki w urzędach idą dwa razy szybciej", "Leczenie za pół ceny"], "minus": ["Wolniejszy sprint: kręgosłup, na piśmie"],
		"dom": "Okienka z zasiłkami: urzędy, przychodnie i apteki wypłacają raz na dzień.",
		"mod": {"queue": 0.5, "clinic": 0.5, "run": 0.88}, "op": ["zasilek"]},
	"gruz": {"name": "Handlarzyk gruzów", "tag": "Niemiec płakał, jak sprzedawał.", "col": "#e0a012",
		"plus": ["Kupuje zaparkowane gruzy legalnie", "W warsztacie sprzedaje każde auto z zyskiem", "Naprawy za pół ceny"], "minus": ["Słabszy bieg: kluczyki ciążą"],
		"dom": "Okazje motoryzacyjne: auta, których właściciel chce się pozbyć od ręki.",
		"mod": {"garage": 0.5, "sell": 1.0, "run": 0.93}, "op": ["gruz"]},
	"obszczymurek": {"name": "Obszczymurek", "tag": "Ten murek? Mój. Tamten też.", "col": "#c0603f",
		"plus": ["Po trunku bije mocniej i prawie się nie chwieje", "Tanie trunki leczą"], "minus": ["Wstyd rośnie sam"],
		"dom": "Resztki trunków pod sklepami i barami, butelki zwrotne i murki, które wymagają oznaczenia.",
		"mod": {"drunk": 0.3, "drunk_dmg": 1.6, "booze_hp": 14.0}, "op": ["trunek", "murek"]},
	"krysztal": {"name": "Poszukiwacz kryształu", "tag": "Nie spałem od środy. Której? Dobre pytanie.", "col": "#35a8c8",
		"plus": ["Po kryształku biegnie jak szalony"], "minus": ["Potem zjazd: wolniej, słabiej i z ubytkiem zdrowia", "Mniej zdrowia na starcie"],
		"dom": "Coś błyszczy w trawie. Czasem to kryształek, czasem kapsel.",
		"mod": {"hp": 80.0, "stam": 1.3}, "op": ["krysztal"]},
	"blachara": {"name": "Blachara", "tag": "Pokaż mi swoje felgi, a powiem ci, czy wsiadam.", "col": "#e8509a",
		"plus": ["Kierowcy sami oddają kluczyki", "Za lans czystym autem po mieście wpada gotówka"], "minus": ["Obite auto to obciach: rośnie wstyd"],
		"dom": "Fury z klasą: zatrzymuje auto spojrzeniem i przejmuje je bez przestępstwa.",
		"mod": {"garage": 0.7, "lans": 1.0}, "op": ["fura"]},
	"rencista": {"name": "Rencista", "tag": "Za moich czasów pościgi były porządne.", "col": "#3f8f5f",
		"plus": ["Autobusy za darmo, leczenie za pół ceny", "W kolejkach wchodzi bokiem, laska boli", "Codziennie renta"], "minus": ["Wolniejszy chód i krótszy sprint"],
		"dom": "Ławki, na których odzyskuje siły, i bankomat z rentą.",
		"mod": {"bus": 0.0, "clinic": 0.5, "queue": 0.65, "walk": 0.90, "run": 0.80, "melee": 1.5, "hp": 90.0}, "op": ["lawka", "renta"]},
	"kukiryniarz": {"name": "Kukiryniarz", "tag": "Ograniczenie prędkości? W hulajnodze?", "col": "#e8651f",
		"plus": ["Własna hulajnoga na zawołanie (G)", "Fotoradary jej nie widzą", "Ekspresowe dostawy"], "minus": ["Zderzenie na hulajnodze boli"],
		"dom": "Kursy z dostawą na czas i gniazdka, z których hulajnoga dostaje kopa.",
		"mod": {"scooter": 1.0}, "op": ["kurs", "gniazdko"]},
	"wariatuncio": {"name": "Wariatuńcio", "tag": "Gołąb mówi, że wszystko gra. Gołąb się nie myli.", "col": "#7446a8",
		"plus": ["Gołębie zdradzają mu skrytki", "Odporny na wstyd", "Służby szybciej odpuszczają: raport byłby za długi"], "minus": ["Gołębie czasem żartują"],
		"dom": "Miejski ekscentryk. Widzi skrytki, których nie widzi nikt inny, i ma rację częściej, niż miasto by chciało.",
		"mod": {"wstyd": 0.0, "cool": 1.7}, "op": ["golab"]},
	"jumkarz": {"name": "Jumkarz", "tag": "To leżało. Prawie samo.", "col": "#2f5a8a",
		"plus": ["Portfele, rowery i sklepowe półki", "Kradzież aut robi mniej dymu", "W warsztacie sprzeda rower i auto"], "minus": ["Przyłapany ma od razu dym"],
		"dom": "Okazje przy ludziach (podejdź i przytrzymaj G) oraz rowery bez zapięcia.",
		"mod": {"steal": 0.5, "sell": 0.6, "lift": 1.0}, "op": ["portfel", "portfel", "rower"]},
}
const OPS := {  # znacznik, etykieta, czas przytrzymania
	"klient": ["zł", "Klient", 1.2], "zasilek": ["§", "Okienko z zasiłkiem", 2.6], "gruz": ["?", "Gruz do wzięcia", 1.4], "trunek": ["%", "Resztka trunku", 1.0], "murek": ["!", "Murek bez oznaczenia", 1.8],
	"krysztal": ["*", "Coś błyszczy", 0.8], "fura": ["♥", "Fura z klasą", 0.9], "lawka": ["z", "Ławka", 2.4], "renta": ["zł", "Renta do odbioru", 1.6], "kurs": [">", "Kurs z dostawą", 0.8],
	"gniazdko": ["+", "Wolne gniazdko", 2.0], "golab": ["?", "Gołąb ma sprawę", 1.2], "portfel": ["zł", "Portfel na wierzchu", 0.9], "rower": ["o", "Rower bez zapięcia", 1.5]}

var game
var opps: Array = []                 # {k, pos, who, car, t, prog}
var hold := false                    # przycisk na ekranie
var errand := {}                     # dostawa: {pos, t, pay}
var _t := 1.0
var _lans := 0.0


func clear() -> void:
	for o in opps:
		_free(o)
	opps.clear()
	errand = {}


func _free(o: Dictionary) -> void:
	if o.has("node"):
		o["node"].queue_free()


func info() -> Dictionary:
	return LIST.get(game.hero, {})


## Najblizsza okazja w zasiegu reki.
func near() -> Dictionary:
	if game.pcar != null:
		return {}
	var best := {}
	var bd := 1.05
	for o in opps:
		var d: float = game.player.pos.distance_to(o["pos"])
		if d < bd:
			bd = d
			best = o
	return best


func tick(dt: float) -> void:
	if game.hero == "":
		return
	if not errand.is_empty():
		errand["t"] -= dt
		if game.player_pos().distance_to(errand["pos"]) < 1.6:
			game.earn(errand["pay"], game.player_pos(), "dostawa")
			game.press.hint("dostawa")
			game.sfx.play("doorbell")
			game.events._say(errand["pos"], ["Zimne trochę.", "Ale szybko!", "A sosik?", "Reszty nie trzeba. Żartowałem."][game.rng.randi() % 4], Color("#15181c"))
			errand = {}
		elif errand["t"] <= 0.0:
			errand = {}
			game.hud.message("Dostawa wystygła. Klient napisał długą opinię.")
	for i in range(opps.size() - 1, -1, -1):
		var o: Dictionary = opps[i]
		o["t"] -= dt
		if o.get("who") != null:
			o["pos"] = o["who"].pos
			if not game.crowd.people.has(o["who"]):
				o["t"] = 0.0
		if o.get("car") != null:
			if not is_instance_valid(o["car"]) or not game.vehicles.has(o["car"]) or o["car"] == game.pcar:
				o["t"] = 0.0
			else:
				o["pos"] = o["car"].pos
		if o["t"] <= 0.0 or o["pos"].distance_to(game.player_pos()) > 42.0:
			_free(o)
			opps.remove_at(i)
	_t -= dt
	if _t <= 0.0:
		_t = 0.7
		if opps.size() < 3 and game.rng.randf() < 0.55:
			_find()
	var n := near()
	var key: bool = hold or Input.is_physical_key_pressed(KEY_G)
	for o in opps:
		if key and not n.is_empty() and o == n:
			o["prog"] += dt / float(OPS[o["k"]][2])
			if o.get("who") != null and o["k"] == "klient":
				o["who"].t = maxf(o["who"].t, 0.5)
			if o["prog"] >= 1.0:
				opps.erase(o)
				_free(o)
				_use(o)
				break
		else:
			o["prog"] = maxf(0.0, o["prog"] - dt)
	if game.mod("lans", 0.0) > 0.0 and game.pcar != null and game.pcar.speed > 1.2:
		_lans -= dt
		if _lans <= 0.0:
			_lans = 6.0
			var k := 0
			for w in game.crowd.people:
				if w.pos.distance_squared_to(game.pcar.pos) < 60.0:
					k += 1
			if k >= 5:
				if game.pcar.hp > game.pcar.hp_max * 0.85:
					game.earn(4 + k / 4, game.pcar.pos, "lans")
				elif game.pcar.hp < game.pcar.hp_max * 0.5:
					game.add_wstyd(1)


## Klawisz G bez okazji w zasiegu: hulajnoga na zawolanie.
func press() -> void:
	if game.pcar != null or not near().is_empty():
		return
	if game.mod("scooter", 0.0) > 0.0:
		for v in game.vehicles.duplicate():
			if v.body == 13 and v.own and v != game.pcar:
				game.remove_vehicle(v)
		var v = game.spawn_vehicle(13, game.player.pos, game.player.facing.angle(), "parked")
		v.own = true
		game.enter_vehicle(v)
		game.sfx.play("scooter_on")


func _add(k: String, p: Vector2, extra := {}) -> void:
	var o := {"k": k, "pos": p, "t": 70.0, "prog": 0.0}
	o.merge(extra)
	if not extra.has("who") and not extra.has("car"):
		var mi := MeshInstance3D.new()
		mi.mesh = game.world.op_mesh(k)
		mi.material_override = game.world.obj_mat
		mi.position = Vector3(p.x, 0.01, p.y)
		mi.rotation.y = game.rng.randf() * TAU
		game.add_child(mi)
		o["node"] = mi
	opps.append(o)


func _find() -> void:
	var L := info()
	if L.is_empty():
		return
	var rng: RandomNumberGenerator = game.rng
	var k: String = L["op"][rng.randi() % L["op"].size()]
	var pp: Vector2 = game.player_pos()
	for o in opps:
		if o["k"] == k and k in ["zasilek", "renta", "gniazdko", "kurs"]:
			return
	match k:
		"klient", "portfel":
			var c := []
			for w in game.crowd.people:
				var d: float = w.pos.distance_to(pp)
				if d > 2.0 and d < 20.0 and w.v < 9 and w.mode != "ext" and w.mode != "flee" and not opps.any(func(o): return o.get("who") == w):
					c.append(w)
			if not c.is_empty() and (k == "portfel" or game.hs.get("stash", 5) > 0):
				_add(k, pp, {"who": c[rng.randi() % c.size()]})
		"gruz", "fura":
			for v in game.vehicles:
				var ok: bool = v.mode == "parked" and not v.own and v.star == "" and game.Cars.common(v.body) if k == "gruz" else v.mode == "traffic" and v.fac == "" and game.Cars.classy(v.body) and not v.jam
				if ok and not v.keep and v.pos.distance_to(pp) < 24.0 and not opps.any(func(o): return o.get("car") == v):
					_add(k, v.pos, {"car": v})
					return
		"zasilek", "renta":
			var kinds := ["office", "clinic", "pharm", "hospital"] if k == "zasilek" else ["atm", "office", "pharm"]
			for q in kinds:
				for e in game.world.poi.get(q, []):
					var id := "%s%d,%d,%d" % [k, game.day, e[0].x, e[0].y] if k == "zasilek" else "%s%d" % [k, game.day]
					if e[0].distance_to(pp) < 34.0 and not game.hs.get("used", {}).has(id):
						_add(k, game.crowd.door(e[0]), {"id": id})
						return
		"rower":
			var p: Vector2 = _spot(["rack", "school", "disc", "shop", "station", "park"], 6.0)
			if p != Vector2.INF:
				_add(k, p)
		"trunek":
			var p: Vector2 = _spot(["bar", "disc", "shop", "park", "station", "booze"], 7.0)
			_add(k, p) if p != Vector2.INF else null
		"gniazdko":
			var p: Vector2 = _spot(["charge", "disc", "shop", "fuel", "culture", "office"], 5.0)
			_add(k, p) if p != Vector2.INF else null
		"kurs":
			var p: Vector2 = _spot(["bar", "disc", "shop", "arcade"], 4.0)
			_add(k, p) if p != Vector2.INF and errand.is_empty() else null
		"lawka":
			var p: Vector2 = _spot(["park", "stop", "church", "station", "square", "office"], 9.0)
			_add(k, p) if p != Vector2.INF else null
		"murek":
			for i in 30:
				var p: Vector2 = pp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 18.0)
				if not game.world.blocked(p, 0.2) and not game.world.is_road_at(p) and game.world.is_solid_at(p + Vector2(0, -0.45)):
					_add(k, p)
					return
		_:
			var p: Vector2 = game._ring(5.0, 24.0)
			if p != Vector2.INF and game.world.under_at(p) != 7:
				_add(k, p)


func _spot(kinds: Array, r: float) -> Vector2:
	var pp: Vector2 = game.player_pos()
	var c := []
	for k in kinds:
		for e in game.world.poi.get(k, []):
			if e[0].distance_to(pp) < 32.0:
				c.append(e[0])
	if c.is_empty():
		if game.rng.randf() < 0.75 or game.world.nearest_place(pp)[1] > 90.0 and pp.distance_to(game.world.center) > 400.0:
			return Vector2.INF
		return game._ring(5.0, 22.0)
	var o: Vector2 = game.crowd.door(c[game.rng.randi() % c.size()])
	for i in 12:
		var p: Vector2 = o + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(0.4, r)
		if not game.world.blocked(p, 0.15) and not game.world.is_road_at(p):
			return p
	return o


func _mark(id: String) -> void:
	var u: Dictionary = game.hs.get("used", {})
	for q in u.keys():                                      # stare wpisy sa niepotrzebne
		if u[q] < game.day - 1:
			u.erase(q)
	u[id] = game.day
	game.hs["used"] = u


func _law_near(r: float) -> bool:
	for a in game.actors:
		if a.is_law() and a.state != "ko" and a.pos.distance_to(game.player.pos) < r:
			return true
	return false


func _use(o: Dictionary) -> void:
	var rng: RandomNumberGenerator = game.rng
	var p: Vector2 = o["pos"]
	match o["k"]:
		"klient":
			game.hs["stash"] = int(game.hs.get("stash", 5)) - 1
			if rng.randf() < 0.16 or _law_near(7.0):
				game.events._say(p, "Policja. Ręce na widoku!", Color("#1f55b5"))
				game.set_heat_min(2)
				game.sfx.play("whistle")
			else:
				game.earn(rng.randi_range(30, 80), p, "towar")
				game.sfx.play("bribe")
				game.events._say(p, ["Nie widzieliśmy się.", "Ostatnio był lepszy.", "Kolega też chce."][rng.randi() % 3], Color("#15181c"))
			if game.hs["stash"] <= 0:
				game.hud.message("Towar się skończył. Dostawa rano, jak zawsze.")
		"zasilek":
			_mark(o["id"])
			game.earn(rng.randi_range(60, 150), p, ["zasiłek na zasiłek", "dodatek przejściowy", "wyrównanie", "zapomoga okolicznościowa"][rng.randi() % 4])
			game.sfx.play("stamp")
		"renta":
			_mark(o["id"])
			game.earn(140, p, "renta")
			game.sfx.play("printer")
		"gruz":
			var v = o["car"]
			var cost := int(40 + 60 * rng.randf())
			if game.cash < cost:
				game.hud.message("Właściciel chce %d zł. Nawet gruz ma swoją cenę." % cost)
				game.sfx.play("deny")
				return
			game.cash -= cost
			v.own = true
			v.hp = v.hp_max * rng.randf_range(0.5, 0.95)
			game.enter_vehicle(v)
			game.hud.message("%s jest twój za %d zł. „Bezwypadkowy”. Sprzedaj go w warsztacie." % [v.car_name, cost])
			game.sfx.play("paper")
		"trunek":
			game.drink(12.0)
			game.earn(rng.randi_range(2, 7), p, "kaucja")
			game.sfx.play("bottle")
			if rng.randf() < 0.3:
				game.add_wstyd(1)
		"murek":
			game.hs["walls"] = int(game.hs.get("walls", 0)) + 1
			game.press.hint("murek", {"n": game.hs["walls"]}, p, 0.8)
			game.add_float("Murek nr %d oznaczony" % game.hs["walls"], p, Color("#ffe066"), 2.2)
			game._act_say = ["Ulga!", 2.0]
			game.sfx.play("pour")
			game.player.stamina = 1.0
			game.crowd.alarm(p, 3.0)
			game.add_wstyd(1)
			if int(game.hs["walls"]) % 10 == 0:
				game.earn(150, p, "rekord osiedla")
		"krysztal":
			if rng.randf() < 0.22:
				game.hud.message(["Kapsel. Znowu kapsel.", "To szkło z przystanku.", "Guzik. Ładny, ale guzik."][rng.randi() % 3])
				game.sfx.play("deny")
			else:
				game.boost = 14.0
				game.sfx.play("sniff")
				game.add_float("Świat nagle ma ostre krawędzie", p, Color("#7fe6f2"), 2.2)
		"fura":
			var v = o["car"]
			v.vel = Vector2.ZERO
			v.own = true
			v.mode = "parked"
			var a = game.spawn_actor("ped", game._free_near(v.pos - v.perp() * 0.5, 0.5))
			a.speak(["Proszę, kluczyki!", "Tylko bez sprzęgła na półgazie…", "Oddasz, prawda?"][rng.randi() % 3], 2.6)
			game.enter_vehicle(v)
		"lawka":
			game.player.hp = minf(game.hp_max(), game.player.hp + 30.0)
			game.player.stamina = 1.0
			game.add_float("Chwila oddechu: +30 zdrowia", p, Color("#ff9a9a"), 2.0)
			game.sfx.play("heal")
		"kurs":
			var c := []
			for q in 20:
				var t: Vector2 = game.player.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(45.0, 90.0)
				var r: PackedVector2Array = game.world.roads.route(game.player.pos, t)
				if r.size() > 2:
					var l := 0.0
					for i in range(1, r.size()):
						l += r[i].distance_to(r[i - 1])
					if l < 170.0:
						c = [game.world.roadside(t, 0.6), l]
						break
			if c.is_empty():
				return
			errand = {"pos": c[0], "t": 14.0 + c[1] / 3.4, "pay": int(18 + c[1] * 0.45)}
			game.hud.message("Dostawa: %d zł, jeśli dojedzie ciepła. Masz %d sekund." % [errand["pay"], errand["t"]])
			game.sfx.play("scan")
		"gniazdko":
			game.hs["charge"] = 60.0
			game.hud.message("Hulajnoga naładowana na cudzy rachunek. Przez minutę jedzie jak szalona.")
			game.sfx.play("scooter_on")
		"golab":
			game.sfx.play("coo")
			var r := rng.randf()
			if r < 0.2:
				game.hud.message(["Gołąb mówi: „chleb”. To była cała sprawa.", "Gołąb mówi, że rondo to spisek. Notujesz.", "Gołąb się przejęzyczył. Przeprasza.", "Gołąb pyta o drogę na Rynek."][rng.randi() % 4])
			elif r < 0.75:
				game.earn(rng.randi_range(25, 130), p, "skrytka gołębia")
				game.sfx.play("coin")
			else:
				game.player.hp = game.hp_max()
				game.player.armor = maxf(game.player.armor, 40.0)
				game.add_float("Gołębie błogosławieństwo", p, Color("#d8c0ff"), 2.4)
		"portfel":
			if rng.randf() < 0.20 or _law_near(6.0):
				var a = game.crowd.promote(o["who"])
				a.speak("Złodziej! Łapać!", 2.6)
				a.alarm(game.player.pos, 1.5)
				game.crime(10.0, p)
				game.sfx.voice(3, p, true)
			else:
				game.earn(rng.randi_range(15, 110), p, "portfel")
				game.sfx.play("steal")
				game.crime(0.6, p)
		"rower":
			var v = game.spawn_vehicle(14, p, rng.randf() * TAU, "parked")
			v.own = true
			game.enter_vehicle(v)
			game.crime(2.0, p)
			game.sfx.play("bell_bike")
			game.hud.message("Rower. W warsztacie dadzą za niego parę złotych i o nic nie zapytają.")
