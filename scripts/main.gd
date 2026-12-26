extends Node3D
## SZARA STREFA: glowny kontroler gry. Swiat, kamera, gracz, pojazdy, frakcje, sluzby ("dym"), dlug, zlecenia, zapis.
## Argumenty testowe (po "--"): --shot=plik.png --at=x,z --night --dusk --rain --demo=nazwa --autoplay=sekundy --steps=n --seed=n

const WorldScript := preload("res://scripts/world.gd")
const FlowScript := preload("res://scripts/flow.gd")
const PlayerScript := preload("res://scripts/player.gd")
const ActorScript := preload("res://scripts/actor.gd")
const VehicleScript := preload("res://scripts/vehicle.gd")
const CombatScript := preload("res://scripts/combat.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const Factions := preload("res://scripts/factions.gd")
const Weapons := preload("res://scripts/weapons.gd")
const HudScript := preload("res://scripts/hud.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const Models := preload("res://scripts/models.gd")
const Cars := preload("res://scripts/cars.gd")
const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const LightMapScript := preload("res://scripts/lightmap.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")
const PostFxScript := preload("res://scripts/postfx.gd")
const SunMapScript := preload("res://scripts/sunmap.gd")
const CrowdScript := preload("res://scripts/crowd.gd")
const EventsScript := preload("res://scripts/events.gd")
const BusRideScript := preload("res://scripts/bus_ride.gd")
const AccountsScript := preload("res://scripts/accounts.gd")
const RoadlifeScript := preload("res://scripts/roadlife.gd")
const HeroesScript := preload("res://scripts/heroes.gd")
const NotoriousScript := preload("res://scripts/notorious.gd")
const PressScript := preload("res://scripts/press.gd")
const Shops := preload("res://scripts/shops.gd")
const EffectsScript := preload("res://scripts/effects.gd")
const SHADOW_SHADER: Shader = preload("res://shaders/shadow.gdshader")

const CAM_HEIGHT := 40.0
const DAY_LEN := 1440.0                # sekund na dobe: minuta w grze to sekunda
const DEBT_START := 1000.0
const INTEREST := 0.002                # odsetki na minute; dlug rosnie bez konca, ale nigdy nie konczy gry
## Miasta: nazwa, dopelniacz, miejscownik
const CITY := {"makow": ["Mąków Mazowiecki", "Mąkowa", "Mąkowie"], "pultusk": ["Bułtusk", "Bułtuska", "Bułtusku"], "przasnysz": ["Krzasnysz", "Krzasnysza", "Krzasnyszu"],
	"ciechanow": ["Piechanów", "Piechanowa", "Piechanowie"], "rozan": ["Rużan", "Rużana", "Rużanie"], "ostroleka": ["Ustrołęka", "Ustrołęki", "Ustrołęce"],
	"mlawa": ["Bława", "Bławy", "Bławie"], "serock": ["Sorock", "Sorocka", "Sorocku"]}
const HEAT_STEPS := [6.0, 22.0, 42.0, 64.0, 86.0]
const GARAGE_COST := 250
const PKS_COST := 15

var rng := RandomNumberGenerator.new()
var world
var lights
var postfx
var sun                              # mapa slonca (cienie), scripts/sunmap.gd
var fx
var flow
var combat
var missions
var sfx
var hud
var crowd
var events
var ride = null
var routes := {}
var roadlife
var heroes
var notorious
var press
var hero := ""                          # wybrana postac (heroes.gd), pusty napis = jeszcze nie wybrana
var hs := {}                            # stan postaci: zapas towaru, murki, naladowanie, prawo jazdy...
var points := 0                         # punkty karne
var boost := 0.0                        # po krysztalku: szybko, potem zjazd
var crash := 0.0
var recover := 0.0                      # rekonwalescencja po platnym leczeniu
var dlg := {}                           # otwarte okno rozmowy: {title, text, opts: [[napis, akcja, aktywne]], col}
var shop_name := ""
var shop_kind := "kram"                 # kram, bron, disc:<siec>
var _bribe_cd := 0.0
var _cd_day := -1
var _breath_t := 0.0
var accounts = AccountsScript.new()
var played := 0.0                       # sekundy gry na tym koncie
var day := 4                           # dzien gry; 0 = poniedzialek, zaczynamy w piatek
var wstyd := 0                         # opinia zdobyta na goscinnych wystepach
var drunk := 0.0
var gmina := 0
var _spot_nodes: Array = []
var _pks_mesh: ArrayMesh
var _act_say: Array = []
var player
var pcar = null                        # pojazd prowadzony przez gracza
var cam: Camera3D
var cam_pos := Vector2.ZERO
var state := "menu"                    # menu, play, down (SOR/dolek), map, shop, pause, bus, dialog
var time := 0.0
var clock := 0.36                      # 0..1 pora doby
var night_cur := 0.0
var rain := 0.0
var rain_target := 0.0
var rain_t := 120.0
var cash := 60.0
var debt := DEBT_START
var rep := {}
var heat := 0.0
var unseen := 0.0
var arrest := 0.0
var stats := {"ko": 0, "stolen": 0, "boom": 0, "missions": 0, "shots": 0}
var actors: Array = []
var vehicles: Array = []
var props: Array = []
var pickups: Array = []
var floats: Array = []
var spots: Array = []                  # miejsca z interakcja: {pos, kind, fac, label}
var items: Array = []
var hq := {}
var shake := 0.0
var aim_dir := Vector2(0, -1)
var wreck_mat: ShaderMaterial
var down_kind := ""
var down_t := 0.0
var fade := 0.0
var place := ""
var street := ""
var zoom := 1.0
var joy_active := false
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_idx := -1
var touch := false
var mouse_fire := false
var btn_fire := false
var btn_sprint := false
var view_h := 7.0
var spotted := false                   # czy sluzby widza gracza
var _law_t := 0.0
var _wind_t := 150.0
var _dir_t := 0.0
var _hud_t := 0.0
var _save_t := 30.0
var _crate_t := 0.0
var _shadow_mm: MultiMesh
var _shadow_mat: ShaderMaterial
var _lamp_t := 0.0
var _lamp_cache: Array = []
var _frames := 0
var _shot := ""
var _autoplay := 0.0
var _steps := 1
var _auto_dir := Vector2.ZERO
var _auto_t := 0.0
var _demo := ""
var _fps_acc := 0.0
var _crate_mesh: ArrayMesh
var _coin_mesh: ArrayMesh
var _item_mesh: ArrayMesh
var _slow_t := 0.0


func _ready() -> void:
	rng.randomize()
	touch = DisplayServer.is_touchscreen_available()
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		get_viewport().scaling_3d_scale = 0.8
	var at := Vector2.INF
	var reg := "makow"
	var saved := {}
	var forced := ""
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--shot="):
			_shot = v
		elif a.begins_with("--at="):
			at = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
		elif a == "--night" or a == "--dusk":
			forced = a
		elif a == "--rain":
			rain = 1.0
			rain_target = 1.0
		elif a.begins_with("--region="):
			reg = v
		elif a.begins_with("--hour="):
			clock = float(v) / 24.0
		elif a.begins_with("--hero="):
			hero = v
		elif a.begins_with("--day="):
			day = int(v)
		elif a.begins_with("--demo="):
			_demo = v
		elif a.begins_with("--autoplay="):
			_autoplay = float(v)
		elif a.begins_with("--steps="):
			_steps = int(v)
		elif a.begins_with("--seed="):
			rng.seed = int(v)
	if forced == "--night":
		clock = 0.98
	elif forced == "--dusk":
		clock = 0.80
	for f in Factions.ORDER:
		rep[f] = 0.0
	lights = LightMapScript.new()
	add_child(lights)
	sun = SunMapScript.new()
	add_child(sun)
	if _shot == "" and _demo == "" and _autoplay <= 0.0:
		sun.load_mode(OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))
	postfx = PostFxScript.new()
	add_child(postfx)
	fx = EffectsScript.new()
	add_child(fx)
	fx.setup(self)
	sfx = SfxScript.new()
	add_child(sfx)
	sfx.setup(self)
	world = WorldScript.new()
	add_child(world)
	routes = BusRideScript.routes()
	if _autoplay <= 0.0 and _demo == "" and _shot == "":
		accounts.open()
		saved = accounts.read("auto")
		reg = _region_of(saved)
	world.setup(reg)
	flow = FlowScript.new(world)
	combat = CombatScript.new()
	add_child(combat)
	combat.setup(self)
	missions = MissionsScript.new()
	missions.game = self
	items = Models.items()
	_make_meshes()
	crowd = CrowdScript.new()
	add_child(crowd)
	crowd.setup(self)
	_place_spots()
	events = EventsScript.new()
	add_child(events)
	events.setup(self)
	roadlife = RoadlifeScript.new()
	add_child(roadlife)
	roadlife.setup(self)
	heroes = HeroesScript.new()
	heroes.game = self
	notorious = NotoriousScript.new()
	add_child(notorious)
	notorious.setup(self)
	press = PressScript.new()
	add_child(press)
	press.setup(self)
	var start: Vector2 = world.find_start(Vector2i(world.place_pos("Rynek")))
	player = PlayerScript.new()
	add_child(player)
	player.setup(world, start)
	player.stepped.connect(func(): sfx.step(player.pos, 0.30))
	if not saved.is_empty():
		var sp := _apply(saved)
		if sp != Vector2.INF:
			player.pos = world.find_start(Vector2i(sp))
			player._sync()
	player.dress(hero)
	if at != Vector2.INF:
		player.pos = at
		player._sync()
	cam = Camera3D.new()
	cam.near = 1.0
	cam.far = 160.0
	cam.cull_mask &= ~SunMapScript.LAYER
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam_pos = player.pos
	cam.position = Vector3(cam_pos.x, CAM_HEIGHT, cam_pos.y)
	add_child(cam)
	cam.current = true
	_build_shadow_layer()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.game = self
	layer.add_child(hud)
	night_cur = _night_target()
	world.set_night(night_cur)
	world.build_all_near(player.pos)
	flow.start(player.pos)
	flow.step(100000, player.pos)
	for i in 60:
		_director(true)
	events.tick(0.0)
	crowd.manage(true)
	gmina = world.gmina_at(player.pos)
	if _autoplay > 0.0 or _demo != "":
		start_game()
	if _demo != "":
		_run_demo()


func _make_meshes() -> void:
	wreck_mat = ShaderMaterial.new()
	wreck_mat.shader = preload("res://shaders/object.gdshader")
	wreck_mat.set_shader_parameter("tint", Color(0.16, 0.15, 0.15))
	_coin_mesh = Models.coin()
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 0.09, 0), Vector3(0.26, 0.18, 0.20), Color("#7c5a33"))
	mb.box(Vector3(0, 0.185, 0), Vector3(0.27, 0.02, 0.05), Color("#e0b43a"))
	mb.box(Vector3(0, 0.185, 0), Vector3(0.05, 0.022, 0.21), Color("#e0b43a"))
	_crate_mesh = mb.to_mesh()
	mb = MeshBuilder.new()
	mb.sphere(Vector3(0, 0.12, 0), Vector3(0.12, 0.10, 0.12), Color("#ffd34d"), 0.0, 8, 5)
	mb.cylinder_y(Vector3(0, 0.02, 0), 0.2, 0.01, Color(1.0, 0.95, 0.6, 0.5), 0.0, 12)
	_item_mesh = mb.to_mesh()


func _place_spots() -> void:
	for n in _spot_nodes:
		n.queue_free()
	_spot_nodes.clear()
	spots.clear()
	hq.clear()
	var home: bool = world.region == "makow"
	var c: Vector2 = world.center
	if home:
		for f in Factions.ORDER:
			var nm: String = Factions.LIST[f]["hq"]
			var p := Vector2.ZERO
			if nm == "Rondo":
				p = _rondo()
			else:
				p = world.place_pos(nm)
			hq[f] = world.roadside(p, 0.75)
			_spot(hq[f], "board", f, "Tablica: " + Factions.LIST[f]["name"], Color(Factions.LIST[f]["col"]))
		c = world.place_pos("Rynek")
		_spot(world.roadside(c + Vector2(-9, 5), 0.8), "kasa", "", "Kasa: spłata długu", Color("#58a058"))
		_spot(world.roadside(world.place_pos("Jarmark"), 0.9), "shop", "", "Jarmark: apteczki i różności", Color("#b0508a"))
		_spot(world.roadside(c + Vector2(14, -10), 0.8), "shop", "", "Budka z różnościami", Color("#b0508a"))
		_spot(world.roadside(world.place_pos("Osiedle Królów Polskich"), 0.4), "garage", "", "Garaże na osiedlu", Color("#3f7fd0"))
		for v in ["Lankowo", "Tarniewo", "Stary Szalków", "Czerwunka Włościańska", "Komaski Wielkie", "Szlosy-Łozino", "Krasnusielc", "Typniewo", "Rzawnie", "Młynurze", "Płaniawy-Bramura"]:
			_spot(world.roadside(world.place_pos(v) + Vector2(7, 3), 0.4), "garage", "", "Warsztat, " + v, Color("#3f7fd0"))
	else:
		# delegatury frakcji: dwa rozne konce miasta
		var i := 0
		for f in Factions.AWAY[world.region]:
			var k: String = ["park", "school", "church"][i]
			var p: Vector2 = world.poi_pos(k)
			if p == Vector2.INF or p.distance_to(world.station) < 45.0:
				p = c + Vector2(70 if i == 0 else -70, 60 if i == 0 else -60)
			hq[f] = world.roadside(p, 0.75)
			i += 1
		_spot(world.roadside(c + Vector2(9, -7), 0.8), "shop", "", "Budka z różnościami", Color("#b0508a"))
		_spot(world.roadside(c + Vector2(-30, 24), 0.4), "garage", "", "Warsztat bez szyldu", Color("#3f7fd0"))
	var g: Vector2 = world.poi_pos("garage")
	if g != Vector2.INF and g.distance_to(c) < 700.0:
		_spot(world.roadside(g, 0.4), "garage", "", "Warsztat u Zenka" if home else "Warsztat", Color("#3f7fd0"))
	var gun: Vector2 = c + (Vector2(-34, -26) if home else Vector2(26, 30))
	_spot(world.roadside(gun, 0.85), "bron", "", "Sklep z bronią „U Wujka Stacha”", Color("#c0392b"))
	var cl: Vector2 = world.poi_pos("clinic")
	if cl == Vector2.INF or cl.distance_to(c) > 700.0:
		cl = world.poi_pos("hospital")
	if cl == Vector2.INF or cl.distance_to(c) > 900.0:
		cl = c + Vector2(-22, 30)
	_spot(crowd.door(cl) if crowd != null else world.roadside(cl, 0.8), "clinic", "", "Przychodnia: leczenie za pieniądze", Color("#e8f4f4"))
	if home:
		_spot(act_place("office:0"), "urzad", "", "Urząd: sprawy urzędowe", Color("#8a93a0"))
	_place_discounts()
	_spot(world.roadside(world.station, 0.8), "dworzec", "", "Dworzec PKS: " + CITY[world.region][0], Color("#1f55b5"))
	if home:
		_spot(world.roadside(world.station + Vector2(4, 3), 1.1), "gosc", "", "Tablica: Na gościnnych występach", Color("#e8761f"))
	for q in world.stops:
		_spot(q, "pks", "", "Przystanek", Color("#e8e4da"))
	for pl in world.places:
		if pl[2] != "hamlet":
			var free := true
			for q in world.stops:
				if q.distance_squared_to(pl[1]) < 3600.0:
					free = false
					break
			if free:
				_spot(world.roadside(pl[1], 0.6), "pks", "", "Przystanek: " + pl[0], Color("#e8e4da"))


## Dyskonty i sklepiki stoja tam, gdzie prawdziwe sklepy spozywcze z mapy.
func _place_discounts() -> void:
	var src: Array = world.poi.get("disc", [])
	if src.is_empty():                                       # starsza mapa bez rozpoznanych sieci
		src = world.poi.get("shop", [])
	var n := 0
	for q in src:
		var id: String = Shops.chain_of(q, int(q[0].x * 7.0 + q[0].y * 13.0))
		var p: Vector2 = crowd.door(q[0])
		var clash := false
		for s in spots:
			if s["kind"] != "pks" and s["pos"].distance_squared_to(p) < 1.6:
				clash = true
		if clash:
			p = _free_near(p, 1.8)
		_spot(p, "disc", id, Shops.label(id, p), Color(Shops.CHAINS[id][2]))
		n += 1
		if n >= 160:
			break


## Najblizsze rynku rondo z mapy.
func _rondo() -> Vector2:
	var best: Vector2 = world.center
	var bd := 1e9
	var ids := {}
	for i in world.roads._names.size():
		if (world.roads._names[i] as String).begins_with("Rondo"):
			ids[i] = true
	for i in world.roads.pi.size() / 3:
		if ids.has(world.roads._wn[world.roads.pi[i * 3]]):
			var d: float = world.roads.seg_a(i).distance_to(world.center)
			if d < bd:
				bd = d
				best = world.roads.seg_a(i)
	return best


func _spot(p: Vector2, kind: String, f: String, label: String, col: Color) -> void:
	spots.append({"pos": p, "kind": kind, "fac": f, "label": label})
	if kind == "pks" and _pks_mesh != null:
		_spot_node(p, _pks_mesh)
		return
	var mb := MeshBuilder.new()
	var glow := Color(col.r, col.g, col.b, 0.5)
	match kind:
		"board":
			for sx in [-0.26, 0.26]:
				mb.box(Vector3(sx, 0.22, 0), Vector3(0.035, 0.44, 0.035), Color("#5a4128"))
			mb.box(Vector3(0, 0.34, 0), Vector3(0.58, 0.28, 0.05), Color("#e8e2cf"))
			mb.box(Vector3(0, 0.50, 0), Vector3(0.66, 0.05, 0.16), glow)
			for k in 4:
				mb.box(Vector3(-0.2 + k * 0.13, 0.34, 0.028), Vector3(0.10, 0.12, 0.006), [Color("#f6f3e6"), col, Color("#d8c26a"), Color("#c9d6e0")][k])
			mb.cylinder_y(Vector3(0, 0.008, 0.35), 0.24, 0.006, glow, 0.0, 14)
		"kasa":
			mb.box(Vector3(0, 0.28, 0), Vector3(0.34, 0.56, 0.24), Color("#3b4a40"))
			mb.box(Vector3(0, 0.40, 0.125), Vector3(0.24, 0.16, 0.01), glow)
			mb.box(Vector3(0, 0.575, 0), Vector3(0.36, 0.04, 0.26), col)
		"shop":
			mb.box(Vector3(0, 0.22, 0), Vector3(0.75, 0.44, 0.36), Color("#c9b896"))
			for k in 6:
				mb.box(Vector3(-0.36 + k * 0.145, 0.5, 0.06), Vector3(0.145, 0.03, 0.56), col if k % 2 == 0 else Color("#f2eee2"))
			mb.box(Vector3(0, 0.30, 0.185), Vector3(0.5, 0.12, 0.01), Color(1.0, 0.9, 0.6, 0.5))
		"bron":
			mb.box(Vector3(0, 0.26, 0), Vector3(0.9, 0.52, 0.42), Color("#3b4038"))
			mb.box(Vector3(0, 0.55, 0.04), Vector3(1.0, 0.05, 0.56), col)
			mb.box(Vector3(0, 0.585, 0.04), Vector3(0.62, 0.02, 0.10), Color("#f4f1e6"))
			mb.box(Vector3(0.20, 0.585, 0.13), Vector3(0.10, 0.02, 0.16), Color("#f4f1e6"))
			mb.box(Vector3(0, 0.30, 0.215), Vector3(0.6, 0.16, 0.01), Color(1.0, 0.85, 0.5, 0.5))
		"clinic":
			mb.box(Vector3(0, 0.26, 0), Vector3(0.7, 0.52, 0.3), Color("#f2f4f4"))
			mb.box(Vector3(0, 0.535, 0), Vector3(0.38, 0.03, 0.12), Color(0.85, 0.15, 0.15, 0.6))
			mb.box(Vector3(0, 0.535, 0), Vector3(0.12, 0.031, 0.28), Color(0.85, 0.15, 0.15, 0.6))
			mb.box(Vector3(0, 0.28, 0.155), Vector3(0.4, 0.2, 0.01), Color(0.8, 0.95, 1.0, 0.5))
		"urzad":
			mb.box(Vector3(0, 0.30, 0), Vector3(0.5, 0.60, 0.22), Color("#c9c2b4"))
			mb.box(Vector3(0, 0.42, 0.115), Vector3(0.36, 0.20, 0.01), Color(0.75, 0.9, 1.0, 0.5))
			mb.box(Vector3(0, 0.615, 0), Vector3(0.56, 0.04, 0.28), Color("#c8372d"))
			mb.box(Vector3(0, 0.638, -0.06), Vector3(0.56, 0.01, 0.14), Color("#f4f1e6"))
			mb.cylinder_y(Vector3(0, 0.008, 0.35), 0.24, 0.006, glow, 0.0, 14)
		"disc":
			mb.box(Vector3(-0.42, 0.34, 0), Vector3(0.05, 0.68, 0.05), Color("#7a7d80"))
			mb.box(Vector3(0.42, 0.34, 0), Vector3(0.05, 0.68, 0.05), Color("#7a7d80"))
			mb.box(Vector3(0, 0.70, 0), Vector3(1.24, 0.06, 0.42), Color(col.r, col.g, col.b, 0.7))
			for k in 3:
				mb.box(Vector3(0.62 + k * 0.10, 0.12, 0.12), Vector3(0.05, 0.16, 0.22), Color("#b8bec6"))
		"garage":
			mb.box(Vector3(0, 0.012, 0), Vector3(1.3, 0.008, 1.3), Color("#23272d"))
			for k in 4:
				var a := TAU * k / 4.0
				mb.box(Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.62), Vector3(0.06 + absf(sin(a)) * 1.2, 0.01, 0.06 + absf(cos(a)) * 1.2), glow)
			mb.box(Vector3(0.62, 0.3, -0.62), Vector3(0.05, 0.6, 0.05), Color("#7a7d80"))
			mb.box(Vector3(0.62, 0.62, -0.62), Vector3(0.36, 0.18, 0.05), col)
		"pks":
			mb.cylinder_y(Vector3(0, 0.28, 0), 0.014, 0.56, Color("#8a8d92"), 0.0, 6)
			mb.box(Vector3(0, 0.55, 0), Vector3(0.17, 0.17, 0.02), Color("#1f55b5"))
			mb.box(Vector3(0, 0.55, 0.012), Vector3(0.10, 0.07, 0.006), Color("#f4f4f0"))
		"dworzec":
			mb.box(Vector3(0, 0.62, -0.2), Vector3(2.4, 0.05, 0.75), Color("#d7dbe0"))
			for sx in [-1.1, 0.0, 1.1]:
				mb.cylinder_y(Vector3(sx, 0.31, -0.42), 0.03, 0.62, Color("#7a7d80"), 0.0, 6)
			mb.box(Vector3(0, 0.655, -0.2), Vector3(1.1, 0.03, 0.42), Color(0.12, 0.33, 0.71, 0.7))
			for k in 3:
				mb.box(Vector3(-0.3 + k * 0.3, 0.675, -0.2), Vector3(0.18, 0.01, 0.24), Color("#f4f4f0"))
			mb.box(Vector3(-0.6, 0.12, -0.3), Vector3(0.7, 0.05, 0.2), Color("#8a5a3a"))
			mb.cylinder_y(Vector3(0, 0.008, 0.35), 0.24, 0.006, glow, 0.0, 14)
		"gosc":
			for sx in [-0.26, 0.26]:
				mb.box(Vector3(sx, 0.22, 0), Vector3(0.035, 0.44, 0.035), Color("#5a4128"))
			mb.box(Vector3(0, 0.36, 0), Vector3(0.62, 0.30, 0.05), Color("#f3e3c0"))
			mb.box(Vector3(0, 0.53, 0), Vector3(0.70, 0.05, 0.18), glow)
			mb.box(Vector3(0.05, 0.10, 0.22), Vector3(0.30, 0.18, 0.12), Color("#7a4a2a"))
			mb.cylinder_y(Vector3(0, 0.008, 0.35), 0.24, 0.006, glow, 0.0, 14)
	var mesh := mb.to_mesh()
	if kind == "pks":
		_pks_mesh = mesh
	_spot_node(p, mesh)
	if kind == "disc":                                       # szyld z nazwa sieci
		var l := Label3D.new()
		l.text = label.to_upper()
		l.font = preload("res://fonts/Anton-Regular.ttf")
		l.font_size = 32
		l.pixel_size = minf(0.0100, 1.12 / maxf(1.0, l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x))
		l.outline_size = 0
		l.modulate = Color(Shops.CHAINS[f][3])
		l.position = Vector3(0, 0.735, 0)
		l.rotation.x = -PI * 0.5
		_spot_nodes.back().add_child(l)


func _spot_node(p: Vector2, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = world.obj_mat
	mi.position = Vector3(p.x, 0, p.y)
	mi.visibility_range_end = 120.0
	add_child(mi)
	_spot_nodes.append(mi)


func _build_shadow_layer() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	_shadow_mm = MultiMesh.new()
	_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_mm.mesh = pm
	_shadow_mm.instance_count = 420
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _shadow_mm
	var mat := ShaderMaterial.new()
	mat.shader = SHADOW_SHADER
	_shadow_mat = mat
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-20000, -1, -20000), Vector3(60000, 2, 60000))
	add_child(mmi)


# ------------------------------------------------------------------ pomocnicze
func player_pos() -> Vector2:
	return pcar.pos if pcar != null else player.pos


func resolve(k: String) -> Vector2:
	if k.begins_with("hq:"):
		return hq.get(k.substr(3), world.center)
	if k == "dworzec" or k.begins_with("poi:"):
		return act_place(k)
	return world.roadside(world.place_pos(k), 0.5)


## Miejsce scenki: przed wejsciem do najblizszego sklepu, baru, parku... z mapy danego miasta.
func act_place(k: String) -> Vector2:
	if k == "dworzec":
		return _free_near(world.roadside(world.station, 0.8), 0.6)
	var c: Vector2 = world.center
	if k.begins_with("office:"):                               # N-ty urzad od srodka miasta
		var list := []
		for q in world.poi.get("office", []):
			var far := true
			for o in list:
				if o.distance_to(q[0]) < 12.0:
					far = false
			if far and q[0].distance_to(c) < 700.0:
				list.append(q[0])
		if list.is_empty():
			return world.roadside(c, 0.5)
		var d0: Vector2 = crowd.door(list[int(k.substr(7)) % list.size()])
		return d0 if not world.blocked(d0, 0.2) else _free_near(d0, 1.0)
	if k.begins_with("poi:"):
		var want := k.substr(4)
		for alt in [want, {"drug": "shop", "market": "arcade", "office": "church", "bar": "shop", "park": "school"}.get(want, "shop")]:
			if world.poi_pos(alt) != Vector2.INF and world.poi_pos(alt).distance_to(c) < 900.0:
				c = world.poi_pos(alt)
				break
		var d: Vector2 = crowd.door(c)
		if not world.blocked(d, 0.2):
			return d
	elif k != "Centrum":
		c = world.place_pos(k)
	return world.roadside(c, 0.5)


## Dymek w scence: na zmiane bohater i przypadkowy rozmowca.
func act_say(t: String, i: int, at: Vector2) -> void:
	if i % 2 == 0:
		_act_say = [t, 2.6]
	else:
		var best = null
		for w in crowd.people:
			if w.mode != "ext" and (best == null or w.pos.distance_squared_to(at) < best.pos.distance_squared_to(at)):
				best = w
		if best == null or best.pos.distance_to(at) > 4.0:
			best = crowd.add(_free_near(at + Vector2(0.9, 0.2), 0.6), rng.randi() % 9, "x", "stand")
			best.goal = best.pos
			best.leave = true
			best.spd = 0.1
		best.face = (at - best.pos).normalized()
		events._say(best.pos, t, Color("#15181c"))


func on_act(s: Dictionary) -> void:
	add_wstyd(int(s.get("wstyd", 0)))
	if s.has("drunk"):
		drunk = maxf(drunk, float(s["drunk"]))
		hud.message("Świat zaczyna lekko falować.")
	if s.has("cash"):
		var v := float(s["cash"])
		if v >= 0.0:
			earn(v, player.pos)
		else:                                                  # oplata: czego nie ma w kieszeni, idzie do dlugu
			var got := minf(cash, -v)
			cash -= got
			debt += -v - got
			add_float("%d zł opłaty" % int(v), player.pos, Color("#ffb3a3"), 2.0)
	sfx.play(s.get("snd", "notify"))


const WSTYD := ["Anonimowy", "Kojarzony", "Rozpoznawalny", "Niesławny", "Legenda dworca"]


func wstyd_level() -> int:
	return clampi(0 if wstyd <= 0 else 1 + wstyd / 6, 0, 4)


func add_wstyd(n: int) -> void:
	if n > 0:
		n = int(ceil(n * mod("wstyd", 1.0)))
	if n == 0:
		return
	var l0 := wstyd_level()
	wstyd = maxi(0, wstyd + n)
	add_float("%+d wstydu" % n, player_pos(), Color("#ffb0d0") if n > 0 else Color("#9be58a"), 2.2)
	if wstyd_level() > l0:
		press.hint("wstyd", {"opinia": WSTYD[wstyd_level()]})
		hud.message("Opinia w regionie: %s." % WSTYD[wstyd_level()])


## Kwestia przechodnia zalezna od miejsca, dnia i opinii gracza.
func ped_line() -> String:
	var o := []
	if world.region != "makow":
		o = ["Nie jest pan stąd, co?", "Dworzec? Prosto i w lewo.", "U nas w %s spokój." % CITY[world.region][2]]
		if wstyd_level() >= 2:
			o = ["To ten z Mąkowa!", "Chowaj rower!", "Pan już tu śpiewał, prawda?", "Zamykamy drogerię!"]
	else:
		o = ["Pani, a w %s podobno taniej." % CITY.values()[1 + rng.randi() % 7][2], "PKS odjechał mi sprzed nosa."]
	var e: Dictionary = events.running()
	if not e.is_empty():
		o.append("Idzie pan na %s?" % {"mecz": "mecz", "festyn": "festyn", "jarmark": "jarmark", "wiec": "wiec"}[e["kind"]])
	if day % 7 == 6 and world.region == "makow":
		o.append("Rosół się gotuje, a ja tu stoję.")
	if notorious != null and notorious.on() and rng.randf() < 0.3:
		o.append(["Widział pan? %s znowu w akcji.", "Byle nie trafić na: %s.", "%s? Szkoda słów."][rng.randi() % 3] % NotoriousScript.WHO.values()[rng.randi() % 10]["name"])
	return o[rng.randi() % o.size()]


func rep_of(f: String) -> float:
	return rep.get(f, 0.0)


## Cecha wybranej postaci (heroes.gd) albo wartosc domyslna.
func mod(k: String, def: float) -> float:
	return float(HeroesScript.LIST[hero]["mod"].get(k, def)) if HeroesScript.LIST.has(hero) else def


func hp_max() -> float:
	return mod("hp", 100.0)


func kmh() -> int:
	return int(absf(pcar.speed) * ScaleCfg.METRES_PER_TILE * 3.6 * 0.72) if pcar != null else 0


## Alkohol: chwiejny krok, troche zdrowia dla obszczymurka, promile na kontroli.
func drink(sec: float) -> void:
	drunk = minf(150.0, drunk + sec)
	if mod("booze_hp", 0.0) > 0.0:
		player.hp = minf(hp_max(), player.hp + mod("booze_hp", 0.0))
	sfx.play("gulp")


func _sway() -> float:
	return minf(1.0, drunk / 15.0) * mod("drunk", 1.0)


# ------------------------------------------------------------------ rozmowy
func dialog(d: Dictionary) -> void:
	dlg = d
	state = "dialog"
	mouse_fire = false
	btn_fire = false
	heroes.hold = false
	sfx.voice(hash(d["title"]), player_pos(), true)
	hud.open_dialog()


func dialog_pick(i: int) -> void:
	if state != "dialog" or i < 0 or i >= (dlg["opts"] as Array).size():
		return
	var o: Array = dlg["opts"][i]
	if o.size() > 2 and not o[2]:
		sfx.play("deny")
		return
	sfx.play("click")
	dlg = {}
	state = "play"
	(o[1] as Callable).call()


func in_queue() -> bool:
	return missions.active() and missions.step_data()["t"] == "queue" and missions.st.get("in", false)


func office_open() -> bool:
	var h := clock * 24.0
	return day % 7 < 5 and h >= 7.5 and h < 15.5


## Urzad zamkniety: mozna przeczekac do otwarcia, wiec sprawa nigdy nie utknie.
func office_closed() -> void:
	var wd := day % 7
	var why := "Dziś nieczynne: weekend. Kartka wisi od poniedziałku." if wd >= 5 else "Urząd czynny 7:30 do 15:30. Właśnie nie jest."
	dialog({"title": "Zamknięte", "text": why + " Na schodach siedzi już pierwszy kolejkowicz z termosem.", "col": Color("#8a93a0"), "opts": [
		["Czekaj z termosem do otwarcia", func():
			if clock * 24.0 >= 7.5 or day % 7 >= 5:
				day += 1
			while day % 7 >= 5:
				day += 1
			clock = 7.55 / 24.0
			fade = 1.0
			drunk = 0.0
			events.tick(0.0)
			hud.message("%s, 7:33. Jesteś pierwszy w kolejce. Znaczy, trzeci." % events.DAYS[day % 7].capitalize())
			missions.st["in"] = false],
		["Wrócę później", func(): pass]]})


# ------------------------------------------------------------------ lapowki i kontrole
func bribe_cost() -> int:
	return int((70.0 + 90.0 * heat_level() + debt * 0.01) * mod("bribe", 1.0) / 10.0) * 10


## Funkcjonariusz, ktoremu da sie wcisnac koperte (prewencja i WOR nie biora).
func bribe_target():
	if pcar != null or state != "play" or heat_level() == 0 or heat_level() > 3 or _bribe_cd > 0.0:
		return null
	var best = null
	var bd := 2.2
	for a in actors:
		if a.fac in ["policja", "straz"] and a.state != "ko" and a.pos.distance_to(player.pos) < bd:
			bd = a.pos.distance_to(player.pos)
			best = a
	return best


func bribe_chance() -> float:
	return clampf(0.74 - 0.10 * heat_level() + mod("bribe_p", 0.0) - 0.03 * wstyd_level(), 0.15, 0.95)


func try_bribe() -> void:
	var a = bribe_target()
	if a == null:
		return
	var c := bribe_cost()
	if cash < c:
		hud.message("„%d złotych albo jedziemy”. W kieszeni masz mniej." % c)
		sfx.play("deny")
		_bribe_cd = 3.0
		return
	_bribe_cd = 14.0
	if rng.randf() < bribe_chance():
		cash -= c
		sfx.play("bribe")
		press.hint("koperta")
		calm_law()
		a.speak(["Miłego dnia, obywatelu.", "Niczego nie widziałem.", "Zgubił pan kopertę. O, dziękuję."][rng.randi() % 3], 3.0)
		hud.message("Koperta zmieniła właściciela: %d zł. Służby mają nagle inne pilne sprawy." % c)
	else:
		cash -= c * 0.5
		press.hint("koperta_zla")
		sfx.play("whistle")
		a.speak("Próba przekupstwa? Do protokołu!", 3.0)
		crime(18.0, player.pos)
		add_wstyd(1)


## Sluzby odpuszczaja: dym znika, a ci, ktorzy gonili, wracaja do swoich spraw.
func calm_law() -> void:
	heat = 0.0
	arrest = 0.0
	unseen = 0.0
	for a in actors:
		if a.is_law():
			a.target = null
			a.angry = 0.0
			a.home = a.pos + (a.pos - player_pos()).normalized() * 9.0
	for v in vehicles:
		if v.mode == "block" and v.siren and not v.keep:
			v.mode = "parked"
			v.siren = false


## Punkty karne; po 24 prawo jazdy zostaje w urzedzie.
func add_points(n: int) -> void:
	points += n
	if points >= 24 and not hs.get("nolic", false):
		hs["nolic"] = true
		press.hint("punkty")
		hud.message("%d punkty karne: prawo jazdy zatrzymane. Odzyskasz je w urzędzie, jeśli masz cierpliwość." % points if points == 24 else "Punktów karnych: %d. Prawo jazdy zatrzymane, odzyskasz je w urzędzie, jeśli masz cierpliwość." % points)


func promile() -> float:
	return snappedf(minf(3.4, drunk * 0.024), 0.01)


func traffic_stop() -> void:
	var pm := promile()
	var c := int(clampf(140.0 + pm * 260.0, 140.0, 900.0) * mod("bribe", 1.0) / 10.0) * 10
	dialog({"title": "Kontrola drogowa", "text": "„%s, młodszy aspirant Krawężnik. Kontrola trzeźwości, proszę dmuchać, aż zapiszczy.”" % ("Dzień dobry" if clock > 0.25 and clock < 0.75 else "Dobry wieczór"), "col": Color("#1f55b5"), "opts": [
		["Dmuchaj w alkomat", func():
			sfx.play("breath")
			_breath(pm)],
		["Wręcz kopertę: %d zł" % c, func(): _stop_bribe(c, pm), cash >= c],
		["Gaz do dechy", _stop_flee]]})


func _breath(pm: float) -> void:
	var c := int(clampf(160.0 + pm * 260.0, 160.0, 900.0) * mod("bribe", 1.0) / 10.0) * 10
	if pm >= 0.2:
		press.hint("promile", {"pm": str(pm).replace(".", ",")})
		dialog({"title": "%s promila" % str(pm).replace(".", ","), "text": "„Alkomat poprosił o zakąskę. Auto zostaje, mandat 600 zł, a pan z nami.” Pasażer z zatrzymanego Mikrusa bije ci brawo.", "col": Color("#c8372d"), "opts": [
			["Przyjmij mandat i idź pieszo", func():
				debt += 600.0
				add_points(15)
				var v = pcar
				_leave_car()
				v.own = false
				v.stall = 60.0
				add_wstyd(3)
				sfx.play("ticket")
				hud.message("Mandat 600 zł dopisany do długu, 15 punktów. Wytrzeźwiej, zanim znów siądziesz za kółkiem.")
				save_game()],
			["Wręcz kopertę: %d zł" % c, func(): _stop_bribe(c, pm), cash >= c],
			["Gaz do dechy", _stop_flee]]})
	elif hs.get("nolic", false) and rng.randf() < 0.7:
		dialog({"title": "0,00, ale…", "text": "„Trzeźwy jak niemowlę. Tylko prawo jazdy ma pan zatrzymane za punkty.”", "col": Color("#c8372d"), "opts": [
			["Przyjmij mandat 300 zł", func():
				debt += 300.0
				sfx.play("ticket")
				hud.message("Mandat 300 zł. Sprawę z prawem jazdy załatwisz w urzędzie.")],
			["Wręcz kopertę: %d zł" % c, func(): _stop_bribe(c, pm), cash >= c], ["Gaz do dechy", _stop_flee]]})
	elif not pcar.own and rng.randf() < 0.32 + mod("search", 0.0):
		dialog({"title": "0,00, ale…", "text": "„Trzeźwy. Za to auto figuruje jako zaginione od kwadransa. Zbieg okoliczności?”", "col": Color("#c8372d"), "opts": [
			["To auto kolegi", func():
				if rng.randf() < 0.4:
					hud.message("„Kolega ma na imię Grażyna?” Kiwasz głową. Puścili cię, sami nie wiedzą czemu.")
				else:
					hud.message("„Kolega właśnie dzwoni na komendę.”")
					set_heat_min(2)
					roadlife._end_check()],
			["Wręcz kopertę: %d zł" % c, func(): _stop_bribe(c, pm), cash >= c], ["Gaz do dechy", _stop_flee]]})
	else:
		sfx.play("beep")
		hud.message(["0,00. „Szerokiej drogi i proszę nie wyprzedzać traktora na rondzie.”", "0,00. Aspirant wygląda na zawiedzionego.", "0,00. „Następny!”"][rng.randi() % 3])


func _stop_bribe(c: int, pm: float) -> void:
	cash -= c
	if rng.randf() < clampf(0.78 - pm * 0.10 + mod("bribe_p", 0.0), 0.2, 0.96):
		sfx.play("bribe")
		press.hint("koperta")
		hud.message("„Papiery w porządku.” Żadnych papierów nie było. Koperta: %d zł." % c)
	else:
		sfx.play("whistle")
		press.hint("koperta_zla")
		hud.message("Trafiłeś na jedynego nieprzekupnego w powiecie. Koperta jest teraz dowodem.")
		add_wstyd(1)
		set_heat_min(2)
		roadlife._end_check()


func _stop_flee() -> void:
	hud.message("Silnik ryczy, aspirant gwiżdże, alkomat zostaje w ręku.")
	sfx.play("whistle")
	set_heat_min(3)
	roadlife._end_check()


# ------------------------------------------------------------------ przychodnia
func clinic_cost() -> int:
	return int((220.0 + (hp_max() - player.hp) * 7.0) * mod("clinic", 1.0) / 10.0) * 10


func _clinic() -> void:
	if player.hp > hp_max() - 1.0:
		hud.message("Rejestracja: „Pan jest zdrowy. Proszę przyjść, jak się pogorszy.”")
		return
	var c := clinic_cost()
	dialog({"title": "Przychodnia", "text": "„Na fundusz pierwszy wolny termin jest w marcu. Którego roku, system nie podaje. Prywatnie za pięć minut.”", "col": Color("#3f9a9a"), "opts": [
		["Leczenie prywatne: %d zł" % c, func():
			cash -= c
			player.hp = hp_max()
			recover = 90.0
			drunk = 0.0
			crash = 0.0
			boost = 0.0
			fade = 1.0
			clock += 0.03
			_wrap_day()
			sfx.play("heal")
			hud.message("Zdrowy, ale na zwolnieniu: przez półtorej minuty chodzisz wolniej i bez sprintu."), cash >= c],
		["Czekaj na fundusz do jutra", func():
			player.hp = minf(hp_max(), player.hp + 45.0)
			recover = 40.0
			drunk = 0.0
			fade = 1.0
			day += 1
			clock = 8.2 / 24.0
			events.tick(0.0)
			sfx.play("paper")
			hud.message("Po nocy w poczekalni dostajesz receptę na cierpliwość. +45 zdrowia.")],
		["Samo przejdzie", func(): pass]]})


func heat_level() -> int:
	var l := 0
	for s in HEAT_STEPS:
		if heat >= s:
			l += 1
	return l


func set_heat_min(l: int) -> void:
	if l > 0:
		heat = maxf(heat, HEAT_STEPS[l - 1] + 4.0)
		unseen = 0.0


func crime(v: float, _at: Vector2) -> void:
	if state != "play":
		return
	var l0 := heat_level()
	heat = minf(100.0, heat + v * (1.0 if spotted or heat > 5.0 else 0.75))
	unseen = 0.0
	if heat_level() > l0:
		sfx.play("alert")


func add_rep(f: String, v: float, spread := true) -> void:
	if not rep.has(f):
		return
	rep[f] = clampf(rep[f] + v, -100.0, 100.0)
	if spread and v > 0.0:
		for e in Factions.LIST[f]["foes"]:
			add_rep(e, -v * 0.5, false)
	if absf(v) >= 2.0:
		hud.rep_flash(f)


func earn(v: float, at: Vector2, why := "") -> void:
	cash += v
	add_float("+%d zł%s" % [int(v), "" if why == "" else " (" + why + ")"], at, Color("#9be58a"))


func add_float(t: String, p: Vector2, c: Color, ttl := 1.5) -> void:
	if floats.size() > 14:
		floats.pop_front()
	floats.append({"text": t, "pos": p, "col": c, "t": ttl, "rise": 0.0})


# ------------------------------------------------------------------ tworzenie
func spawn_vehicle(body: int, p: Vector2, a: float, mode: String, f := "", opt := {}):
	var v = VehicleScript.new()
	add_child(v)
	v.setup(self, body, p, a, mode, f, opt)
	vehicles.append(v)
	return v


func remove_vehicle(v) -> void:
	vehicles.erase(v)
	v.queue_free()


func spawn_actor(f: String, p: Vector2, opt := {}):
	var a = ActorScript.new()
	add_child(a)
	a.setup(self, f, p, opt)
	actors.append(a)
	return a


func _free_near(p: Vector2, r := 3.0) -> Vector2:
	for i in 24:
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, r) * (0.3 + i / 24.0)
		if not world.blocked(q, 0.14):
			return q
	return world.find_start(Vector2i(p))


func spawn_fighter(f: String, p: Vector2, opt := {}):
	return spawn_actor(f, _free_near(p, 1.5), opt)


func spawn_fighter_near(f: String, opt := {}) -> void:
	var p := _ring(view_h * 1.1 + 2.0, view_h * 1.1 + 7.0, true)
	if p != Vector2.INF:
		var a = spawn_actor(f, p, opt)
		a.angry = 60.0


func count_mission_foes() -> int:
	var n := 0
	for a in actors:
		if a.mission and a.state != "ko":
			n += 1
	return n


func release_mission_foes() -> void:
	for a in actors:
		a.mission = false


func spawn_mission_item(p: Vector2, _nm: String) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = _item_mesh
	mi.material_override = world.obj_mat
	mi.position = Vector3(p.x, 0.02, p.y)
	add_child(mi)
	return {"pos": p, "node": mi}


func spawn_prop(p: Vector2, nm: String) -> Dictionary:
	var mb := MeshBuilder.new()
	match nm:
		"głośnik":
			mb.box(Vector3(0, 0.24, 0), Vector3(0.24, 0.48, 0.22), Color("#1c1d20"))
			mb.cylinder_y(Vector3(0, 0.485, 0), 0.08, 0.01, Color("#8a8d92"), 0.0, 10)
			mb.box(Vector3(0, 0.3, 0.115), Vector3(0.16, 0.16, 0.01), Color("#e8651f"))
		"mikrofalówka":
			mb.box(Vector3(0, 0.12, 0), Vector3(0.36, 0.24, 0.26), Color("#e8e8e4"))
			mb.box(Vector3(-0.04, 0.12, 0.132), Vector3(0.22, 0.16, 0.01), Color(0.9, 0.8, 0.4, 0.5))
		"plastikowy flaming":
			mb.cylinder_y(Vector3(0, 0.12, 0), 0.01, 0.24, Color("#8a8d92"), 0.0, 5)
			mb.sphere(Vector3(0, 0.28, 0), Vector3(0.08, 0.07, 0.13), Color("#f08ab0"), 0.0, 8, 5)
			mb.box(Vector3(0, 0.40, -0.12), Vector3(0.025, 0.2, 0.025), Color("#f08ab0"))
			mb.box(Vector3(0, 0.50, -0.15), Vector3(0.04, 0.04, 0.09), Color("#f08ab0"))
		"pryzma kruszywa":
			mb.frustum(0.0, 0.34, [-0.4, 0.4, -0.4, 0.4], [-0.06, 0.06, -0.06, 0.06], Color("#8f8a80"), Color("#a8a297"))
		_:
			mb.box(Vector3(0, 0.26, 0), Vector3(0.26, 0.52, 0.16), Color("#6f8a78"))
			mb.box(Vector3(0, 0.34, 0.085), Vector3(0.10, 0.10, 0.01), Color("#f0c400"))
	mb.cylinder_y(Vector3(0, 0.01, 0), 0.38, 0.006, Color(1.0, 0.35, 0.2, 0.5), 0.0, 14)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = world.obj_mat
	mi.position = Vector3(p.x, 0.0, p.y)
	add_child(mi)
	var d := {"pos": p, "hp": 45.0, "node": mi, "name": nm}
	props.append(d)
	return d


func remove_prop(p: Dictionary) -> void:
	if props.has(p):
		props.erase(p)
		p["node"].queue_free()


func hurt_prop(p: Dictionary, d: float) -> void:
	if p["hp"] <= 0.0:
		return
	p["hp"] -= d
	fx.spark_burst(p["pos"], 5, 3.0)
	if p["hp"] <= 0.0:
		sfx.at("crash", p["pos"], 0.8)
		fx.smoke_puff(p["pos"], 0.4, 1.4, 1.2)
		fx.spark_burst(p["pos"], 14, 5.0)
		crime(3.0, p["pos"])
		remove_prop(p)


## Losowy wolny punkt w pierscieniu wokol gracza. road_ok: czy moze byc na jezdni.
func _ring(lo: float, hi: float, road_ok := false) -> Vector2:
	for n in 40:
		var p := player_pos() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(lo, hi)
		if world.blocked(p, 0.2) or (not road_ok and world.is_road_at(p)):
			continue
		return p
	return Vector2.INF


# ------------------------------------------------------------------ rezyser: zaludnianie okolicy
func _director(initial := false) -> void:
	var pp := player_pos()
	var town := pp.distance_to(world.center) < 420.0
	var near: float = world.nearest_place(pp)[1]
	var urban := town or near < 90.0
	var view := view_h * 1.05 + 2.0
	var lo := 4.0 if initial else view
	var cars := 0
	var parked := 0
	var chase := 0
	for v in vehicles:
		match v.mode:
			"traffic":
				cars += 1
			"parked", "block":
				parked += 1
			"chase":
				chase += 1
	var peds := 0
	for a in actors:
		if a.fac == "ped" and a.star == "":
			peds += 1
	var dark := night_cur > 0.6
	var hh := clock * 24.0
	var rush := 4 if day % 7 < 5 and ((hh > 6.5 and hh < 8.5) or (hh > 14.5 and hh < 17.5)) else 0
	if cars < (7 if dark else 14 + rush) - (0 if town else 6):
		_spawn_traffic(maxf(lo, 6.0), 40.0)
	if urban and parked < 9:
		_spawn_parked(lo, 34.0)
	if urban and peds < (3 if dark else 7) - (0 if town else 3):
		var p := _ring(lo, 28.0)
		if p != Vector2.INF:
			var u: int = world.under_at(p)
			if u == 1 or u == 2 or u == 3 or (u == 5 and world._near_building(p)):
				spawn_actor("ped", p)
	for f in Factions.ORDER:
		if not hq.has(f):
			continue
		var L: Dictionary = Factions.LIST[f]
		var d: float = pp.distance_to(hq[f])
		if d < float(L["turf"]):
			var n := 0
			for a in actors:
				if a.fac == f and not a.mission:
					n += 1
			if n < (8 if L["beh"] == "thief" else 6) and rng.randf() < (1.0 if initial else 0.25):
				var c: Vector2 = hq[f] if rng.randf() < 0.6 else pp
				var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 14.0)
				if (q.distance_to(pp) > lo) and q.distance_to(pp) < 40.0 and not world.blocked(q, 0.2) and not world.is_road_at(q):
					spawn_actor(f, q)
			break
	if world.region != "makow" and wstyd_level() >= 3 and urban and rng.randf() < 0.004:
		var q := _ring(view, 24.0)
		if q != Vector2.INF:
			var a = spawn_actor("lokalsi", q)
			a.angry = 25.0
			a.speak("To ten z Mąkowa!", 3.0)
	# sprzatanie daleko od gracza
	for a in actors.duplicate():
		var d: float = a.pos.distance_to(pp)
		if (a.state == "ko" and a.timer <= 0.0) or (d > 46.0 and not a.mission) or d > 110.0:
			if a.mission and a.state != "ko":
				a.pos = _free_near(missions.target if missions.target != Vector2.INF else a.home, 4.0)
				continue
			actors.erase(a)
			a.queue_free()
	for v in vehicles.duplicate():
		if v == pcar or v.keep:
			continue
		var d: float = v.pos.distance_to(pp)
		if d > (62.0 if v.mode == "chase" else 50.0) or (v.mode == "wreck" and v.idle_t > 25.0 and d > view):
			remove_vehicle(v)


func _spawn_traffic(lo: float, hi: float) -> void:
	for t in 12:
		var p := player_pos() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(lo, hi)
		var r: Dictionary = world.roads.nearest(p, 7.0)
		if r.is_empty() or world.roads.kind(r["way"]) > 5 or (r["p"] as Vector2).distance_to(player_pos()) < lo:
			continue
		if world.roads.closed.has(world.roads.ekey(r["a"], r["b"])):
			continue
		var ok := true
		for v in vehicles:
			if v.pos.distance_to(r["p"]) < 3.0:
				ok = false
				break
		if not ok:
			continue
		var far: bool = world.nearest_place(p)[1] > 90.0 and p.distance_to(world.center) > 420.0
		var body := Cars.pick(rng, clock * 24.0, day % 7, far, rain)
		if world.roads.kind(r["way"]) >= 3 and world.nearest_place(p)[1] < 200.0 and rng.randf() < 0.14:
			body = 37 if far and clock > 0.3 and clock < 0.85 and rng.randf() < 0.3 else 9
		var f := ""
		var opt := {}
		for q in Factions.ORDER:
			if hq.has(q) and rng.randf() < 0.05 and hq[q].distance_to(p) < 160.0:
				f = q
				body = Factions.LIST[q]["car"]
				break
		if f == "" and not far and rng.randf() < 0.05:
			opt = notorious.rich_ride()
			body = opt.get("body", body)
		var v = spawn_vehicle(body, r["p"], 0.0, "traffic", f, opt)
		v.start_traffic(r, rng.randf() < 0.5)
		if v.star != "":
			v.rush = 1.45
		v.siren = body == 33 and rng.randf() < 0.35
		return


func _spawn_parked(lo: float, hi: float) -> void:
	for t in 8:
		var p := player_pos() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(lo, hi)
		var r: Dictionary = world.roads.nearest(p, 6.0)
		if r.is_empty():
			continue
		var k: int = world.roads.kind(r["way"])
		if k < 3 or k > 6:
			continue
		var d: Vector2 = r["dir"]
		var q: Vector2 = r["p"] + Vector2(-d.y, d.x) * (world.roads.width(r["way"]) * 0.5 + 0.05) * (1.0 if rng.randf() < 0.5 else -1.0)
		if q.distance_to(player_pos()) < lo:
			continue
		var ok := true
		for c in [q, q + d * 0.7, q - d * 0.7, q + d.orthogonal() * 0.35, q - d.orthogonal() * 0.35]:
			if world.is_solid_at(c):
				ok = false
		for v in vehicles:
			if v.pos.distance_to(q) < 2.0:
				ok = false
		if roadlife.in_works(q):
			ok = false
		if ok:
			spawn_vehicle(Cars.pick_parked(rng), q, d.angle() + (PI if rng.randf() < 0.5 else 0.0), "parked")
			return


# ------------------------------------------------------------------ sluzby
func _law(dt: float) -> void:
	var lv := heat_level()
	spotted = false
	var pp := player_pos()
	for a in actors:
		if a.is_law() and a.state != "ko" and a.pos.distance_squared_to(pp) < 200.0 and world.los(a.pos, pp):
			spotted = true
			break
	if not spotted:
		for v in vehicles:
			if v.mode == "chase" and Factions.LAW.has(v.fac) and v.pos.distance_squared_to(pp) < 260.0:
				spotted = true
				break
	if spotted:
		unseen = 0.0
	else:
		unseen += dt
	if unseen > 6.0:
		heat = maxf(0.0, heat - mod("cool", 1.0) * dt * (3.6 + maxf(0.0, unseen - 14.0) * 0.4))
	elif heat < HEAT_STEPS[0]:
		heat = maxf(0.0, heat - dt * 0.5)
	if lv == 0:
		for v in vehicles:
			if v.mode == "chase" and Factions.LAW.has(v.fac):
				v.mode = "traffic"
				v.siren = false
				var r: Dictionary = world.roads.nearest(v.pos, 12.0)
				if r.is_empty():
					v.mode = "parked"
				else:
					var pos0: Vector2 = v.pos
					var a0: float = v.ang
					v.start_traffic(r, (r["dir"] as Vector2).dot(v.dir) > 0.0)
					v.pos = pos0
					v.ang = a0
		arrest = 0.0
		return
	_law_t -= dt
	if _law_t <= 0.0:
		_law_t = [9.0, 8.0, 6.0, 5.0, 4.5, 4.0][lv]
		var n := 0
		for v in vehicles:
			if (v.mode == "chase" or v.mode == "block") and Factions.LAW.has(v.fac):
				n += 1
		if n < [0, 1, 2, 4, 5, 5][lv]:
			var f: String = [["straz"], ["straz"], ["policja", "policja", "straz"], ["policja"], ["policja", "prewencja"], ["prewencja", "wor", "policja"]][lv].pick_random()
			if lv >= 3 and pcar != null and pcar.vel.length() > 3.0 and rng.randf() < 0.4:
				_roadblock(f)
			else:
				_spawn_chaser(f)
	# zatrzymanie
	var held := false
	if pcar == null:
		for a in actors:
			if a.is_law() and a.state != "ko" and a.stun <= 0.0 and a.stone <= 0.0 and a.pos.distance_to(player.pos) < 0.5:
				held = true
				break
	arrest = arrest + dt if held else maxf(0.0, arrest - dt * 1.5)
	if arrest > 1.5:
		_down("dolek")


## Przekroczenie granicy gminy: Straz Gminna nie ma tu juz nic do powiedzenia, policja owszem.
func _cross_border(g: int) -> void:
	gmina = g
	if g <= 0:
		return
	var q: Array = world.gminas[g]
	hud.border_show("Gmina " + q[0], "" if q[1] == "" else "miasto na prawach powiatu" if q[1] == q[0] else "powiat " + q[1])
	if heat_level() > 0:
		var n := 0
		for v in vehicles:
			if v.fac == "straz" and v.mode in ["chase", "block"]:
				v.mode = "parked"
				v.siren = false
				v.crew = 0
				n += 1
		for a in actors:
			if a.fac == "straz" and a.state != "ko":
				a.state = "flee"
				a.timer = 4.0
				n += 1
		if heat_level() <= 2:
			heat = minf(heat, HEAT_STEPS[0] - 1.0)
			hud.message("Straż Gminna zawraca na granicy gminy. To już nie ich teren.")
		elif n > 0:
			hud.message("Straż odpuszcza na granicy gminy. Policja nie.")


func _spawn_chaser(f: String) -> void:
	for t in 30:
		var p := player_pos() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22.0, 40.0)
		var r: Dictionary = world.roads.nearest(p, 8.0)
		if r.is_empty() or (r["p"] as Vector2).distance_to(player_pos()) < 18.0 or world.roads.kind(r["way"]) > 5:
			continue
		var dr: Vector2 = r["dir"]
		var fwd := dr.dot(player_pos() - r["p"]) > 0.0
		var v = spawn_vehicle(Factions.info(f)["car"], r["p"], (dr if fwd else -dr).angle(), "chase", f)
		v.siren = Factions.LAW.has(f)
		v.crew = 3 if f == "prewencja" else 2
		v.vel = v.dir * 4.0
		return


func _roadblock(f: String) -> void:
	var ahead: Vector2 = pcar.pos + pcar.vel.normalized() * rng.randf_range(24.0, 32.0)
	var r: Dictionary = world.roads.nearest(ahead, 9.0)
	if r.is_empty() or world.roads.kind(r["way"]) > 4:
		_spawn_chaser(f)
		return
	var d: Vector2 = r["dir"]
	var n := Vector2(-d.y, d.x)
	for s in [-1.0, 1.0]:
		var q: Vector2 = r["p"] + n * s * 0.55
		if world.is_solid_at(q):
			continue
		var v = spawn_vehicle(Factions.info(f)["car"], q, n.angle() + s * 0.25, "block", f)
		v.siren = true
		spawn_actor(f, _free_near(q - d * s * 0.8, 0.8))


## Zaloga wysiada z wozu poscigowego.
func disembark(v) -> void:
	v.mode = "parked"
	v.vel = Vector2.ZERO
	for i in v.crew:
		var a = spawn_actor(v.fac, _free_near(v.pos + v.perp() * (0.45 if i % 2 == 0 else -0.45), 0.6))
		a.angry = 30.0
		if missions.active() and v.keep:
			a.mission = true
	v.crew = 0


## Kierowca ucieka z plonacego auta.
func bail_out(v) -> void:
	var was: String = v.mode
	if was == "chase":
		disembark(v)
	elif was == "traffic":
		v.mode = "parked"
		var a = spawn_actor("ped" if v.fac == "" else v.fac, _free_near(v.pos + v.perp() * 0.5, 0.6), notorious.opt(v.star))
		v.star = ""
		a.alarm(v.pos, 2.0)


func on_vehicle_exploded(v) -> void:
	stats["boom"] += 1
	if v.pos.distance_to(player_pos()) < 25.0:
		press.hint("wybuch", {}, v.pos)
	crowd.alarm(v.pos, 16.0)
	combat.blast(v.pos, 2.0, 70.0, null)
	if v == pcar:
		_leave_car()
		hurt_player(75.0, v.pos, null)
	if state == "play":
		crime(5.0, v.pos)


# ------------------------------------------------------------------ gracz
func hurt_player(d: float, from: Vector2, _by) -> void:
	if state != "play":
		return
	if pcar != null:
		pcar.damage(d * 0.8, null)
		return
	var ab := minf(player.armor, d * 0.7)
	player.armor -= ab
	player.hp -= d - ab
	player.hit_by(from, 0.0, minf(d * 0.004, 0.2))
	shake = maxf(shake, clampf(d * 0.012, 0.05, 0.4))
	hud.hurt_flash()
	if player.hp <= 0.0:
		_down("sor")


func _down(kind: String) -> void:
	if state != "play":
		return
	state = "down"
	press.hint(kind)
	down_kind = kind
	down_t = 4.2
	sfx.play("down")
	if missions.active():
		missions.fail("Zlecenie przepadło")
	if pcar != null:
		pcar.mode = "parked"
		_leave_car()
	player.ch.rotation.x = -PI * 0.5 if kind == "sor" else 0.0
	player.ch.position.y = 0.07 if kind == "sor" else 0.0


func _revive() -> void:
	player.ch.rotation.x = 0.0
	player.ch.position.y = 0.0
	var c: Vector2 = world.poi_pos("hospital" if down_kind == "sor" else "police")
	if c == Vector2.INF:
		c = world.poi_pos("clinic")
	if c == Vector2.INF or c.distance_to(world.center) > 900.0:
		c = world.center
	var fee := minf(cash, 120.0 if down_kind == "sor" else maxf(150.0, cash * 0.12))
	cash -= fee
	if down_kind == "dolek":
		player.ammo = Weapons.START.duplicate()
		player.weapon = "piesci"
	player.pos = world.roadside(c, 0.8)
	drunk = 0.0
	player.hp = hp_max()
	boost = 0.0
	crash = 0.0
	recover = 30.0 if down_kind == "sor" else 0.0
	player.stun = 0.0
	player.foam = 0.0
	player._sync()
	heat = 0.0
	arrest = 0.0
	_teleport_cleanup()
	state = "play"
	save_game()


func _teleport_cleanup() -> void:
	for a in actors:
		a.queue_free()
	actors.clear()
	for v in vehicles.duplicate():
		if not v.keep:
			remove_vehicle(v)
	combat.clear()
	crowd.clear()
	for e in events.today:
		events._stop(e)
	cam_pos = player.pos
	world.build_all_near(player.pos)
	flow.valid = false
	flow.start(player.pos)
	flow.step(100000, player.pos)
	for i in 60:
		_director(true)
	events.tick(0.0)
	crowd.manage(true)
	gmina = world.gmina_at(player.pos)
	place = ""


## Zmiana obszaru: nowe miasto z wlasna mapa.
func load_region(id: String, at := Vector2.INF) -> void:
	for v in vehicles.duplicate():
		remove_vehicle(v)
	for q in pickups:
		q["node"].queue_free()
	pickups.clear()
	floats.clear()
	events.reset()
	heroes.clear()
	notorious.clear()
	roadlife.reset()
	world.set_region(id)
	_place_spots()
	hud.region_changed()
	if at != Vector2.INF:
		player.pos = world.find_start(Vector2i(at))
	elif id == "makow" and state != "play":
		player.pos = world.find_start(Vector2i(world.place_pos("Rynek")))
	else:
		player.pos = _free_near(world.roadside(world.station, 0.9), 0.8)
	player._sync()
	_teleport_cleanup()


# ------------------------------------------------------------------ autobus miedzy miastami
func bus_fare(id: String) -> int:
	var d: Dictionary = BusRideScript.info(routes, world.region, id)
	return int(round((4.0 + float(d["km"]) * 0.42)))


func bus_to(id: String) -> void:
	if state == "bus" or id == world.region:
		return
	if missions.active() and not missions.cur.get("guest", false):
		hud.message("Najpierw skończ zlecenie „%s” albo je porzuć (K). Kierowca nie czeka." % missions.cur["title"])
		state = "play"
		sfx.play("deny")
		return
	var fare := bus_fare(id)
	if cash < fare and debt < 1e12:                        # bez pieniedzy tez da sie wrocic: bilet dopisuja do dlugu
		debt += fare - cash
		hud.message("Brakowało na bilet. Różnicę dopisano do długu.")
		cash = 0.0
	else:
		cash -= fare
	state = "bus"
	fade = 1.0
	sfx.play("bus")
	sfx.engine(true)
	sfx._rad.stop()
	ride = BusRideScript.new()
	add_child(ride)
	ride.setup(self, world.region, id, routes)


func _bus_tick(dt: float) -> void:
	clock += ride.km / 55.0 / 24.0 * dt / 17.0
	_wrap_day()
	night_cur = move_toward(night_cur, _night_target(), dt * 0.4)
	world.set_night(night_cur)
	fade = maxf(0.0, fade - dt * 1.2)
	ride.tick(dt)
	sun.pause()
	postfx.set_sun(cam, false, night_cur)
	sfx.engine_rpm(0.55 + 0.1 * sin(time * 0.7), 0.5)
	time += dt
	if ride.done():
		_bus_arrive()


func bus_skip() -> void:
	if state == "bus":
		_bus_arrive()


func _bus_arrive() -> void:
	var id: String = ride.to_id
	ride.queue_free()
	ride = null
	sfx.engine(false)
	cam.current = true
	state = "play"
	load_region(id)
	if id != "makow":
		press.hint("przyjazd")
	fade = 1.0
	hud.headline(CITY[id][0], "Dworzec. %s, godzina %02d:%02d. %s" % [events.DAYS[day % 7].capitalize(), int(clock * 24.0), int(fposmod(clock * 24.0, 1.0) * 60.0), "Dom, słodki dom." if id == "makow" else "Tu nikt cię nie zna. Na razie." if wstyd_level() < 2 else "Na dworcu wisi twoje zdjęcie."])
	save_game()


func _wrap_day() -> void:
	if clock >= 1.0:
		clock -= 1.0
		day += 1


func near_vehicle():
	var best = null
	var bd := 0.75
	for v in vehicles:
		if v.mode == "wreck" or v.burn > 0.0:
			continue
		var rel: Vector2 = player.pos - v.pos
		var dx := maxf(0.0, absf(rel.dot(v.dir)) - v.length * 0.5)
		var dy := maxf(0.0, absf(rel.dot(v.perp())) - v.width * 0.5)
		var d := Vector2(dx, dy).length()
		if d < bd:
			bd = d
			best = v
	return best


func enter_vehicle(v) -> void:
	var was: String = v.mode
	if v.vel.length() > 5.5:
		add_float("Za szybko jedzie!", player.pos, Color("#ffd2a0"))
		return
	match was:
		"traffic":
			var a = spawn_actor("ped" if v.fac == "" else v.fac, _free_near(v.pos - v.perp() * 0.5, 0.5), notorious.opt(v.star))
			if v.star != "":
				notorious.on_car_taken(v)
				a.sd["pcd"] = 30.0
			elif v.fac != "":
				a.angry = 20.0
				add_rep(v.fac, -6.0)
			elif rng.randf() < 0.25:
				a.speak("Oddawaj furę!", 2.5)
				a.alarm(v.pos, 0.3)
			else:
				a.alarm(player.pos, 1.5)
				a.speak(["Moje auto!", "Złodziej!", "Kredyt mam na to!"][rng.randi() % 3], 2.5)
			crime(6.0 * mod("steal", 1.0), v.pos)
			stats["stolen"] += 1
			press.hint("fura" if v.star != "" else "kradziez", {"auto": v.car_name, "n": stats["stolen"]}, v.pos)
		"chase", "block":
			if v.crew > 0 and was == "chase":
				disembark(v)
			crime(16.0, v.pos)
			stats["stolen"] += 1
		"flee":
			return
		"parked":
			if not v.keep and not v.own:
				crime(2.5 * mod("steal", 1.0), v.pos)
				stats["stolen"] += 1
				press.hint("fura" if v.star != "" else "kradziez", {"auto": v.car_name, "n": stats["stolen"]}, v.pos)
				if v.star != "":
					notorious.on_car_taken(v)
				if rng.randf() < 0.3:
					sfx.at("horn", v.pos, 0.7)
	v.mode = "player"
	v.star = ""
	v.rush = 1.0
	v.siren = false
	v.stall = 0.0
	pcar = v
	player.visible = Cars.two_wheels(v.body)
	sfx.play("door")
	sfx.engine(true)
	hud.car_name(v.car_name)


func _leave_car() -> void:
	var v = pcar
	pcar = null
	player.visible = true
	sfx.engine(false)
	var out: Vector2 = v.pos
	for o in [-v.perp() * (v.width * 0.5 + 0.2), v.perp() * (v.width * 0.5 + 0.2), v.dir * (v.length * 0.5 + 0.2), -v.dir * (v.length * 0.5 + 0.2)]:
		if not world.blocked(v.pos + o, player.RADIUS):
			out = v.pos + o
			break
	player.pos = out
	player.facing = v.dir
	player._sync()
	if v.mode == "player":
		v.mode = "parked"


func use() -> void:
	if state != "play":
		return
	if pcar != null:
		var g := near_spot(1.6)
		if not g.is_empty() and g["kind"] == "garage" and pcar.vel.length() < 2.5 and (heat > 0.0 or pcar.hp < pcar.hp_max * 0.95 or mod("sell", 0.0) > 0.0):
			_garage_menu()
			return
		if pcar.vel.length() > 6.0:
			player.pos = pcar.pos
			_leave_car()
			player.stun = 0.8
			hurt_player(12.0, player.pos - player.facing, null)
		else:
			_leave_car()
			sfx.play("door")
		return
	var s := near_spot(0.95)
	if not s.is_empty() and s["kind"] != "garage":
		_interact(s)
		return
	var who = notorious.near()
	if who != null:
		notorious.talk(who)
		return
	var v = near_vehicle()
	if v != null:
		enter_vehicle(v)


func near_spot(r: float) -> Dictionary:
	var p := player_pos()
	for s in spots:
		if absf(s["pos"].x - p.x) < r and p.distance_to(s["pos"]) < r:
			return s
	return {}


## Cena, jaka warsztat da za auto (tylko handlarz i jumkarz maja takie znajomosci).
func sell_price() -> int:
	var base := Cars.price(pcar.body, pcar.brand)
	return int(base * (0.35 + 0.65 * pcar.hp / pcar.hp_max) * mod("sell", 0.0) * (1.0 if pcar.own else 0.6) / 10.0) * 10


func _garage_menu() -> void:
	var c := int(GARAGE_COST * mod("garage", 1.0))
	var o := [["Naprawa i nowy lakier: %d zł" % c, _garage, cash >= c and not Cars.two_wheels(pcar.body)]]
	if mod("sell", 0.0) > 0.0 and not pcar.keep:
		var p := sell_price()
		o.append(["Sprzedaj od ręki: +%d zł" % p, func():
			var v = pcar
			_leave_car()
			remove_vehicle(v)
			earn(p, player.pos, "sprzedane")
			sfx.play("cash")
			press.hint("sprzedaz", {"auto": v.car_name, "kwota": p})
			hud.message(["„Stan kolekcjonerski”, mówisz. „Kolekcja rdzy”, mówi mechanik i płaci.", "Umowa na serwetce, serwetka w ogniu, pieniądze w kieszeni."][rng.randi() % 2])])
	o.append(["Nic, tylko zaparkowałem", func(): pass])
	dialog({"title": "Warsztat", "text": "„Co my tu mamy… %s. Panie, kto to panu spawał?”" % pcar.car_name, "col": Color("#3f7fd0"), "opts": o})


func _garage() -> void:
	cash -= int(GARAGE_COST * mod("garage", 1.0))
	pcar.hp = pcar.hp_max
	pcar.burn = 0.0
	pcar.foam = 0.0
	pcar.vel = Vector2.ZERO
	var paint := Color.html(Cars.COLORS[rng.randi() % Cars.COLORS.size()]) if Cars.info(pcar.body)["c"] != "slu" else Color(0, 0, 0, 0)
	var m: Dictionary = Cars.build(pcar.body, rng, paint, {"brand": pcar.brand})
	pcar.mesh_i.mesh = m["mesh"]
	SunMapScript.remesh(pcar.mesh_i)
	heat = 0.0
	fade = 1.0
	sfx.play("spray")
	press.hint("lakier", {"auto": pcar.car_name})
	hud.message("Nowy lakier, nowe życie. Służby szukają już innego auta.")


func _interact(s: Dictionary) -> void:
	match s["kind"]:
		"board":
			var f: String = s["fac"]
			if missions.active():
				hud.message("Masz już zlecenie: „%s”. Skończ je albo porzuć (klawisz K)." % missions.cur["title"])
				return
			var m: Dictionary = missions.offer(f)
			var need: int = missions.need(m["tier"])
			if rep_of(f) < need:
				hud.message("%s: „%s” dopiero przy szacunie %d. Masz %d. %s" % [Factions.LIST[f]["name"], m["title"], need, int(rep_of(f)),
					"Zaszkodź ich wrogom albo wykonuj zlecenia." if rep_of(f) > -15 else "Najpierw przestań ich denerwować."])
				sfx.play("deny")
				return
			missions.start(m)
		"kasa":
			if debt <= 0.0:
				if not missions.done.has("fin") and _allies() >= 3 and not missions.active():
					missions.start(missions.LIST.back())
				else:
					hud.message("Dług spłacony. Naczelnik Odsetka podobno źle sypia%s." % ("" if _allies() >= 3 else ". Zdobądź 50 szacunu u trzech frakcji i wróć tu"))
				return
			var pay := minf(cash, debt)
			if pay < 1.0:
				hud.message("Kasa przyjmuje tylko pieniądze. Zostało %s zł długu." % hud.fmt(debt))
				sfx.play("deny")
				return
			cash -= pay
			debt -= pay
			if pay >= 50.0:
				press.hint("splata" if debt > 0.5 else "bezdlugu", {"kwota": hud.fmt(pay)})
			sfx.play("cash")
			hud.message("Wpłacono %s zł. Zostało %s zł." % [hud.fmt(pay), hud.fmt(debt)] if debt > 0.5 else "Dług spłacony! Windykacja zostaje z niczym.")
			if debt <= 0.5:
				debt = 0.0
			save_game()
		"shop":
			shop_kind = "kram"
			state = "shop"
		"bron":
			shop_kind = "bron"
			state = "shop"
			sfx.play("doorbell")
		"clinic":
			_clinic()
		"disc":
			var C: Array = Shops.CHAINS[s["fac"]]
			if not Shops.is_open(s["fac"], clock * 24.0, day % 7):
				hud.message("%s: zamknięte. %s" % [s["label"], "Niedziela niehandlowa. Chleb trzeba było kupić wczoraj." if day % 7 == 6 else "Czynne %d:%02d do %d:%02d." % [int(C[4]), int(fposmod(C[4], 1.0) * 60), int(C[5]), int(fposmod(C[5], 1.0) * 60)]])
				sfx.play("deny")
				return
			shop_kind = "disc:" + s["fac"]
			shop_name = s["label"]
			state = "shop"
			sfx.play("slide")
		"urzad":
			if missions.active():
				hud.message("Masz już zlecenie: „%s”. Skończ je albo porzuć (klawisz K)." % missions.cur["title"])
			else:
				missions.start(missions.offer_office())
				sfx.play("ticket")
		"dworzec":
			if heat_level() > 0:
				hud.message("Kierowca PKS nie zabiera ludzi, za którymi jadą służby.")
			else:
				hud.map_mode = "bus"
				state = "map"
		"gosc":
			if missions.active():
				hud.message("Masz już zlecenie: „%s”. Skończ je albo porzuć (klawisz K)." % missions.cur["title"])
			else:
				missions.start(missions.offer_guest())
		"demo":
			notorious.demo_dialog()
		"food":
			_buy_food(s)
		"loteria":
			if cash < 10.0:
				hud.message("Los kosztuje 10 zł.")
				sfx.play("deny")
				return
			cash -= 10.0
			var r := rng.randf()
			if r < 0.08:
				earn(120.0, player.pos, "główna wygrana")
			elif r < 0.35:
				player.armor = maxf(player.armor, 60.0)
				hud.message("Fant: kamizelka odblaskowa z podpisem sołtysa.")
			else:
				hud.message(["Fant: wazon. Tłucze się w kieszeni.", "Fant: kalendarz z zeszłego roku.", "Fant: uścisk dłoni organizatora.", "Pusty los, ale z życzeniami."][rng.randi() % 4])
			sfx.play("coin")
		"mowa":
			if s.get("used", false):
				hud.message("Już przemawiałeś. Mównica stygnie.")
				return
			s["used"] = true
			_act_say = [["Mam dziurę w chodniku i w budżecie!", "Obiecuję wszystko, a potem zobaczymy!", "Kto pożyczy sześć dych?!"][rng.randi() % 3], 3.0]
			add_rep(s["fac"], 5.0)
			press.hint("mowa", {}, player.pos)
			for w in crowd.people:
				if w.own == "ev:wiec":
					w.cheer = 1.0
					w.t = 2.5
			sfx.play("shout")
		"pks":
			if heat_level() > 0:
				hud.message("Kierowca PKS nie zabiera ludzi, za którymi jadą służby.")
			else:
				hud.map_mode = "pks"
				state = "map"


func _buy_food(s: Dictionary) -> void:
	var cost := int((s["label"] as String).get_slice(", ", 1))
	if cash < cost:
		sfx.play("deny")
		return
	cash -= cost
	player.hp = minf(hp_max(), player.hp + 35.0)
	sfx.play("chew")
	add_float("Smacznego! +35 zdrowia", player.pos, Color("#ff9a9a"))
	sfx.play("pick")


## Gol strzelony przez gracza na meczu, na ktorym nikt go nie zaprosil.
func on_player_goal(e: Dictionary) -> void:
	add_float("Gol z trybun!", player.pos, Color("#ffe066"), 2.5)
	press.hint("gol", {}, player.pos)
	if not e["hero"]:
		e["hero"] = true
		earn(80.0, player.pos + Vector2(0, 0.6), "zrzutka kibiców")
		add_wstyd(1)


func _allies() -> int:
	var n := 0
	for f in rep:
		if rep[f] >= 50.0:
			n += 1
	return n


func buy(id: String) -> void:
	if shop_kind.begins_with("disc:"):
		_buy_good(id)
		return
	if id == "podprowadz":
		return
	var cost := 0
	if id == "apteczka":
		cost = 60
	elif id == "kamizelka":
		cost = 200
	else:
		cost = Weapons.price(id, player.ammo.has(id))
	if cash < cost:
		sfx.play("deny")
		return
	cash -= cost
	sfx.play("cash")
	if id == "apteczka":
		player.hp = hp_max()
	elif id == "kamizelka":
		player.armor = 100.0
	else:
		var first: bool = not player.ammo.has(id)
		give(id, 1.0)
		if first:
			press.hint("bron", {"bron": Weapons.LIST[id]["name"]})
			player.weapon = id


## Zakupy w dyskoncie. Jumkarz moze tez cos podprowadzic.
func _buy_good(id: String) -> void:
	var ch := shop_kind.substr(5)
	if id == "podprowadz":
		if rng.randf() < 0.68:
			player.hp = minf(hp_max(), player.hp + 25.0)
			earn(rng.randi_range(8, 30), player.pos, "z półki")
			sfx.play("steal")
			crime(0.8, player.pos)
		else:
			state = "play"
			sfx.play("alert")
			crime(14.0, player.pos)
			add_wstyd(1)
			press.hint("sklep")
			hud.message("Bramka zapiszczała na cały dyskont. Ochroniarz odłożył krzyżówkę.")
		return
	for g in Shops.goods(ch, day):
		if g[0] != id:
			continue
		if cash < g[2]:
			sfx.play("deny")
			return
		cash -= g[2]
		sfx.play("scan")
		match id:
			"piwo":
				drink(18.0)
			"malpka":
				drink(32.0)
			"wino":
				drink(26.0)
				player.stamina = 1.0
			"energetyk":
				hs["energy"] = 40.0
				sfx.play("gulp")
			"kawa":
				drunk = maxf(0.0, drunk - 45.0)
				sfx.play("gulp")
			"kamizelka_r":
				player.armor = maxf(player.armor, 30.0)
			_:
				player.hp = minf(hp_max(), player.hp + {"bulka": 15.0, "hotdog": 25.0, "kurczak": 60.0, "zupka": 10.0, "pierogi_m": 30.0, "plastry": 35.0}.get(id, 10.0))
				sfx.play("chew")


func give(id: String, k := 1.0) -> void:
	player.ammo[id] = int(player.ammo.get(id, 0) + ceil(Weapons.LIST[id]["box"] * k))


func pks_to(p: Vector2, nm: String) -> void:
	if cash < PKS_COST:
		hud.message("Bilet kosztuje %d zł." % PKS_COST)
		sfx.play("deny")
		return
	cash -= PKS_COST
	player.pos = _free_near(world.roadside(p, 0.9), 0.6)
	player._sync()
	fade = 1.0
	clock += 0.02
	_wrap_day()
	_teleport_cleanup()
	state = "play"
	sfx.play("bus")
	hud.message("PKS: %s. Bilet %d zł, kierowca nie wydaje reszty." % [nm, PKS_COST])


## Atak. held = przycisk trzymany (bronie ciagle).
func attack() -> void:
	if state != "play" or player.stun > 0.0:
		return
	var wid: String = player.weapon
	if player.cd > 0.0:
		return
	var w: Dictionary = Weapons.LIST[wid]
	if pcar != null and not (w["kind"] in ["hitscan", "sticky", "rocket", "chain", "homing", "foam", "jar", "throw", "shout"]):
		return
	if player.ammo.get(wid, 0) == 0:
		player.cd = 0.3
		sfx.play("deny")
		next_weapon(1)
		return
	player.cd = w["cd"] * (1.25 if pcar != null else 1.0)
	var from := player_pos()
	var look: Vector2 = player.facing if pcar == null else pcar.dir      # na linii ciosu lub strzalu tlum staje sie prawdziwymi postaciami
	if mouse_fire and not touch:
		look = (_mouse_world() - from).normalized()
	for k in range(1, mini(9, int(w["range"]) + 2)):
		crowd.promote_near(from + look * k * 0.9, 0.7, 2)
	var dir: Vector2 = player.facing if pcar == null else pcar.dir
	if mouse_fire and not touch:
		dir = (_mouse_world() - from).normalized()
		aim_dir = combat.assist(from, dir, w["range"]) if dir.length() > 0.5 else player.facing
		if aim_dir.dot(dir) < 0.95:
			aim_dir = dir
	else:
		aim_dir = combat.assist(from, dir, w["range"])
		if pcar != null and aim_dir == dir:
			for a in actors:
				if a.state != "ko" and a.hostile() and a.pos.distance_to(from) < w["range"]:
					aim_dir = (a.pos - from).normalized()
					break
	if pcar == null:
		player.facing = aim_dir
	else:
		from += aim_dir * (pcar.length * 0.5 + 0.1)
	if combat.fire(player, wid, from, aim_dir) and player.ammo[wid] > 0:
		player.ammo[wid] -= 1
	stats["shots"] += 1
	if wid in Weapons.LOUD:
		if stats["shots"] % 7 == 0:
			press.hint("strzaly", {"bron": w["name"], "n": stats["shots"]}, player_pos(), 0.6)
		crowd.alarm(from, 11.0)
		for a in actors:
			if a.fac == "ped" and a.pos.distance_to(from) < 8.0:
				a.alarm(from, 1.0)
			elif a.fac == "pss" and a.pos.distance_to(from) < 9.0 and rng.randf() < 0.05:
				add_rep("pss", -1.0, false)
				a.speak("CISZEJ!!!", 1.5)
		crime(0.45, from)


func next_weapon(step: int) -> void:
	var own := []
	for id in Weapons.ORDER:
		if player.ammo.has(id) and player.ammo[id] != 0:
			own.append(id)
	if own.is_empty():
		own = ["piesci"]
	var i := own.find(player.weapon)
	player.weapon = own[posmod(i + step, own.size())]
	sfx.play("click")
	hud.weapon_flash()


# ------------------------------------------------------------------ zdarzenia
func rouse(f: String, at: Vector2) -> void:
	add_rep(f, -1.2, false)
	for a in actors:
		if a.fac == f and a.state != "ko" and a.pos.distance_to(at) < 7.0:
			a.angry = maxf(a.angry, 10.0)


func on_ko(a, by) -> void:
	missions.on_ko(a)
	sfx.at("ko", a.pos, 0.7)
	if a.loot > 0.0:
		_drop(a.pos + Vector2(rng.randf_range(-0.2, 0.2), 0.15), "cash", a.loot)
	if rng.randf() < 0.30 and player.ammo.get(a.weapon, -1) >= 0:
		_drop(a.pos + Vector2(0.25, -0.1), a.weapon, 0.4)
	if by != player:
		return
	stats["ko"] += 1
	if a.star != "":
		notorious.on_ko(a)
		press.hint("nokaut_znany", {"kto": a.label}, a.pos)
		crime(3.0, a.pos)
	elif a.fac == "ped":
		press.hint("nokaut", {}, a.pos)
		crime(8.0, a.pos)
	elif a.is_law():
		press.hint("nokaut_sluzby", {}, a.pos)
		crime(12.0, a.pos)
	elif Factions.LIST.has(a.fac):
		if a.fac != "windyk" and not a.mission:
			press.hint("nokaut_frakcja", {"frakcja": Factions.LIST[a.fac]["name"]}, a.pos, 0.8)
		if a.fac != "windyk":
			add_rep(a.fac, -3.0, false)
			for f in Factions.ORDER:
				if (Factions.LIST[f]["foes"] as Array).has(a.fac):
					add_rep(f, 1.5, false)
		crime(1.5, a.pos)


func on_debt_touch(a) -> void:
	var take := minf(cash, 20.0 + debt * 0.05)
	if take > 1.0:
		cash -= take
		debt = maxf(0.0, debt - take * 0.5)
		add_float("Zajęcie gotówki: −%d zł" % int(take), player.pos, Color("#ff8a6e"), 2.0)
	else:
		debt += 40.0
		add_float("Opłata za wezwanie: +40 zł długu", player.pos, Color("#ff8a6e"), 2.0)
	hurt_player(6.0, a.pos, a)
	a.state = "flee"
	a.timer = 3.5


func on_theft(a) -> void:
	var take := minf(cash, rng.randf_range(20.0, 70.0))
	hurt_player(4.0, a.pos, a)
	if take >= 1.0:
		cash -= take
		a.loot += take * 1.2
		add_float("Krasnal zabrał %d zł!" % int(take), player.pos, Color("#ff8a6e"), 1.6)
	a.state = "flee"
	a.timer = 5.0
	a.angry = 0.0


func on_mission_won(m: Dictionary) -> void:
	stats["missions"] += 1
	cash += m["pay"]
	press.hint("finał" if m["id"] == "fin" else "urzad" if m.get("office", false) else "wystep" if m.get("guest", false) else "zlecenie",
		{"tytul": m["title"], "kwota": hud.fmt(m["pay"]), "frakcja": Factions.LIST[m["fac"]]["name"] if Factions.LIST.has(m["fac"]) else "Zleceniodawca"})
	if m.get("office", false):
		var extra := ""
		if m.get("clear", "") == "points":
			points = 0
			hs.erase("nolic")
			extra = "  ·  prawo jazdy wraca"
		elif m.get("clear", "") == "debt":
			var cut := minf(debt, 300.0 + debt * 0.25)
			debt -= cut
			extra = "  ·  umorzono %s zł długu" % hud.fmt(cut)
		hud.headline("Sprawa załatwiona", "„%s”%s%s" % [m["title"], "  ·  +%s zł" % hud.fmt(m["pay"]) if m["pay"] > 0 else "", extra])
		sfx.play("win")
		save_game()
		return
	if m.get("guest", false):
		hud.headline("Występ zakończony", "„%s”  ·  +%s zł  ·  opinia: %s" % [m["title"], hud.fmt(m["pay"]), WSTYD[wstyd_level()]])
		sfx.play("win")
		save_game()
		return
	if m["fac"] != "":
		add_rep(m["fac"], [0, 16, 20, 26][clampi(m["tier"], 0, 3)] if not m.get("again", false) else 7)
	if m["id"] == "fin":
		hud.headline("Teczka zamknięta", "Naczelnik Odsetka przeszedł na emeryturę. Mąków może spać, przynajmniej do poniedziałku. Dziękujemy za grę! Możesz dalej jeździć.")
	else:
		hud.headline("Zlecenie wykonane", "„%s”  ·  +%s zł%s" % [m["title"], hud.fmt(m["pay"]), "  ·  szacun u: " + Factions.LIST[m["fac"]]["name"] if m["fac"] != "" else ""])
	sfx.play("win")
	save_game()


func on_mission_failed(m: Dictionary, why: String) -> void:
	press.hint("porazka", {"tytul": m["title"]})
	if m["fac"] != "":
		add_rep(m["fac"], -3.0, false)
	hud.headline("Zlecenie przepadło", "„%s”  ·  %s" % [m["title"], why])
	sfx.play("fail")


func _drop(p: Vector2, kind: String, amount: float, ttl := 40.0) -> void:
	if pickups.size() > 40:
		pickups[0]["node"].queue_free()
		pickups.pop_front()
	var mi := MeshInstance3D.new()
	mi.mesh = _coin_mesh if kind == "cash" else _crate_mesh
	mi.material_override = world.obj_mat
	mi.scale = Vector3.ONE * (0.6 if kind == "cash" else 1.0)
	add_child(mi)
	pickups.append({"pos": p, "kind": kind, "n": amount, "t": ttl, "node": mi})


func _update_pickups(dt: float) -> void:
	_crate_t -= dt
	if _crate_t <= 0.0:
		_crate_t = 3.0
		var n := 0
		for q in pickups:
			if q["t"] > 900.0:
				n += 1
				if (q["pos"] as Vector2).distance_to(player_pos()) > 60.0:
					q["t"] = 0.0
		if n < 5 and world.nearest_place(player_pos())[1] < 320.0:
			var p := _ring(9.0, 34.0)
			if p != Vector2.INF and world.under_at(p) != 4 and world.under_at(p) != 6:
				var k := "apteczka" if rng.randf() < 0.6 else "kamizelka"
				var own: Array = player.ammo.keys().filter(func(q): return player.ammo[q] >= 0)
				if not own.is_empty() and rng.randf() < 0.5:       # amunicja, ale tylko do posiadanych broni
					k = own[rng.randi() % own.size()]
				_drop(p, k, 0.6, 9999.0)
	var pp := player_pos()
	var reach := 0.42 if pcar == null else 0.75
	for i in range(pickups.size() - 1, -1, -1):
		var q: Dictionary = pickups[i]
		q["t"] -= dt
		var p: Vector2 = q["pos"]
		var nd: Node3D = q["node"]
		nd.position = Vector3(p.x, 0.12 + sin(time * 4.0 + p.x) * 0.03 if q["kind"] == "cash" else 0.0, p.y)
		nd.rotation.y += dt * (3.0 if q["kind"] == "cash" else 0.8)
		var gone: bool = q["t"] <= 0.0
		if not gone and p.distance_to(pp) < reach and (pcar == null or q["kind"] == "cash"):
			gone = true
			match q["kind"]:
				"cash":
					earn(int(q["n"]), p)
					sfx.play("coin")
				"apteczka":
					player.hp = minf(hp_max(), player.hp + 60.0)
					add_float("Oscypek regeneracyjny", p, Color("#ff9a9a"))
					sfx.play("pick")
				"kamizelka":
					player.armor = 100.0
					add_float("Kamizelka odblaskowa", p, Color("#9ad0ff"))
					sfx.play("pick")
				_:
					var first: bool = not player.ammo.has(q["kind"])
					give(q["kind"], q["n"])
					add_float(Weapons.LIST[q["kind"]]["name"], p, Color("#ffe066"))
					if first:
						player.weapon = q["kind"]
						hud.message("%s: %s" % [Weapons.LIST[q["kind"]]["name"], Weapons.LIST[q["kind"]]["info"]])
						hud.weapon_flash()
					sfx.play("pick")
		if gone:
			nd.queue_free()
			pickups.remove_at(i)


# ------------------------------------------------------------------ zderzenia pojazdow
func _collide(dt: float) -> void:
	var n := vehicles.size()
	for i in n:
		var a = vehicles[i]
		for j in range(i + 1, n):
			var b = vehicles[j]
			var rr: float = (a.length + b.length) * 0.5
			if a.pos.distance_squared_to(b.pos) > rr * rr:
				continue
			_pair(a, b)
	for v in vehicles:
		var sp: float = v.vel.length()
		if sp < 1.3:
			continue
		for a in actors:
			if a.state == "ko" or not v.overlaps(a.pos, a.radius * 0.7):
				continue
			if v.mode == "chase" and a.fac == v.fac:
				a.push += v.perp() * 0.8
				continue
			var by = player if v == pcar or v.thrown > 0.0 else null
			if sp > 2.6 or v.thrown > 0.0:
				a.hurt(sp * 7.5, v.pos - v.vel.normalized(), by, minf(sp * 0.28, 2.2))
				a.stun = maxf(a.stun, 0.8)
				sfx.at("thud", a.pos, 0.7)
				v.vel *= 0.93
				if by != null and a.state == "ko":
					add_float(["Plask!", "Hop na maskę!", "Pieszy: 0"][rng.randi() % 3], a.pos, Color("#ffd2a0"), 1.0)
			else:
				a.push += v.vel * dt * 2.0
				a.alarm(v.pos, 0.3)
		if pcar == null and state == "play" and v.overlaps(player.pos, player.RADIUS * 0.7):
			if sp > 2.4:
				hurt_player(sp * 4.2, v.pos - v.vel.normalized(), null)
				player.stun = maxf(player.stun, 0.5)
				var np: Vector2 = player.pos + v.vel.normalized() * 0.5
				if not world.blocked(np, player.RADIUS):
					player.pos = np
				v.vel *= 0.5
			else:
				var o: Vector2 = (player.pos - v.pos).normalized() * 0.04
				if not world.blocked(player.pos + o, player.RADIUS):
					player.pos += o


func _pair(a, b) -> void:
	var ra: float = a.width * 0.54
	var rb: float = b.width * 0.54
	var best := 0.0
	var bn := Vector2.ZERO
	var at := Vector2.ZERO
	for sa in [-1.0, -0.33, 0.33, 1.0]:
		var ca: Vector2 = a.pos + a.dir * sa * (a.length * 0.5 - ra)
		for sb in [-1.0, -0.33, 0.33, 1.0]:
			var cb: Vector2 = b.pos + b.dir * sb * (b.length * 0.5 - rb)
			var o := cb - ca
			var pen: float = ra + rb - o.length()
			if pen > best:
				best = pen
				bn = o.normalized() if o.length() > 0.001 else Vector2.RIGHT
				at = (ca + cb) * 0.5
	if best <= 0.0:
		return
	var ma: float = a.mass()
	var mb: float = b.mass()
	var k := mb / (ma + mb)
	var pa: Vector2 = a.pos - bn * best * k
	var pb: Vector2 = b.pos + bn * best * (1.0 - k)
	if not world.is_solid_at(pa):
		a.pos = pa
	if not world.is_solid_at(pb):
		b.pos = pb
	var rv: float = (a.vel - b.vel).dot(bn)
	if rv > 0.0:
		var imp := rv * 1.25 / (1.0 / ma + 1.0 / mb)
		a.vel -= bn * imp / ma
		b.vel += bn * imp / mb
		if rv > 1.8:
			var who = player if a == pcar or b == pcar or a.thrown > 0.0 or b.thrown > 0.0 else null
			var dmg := (rv - 1.8) * 4.5
			a.damage(dmg * k * 1.6 * (2.0 if b.thrown > 0.0 else 1.0), who if a != pcar else null)
			b.damage(dmg * (1.0 - k) * 1.6 * (2.0 if a.thrown > 0.0 else 1.0), who if b != pcar else null)
			if at.distance_squared_to(cam_pos) < 700.0:
				fx.spark_burst(at, 6, 3.5)
				sfx.at("crash", at, clampf(rv / 9.0, 0.25, 1.0))
			if a == pcar or b == pcar:
				shake = maxf(shake, clampf(rv * 0.05, 0.05, 0.4))


# ------------------------------------------------------------------ wejscie
func _mouse_world() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(m)
	var d := cam.project_ray_normal(m)
	var q := o + d * (o.y / maxf(-d.y, 0.001))
	return Vector2(q.x, q.z)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMagnifyGesture:
		zoom = clampf(zoom / ev.factor, 0.6, 1.8)
		return
	if ev is InputEventScreenTouch:
		touch = true
		if ev.pressed:
			if state in ["menu", "pause", "map", "shop", "bus", "dialog"]:
				hud.click(ev.position)
			elif state == "play" and hud.press_rect.has_point(ev.position):
				press.dismiss()
			elif state == "play" and ev.position.x < get_viewport().get_visible_rect().size.x * 0.5:
				joy_active = true
				joy_idx = ev.index
				joy_origin = ev.position
				joy_pos = ev.position
		elif ev.index == joy_idx:
			joy_active = false
		return
	if ev is InputEventScreenDrag:
		if ev.index == joy_idx:
			joy_pos = ev.position
		return
	if ev is InputEventMouseButton:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if state in ["menu", "pause", "map", "shop", "bus", "dialog"] and ev.pressed:
				hud.click(ev.position)
			else:
				mouse_fire = ev.pressed and state == "play"
		elif ev.pressed and state == "map" and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			hud.map_wheel(1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			next_weapon(-1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			next_weapon(1)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if (state == "menu" or state == "pause" or state == "dialog") and not ev.keycode in [KEY_ESCAPE, KEY_P, KEY_BACK]:
			hud.key(ev.keycode)
			return
		match ev.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				if state == "map":
					hud.map_wheel(1)
				zoom = clampf(zoom / 1.15, 0.6, 1.8)
			KEY_MINUS, KEY_KP_SUBTRACT:
				if state == "map":
					hud.map_wheel(-1)
				zoom = clampf(zoom * 1.15, 0.6, 1.8)
			KEY_ENTER, KEY_KP_ENTER:
				use()
			KEY_E, KEY_F:
				if state == "bus":
					bus_skip()
				elif state == "shop" or state == "map":
					state = "play"
				else:
					use()
			KEY_Q:
				next_weapon(-1)
			KEY_TAB:
				next_weapon(1)
			KEY_M:
				toggle_map()
			KEY_N:
				clock += 0.125
				_wrap_day()
			KEY_R:
				sfx.next_radio()
			KEY_H:
				horn()
			KEY_G:
				if state == "play":
					opp_press()
			KEY_B:
				if state == "play":
					try_bribe()
			KEY_T:
				press.dismiss()
			KEY_K:
				if missions.active():
					missions.fail("Porzucone")
			KEY_ESCAPE, KEY_P, KEY_BACK:
				_back()
			_:
				if state == "shop" and ev.keycode >= KEY_1 and ev.keycode <= KEY_9:
					hud.shop_key(ev.keycode - KEY_1)


## Klawisz G: bombonierka w kolejce albo zdolnosc postaci.
func opp_press() -> void:
	if in_queue():
		missions.gift()
	else:
		heroes.press()


func horn() -> void:
	if pcar != null:
		sfx.at("horn", pcar.pos, 0.8)
		for a in actors:
			if a.fac == "ped" and a.pos.distance_to(pcar.pos) < 3.5:
				a.alarm(pcar.pos, 0.2)
			elif a.fac == "pss" and a.pos.distance_to(pcar.pos) < 6.0:
				add_rep("pss", -1.0, false)
				a.angry = 5.0


func toggle_map() -> void:
	if state == "map":
		state = "play"
	elif state == "play":
		hud.map_mode = "map"
		state = "map"


func _read_dir() -> Vector2:
	if _autoplay > 0.0:
		return _auto_dir
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		d.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		d.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		d.y += 1.0
	return d.limit_length(1.0)


func _joy() -> Vector2:
	if not joy_active:
		return Vector2.ZERO
	var v := joy_pos - joy_origin
	return v.normalized() if v.length() > 14.0 else Vector2.ZERO


func _drive(dt: float) -> void:
	if Cars.two_wheels(pcar.body):                            # jezdziec na hulajnodze albo rowerze
		player.pos = pcar.pos
		player.facing = pcar.dir
		player.position = Vector3(pcar.pos.x, 0.03, pcar.pos.y)
		player.ch.face(pcar.dir, dt, 30.0)
		player.ch.animate(1.2 if pcar.body == 14 and absf(pcar.speed) > 0.4 else 0.0, dt)
	var thr := 0.0
	var steer := 0.0
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	var j := _joy()
	if j != Vector2.ZERO:                                   # dotyk: jedz w strone galki
		var da := angle_difference(pcar.ang, j.angle())
		if absf(da) > 2.3 and pcar.speed < 2.0:
			thr = -0.9
			steer = -signf(da)
		else:
			thr = clampf(1.0 - absf(da) * 0.35, 0.3, 1.0)
			steer = clampf(da * 2.2, -1.0, 1.0)
		hand = btn_sprint
	else:
		var d := _read_dir()
		thr = -d.y
		steer = d.x
	if drunk > 0.0:
		steer = clampf(steer + sin(time * 1.3) * 0.7 * _sway(), -1.0, 1.0)
		if randf() < dt * 0.25:
			crime(3.0, pcar.pos)
	var sp0: float = absf(pcar.speed)
	pcar.physics(dt, thr, steer, hand)
	if Cars.two_wheels(pcar.body) and sp0 - absf(pcar.speed) > 2.4:      # lot przez kierownice
		var v = pcar
		_leave_car()
		player.stun = 0.7
		hurt_player(8.0 + sp0 * 3.0, player.pos + player.facing, null)
		v.vel = Vector2.ZERO
		sfx.play("thud")
		return
	sfx.engine_rpm(absf(pcar.speed) / float(pcar.spec[0]), absf(thr))
	player.pos = pcar.pos


# ------------------------------------------------------------------ petla
func start_game() -> void:
	if state == "play":
		return
	state = "play"
	sfx.play("notify")
	if stats["missions"] == 0 and played < 5.0 and _demo == "":
		hud.headline("Szara Strefa", "Masz %s zł długu i sześć dych w kieszeni. Weź zlecenie z tablicy ogłoszeń: strzałka pokaże najbliższą. Dług rośnie powoli i donikąd się nie spieszy." % hud.fmt(debt))


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_frames += 1
	_fps_acc += delta
	for k in _steps:
		if _autoplay > 0.0:
			_autoplay_step(dt)
		if state == "bus":
			_bus_tick(dt)
		elif state != "pause" and state != "map" and state != "shop" and state != "dialog":
			_update(dt)
	hud.size = get_viewport().get_visible_rect().size
	hud.queue_redraw()
	if _shot == "" and _autoplay <= 0.0:
		_quality(delta)
	var limit := 40 if _demo == "" else 26
	if _shot != "" and _autoplay <= 0.0 and _frames >= limit:
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit(0)
	elif _autoplay > 0.0 and time >= _autoplay:
		if _shot != "":
			get_viewport().get_texture().get_image().save_png(_shot)
		var stuck: bool = pcar == null and world.blocked(player.pos, player.RADIUS * 0.8)
		var ok: bool = not stuck and vehicles.size() > 0 and actors.size() > 0
		print("STAT czas=%.0f gotowka=%d dlug=%d dym=%d postacie=%d pojazdy=%d nokauty=%d kradzieze=%d wybuchy=%d strzaly=%d chunki=%d klatka_ms=%.2f" % [
			time, cash, debt, heat_level(), actors.size(), vehicles.size(), stats["ko"], stats["stolen"], stats["boom"], stats["shots"], world.chunk_count(), _fps_acc * 1000.0 / _frames / _steps])
		if not ok:
			print("BLAD symulacji: gracz w scianie=%s" % stuck)
		get_tree().quit(0 if ok else 1)


## Plynnosc przed ostroscia: gdy przez kilka sekund brakuje klatek, obraz 3D liczy sie w nizszej rozdzielczosci (HUD zostaje ostry).
func _quality(delta: float) -> void:
	_slow_t = _slow_t + delta if delta > 1.0 / 36.0 else maxf(0.0, _slow_t - delta * 0.5)
	if _slow_t > 2.5 and time > 3.0:
		_slow_t = 0.0
		var vp := get_viewport()
		if sun.mode < 0 and (sun.level == 2 or sun.level == 1 and vp.scaling_3d_scale < 0.7):
			sun.set_level(sun.level - 1)              # najpierw lzejsze cienie, potem nizsza rozdzielczosc
		elif vp.scaling_3d_scale > 0.5:
			vp.scaling_3d_scale = maxf(0.5, vp.scaling_3d_scale - 0.15)
		elif vp.msaa_3d != Viewport.MSAA_DISABLED:
			vp.msaa_3d = Viewport.MSAA_DISABLED


func _night_target() -> float:
	# 0 dzien, 0.5 zmierzch, 1 noc
	var h := clock * 24.0
	if h < 4.5 or h > 21.5:
		return 1.0
	if h < 7.0:
		return 1.0 - (h - 4.5) / 2.5
	if h > 18.0:
		return (h - 18.0) / 3.5
	return 0.0


func _update(dt: float) -> void:
	time += dt
	if _demo == "" and state != "menu":
		clock += dt / DAY_LEN
		_wrap_day()
		rain_t -= dt
		if rain_t <= 0.0:
			rain_target = 1.0 if rain_target < 0.5 and rng.randf() < 0.55 else 0.0
			rain_t = rng.randf_range(50.0, 110.0) if rain_target > 0.5 else rng.randf_range(100.0, 260.0)
	rain = move_toward(rain, rain_target, dt * 0.15)
	night_cur = move_toward(night_cur, _night_target(), dt * 0.4)
	world.set_night(night_cur)
	world.road_mat.set_shader_parameter("wetness", clampf(0.18 + rain, 0.0, 1.0))
	postfx.set_night(night_cur)
	if state == "play":
		_play(dt)
	else:
		player.ch.animate(0.0, dt)
		if state == "down":
			down_t -= dt
			if down_t <= 0.0:
				fade = 1.0
				_revive()
	for a in actors.duplicate():
		if is_instance_valid(a):
			a.tick(dt)
	for v in vehicles.duplicate():
		if is_instance_valid(v) and vehicles.has(v):
			v.tick(dt)
	_collide(dt)
	combat.tick(dt)
	crowd.tick(dt)
	events.tick(dt)
	notorious.tick(dt)
	press.tick(dt)
	if not _act_say.is_empty():
		_act_say[1] -= dt
		if _act_say[1] <= 0.0:
			_act_say = []
	drunk = maxf(0.0, drunk - dt)
	_dir_t -= dt
	if _dir_t <= 0.0:
		_dir_t = 0.12
		_director()
	flow.step(700, player_pos())
	for i in range(floats.size() - 1, -1, -1):
		floats[i]["t"] -= dt
		floats[i]["rise"] += dt
		if floats[i]["t"] <= 0.0:
			floats.remove_at(i)
	shake = maxf(0.0, shake - dt * 1.2)
	fade = maxf(0.0, fade - dt * 1.2)
	fx.tick(dt)
	sfx.tick(dt)
	_update_camera(dt)
	_update_lights(dt)
	_update_shadows()
	_update_sun()
	world.update_chunks(cam_pos, 4.0)
	world.tree_mat.set_shader_parameter("fade_pos", Vector3(player_pos().x, 0, player_pos().y))


func _play(dt: float) -> void:
	played += dt
	var g: int = world.gmina_at(player_pos())
	if g != gmina and g > 0:
		_cross_border(g)
	if pcar != null:
		player.cd = maxf(0.0, player.cd - dt)
		_drive(dt)
	else:
		var d := _joy()
		if d == Vector2.ZERO:
			d = _read_dir()
		if drunk > 0.0 and d != Vector2.ZERO:              # nogi maja wlasne zdanie
			d = d.rotated(sin(time * 1.7) * 0.75 * _sway())
		var v0: Vector2 = player.pos
		player.tick(dt, d, Input.is_physical_key_pressed(KEY_SHIFT) or btn_sprint)
		for v in vehicles:
			if v.overlaps(player.pos, player.RADIUS * 0.6) and not v.overlaps(v0, player.RADIUS * 0.6):
				player.pos = v0
				player._sync()
				break
	if mouse_fire or btn_fire or (pcar == null and Input.is_physical_key_pressed(KEY_SPACE)) or Input.is_physical_key_pressed(KEY_X) or Input.is_physical_key_pressed(KEY_CTRL):
		attack()
	heroes.tick(dt)
	roadlife.tick(dt)
	_bribe_cd = maxf(0.0, _bribe_cd - dt)
	for k in ["energy", "charge"]:
		if hs.get(k, 0.0) > 0.0:
			hs[k] = maxf(0.0, hs[k] - dt)
	if _cd_day != day:                                        # nowy dzien: dostawa towaru
		_cd_day = day
		hs["stash"] = maxi(6, int(hs.get("stash", 0)))
	_breath_t -= dt                                          # zadyszka, bicie serca, czkawka po trunku
	if _breath_t <= 0.0:
		_breath_t = 1.6
		if player.hp < 25.0:
			sfx.play("heart", 0.6)
		elif pcar == null and player.stamina < 0.25:
			sfx.play("pant", 0.45)
		elif drunk > 8.0 and rng.randf() < 0.12:
			sfx.play("burp", 0.5)
	if boost > 0.0:
		boost -= dt
		if boost <= 0.0:
			crash = 18.0
			player.hp = maxf(10.0, player.hp - 10.0)
			hud.message("Zjazd. Nogi z waty, w głowie szum, a zdrowia mniej.")
			sfx.play("heart")
	crash = maxf(0.0, crash - dt)
	recover = maxf(0.0, recover - dt)
	var k_all := (1.45 if boost > 0.0 else 1.0) * (0.65 if crash > 0.0 else 1.0) * (0.60 if recover > 0.0 else 1.0)
	player.k_walk = mod("walk", 1.0) * k_all
	player.k_run = (mod("run", 1.0) if recover <= 0.0 else 0.62) * k_all
	player.k_stam = mod("stam", 1.0) * (6.0 if boost > 0.0 or hs.get("energy", 0.0) > 0.0 else 1.0)
	missions.tick(dt)
	_law(dt)
	_update_pickups(dt)
	if debt > 0.0:
		debt *= 1.0 + INTEREST / 60.0 * dt
		_wind_t -= dt
		if _wind_t <= 0.0:
			_wind_t = rng.randf_range(170.0, 260.0) * clampf(1.2 - debt / 12000.0, 0.45, 1.2)
			if not missions.active() or rng.randf() < 0.35:
				if pcar != null and pcar.vel.length() > 3.0:
					_spawn_chaser("windyk")
				else:
					for i in 2:
						spawn_fighter_near("windyk")
				hud.message("Windykacja Totalna jest w pobliżu. Zostało ci %s zł długu." % hud.fmt(debt))
	_hud_t -= dt
	if _hud_t <= 0.0:
		_hud_t = 0.4
		_where()
	_save_t -= dt
	if _save_t <= 0.0:
		_save_t = 30.0
		save_game()


func _where() -> void:
	var pp := player_pos()
	var r: Dictionary = world.roads.nearest(pp, 4.0)
	var s: String = world.roads.way_name(r["way"]) if not r.is_empty() else ""
	if s != "" and not (s.begins_with("DK") or s.begins_with("DW") or s.begins_with("Rondo") or s == "Rynek" or s[0].is_valid_int()):
		s = "ul. " + s
	if s != "" and s[0].is_valid_int() and s.length() < 4:
		s = "DK" + s
	street = s
	var best := ""
	var bd := 26.0
	for L in world.labels:
		var d: float = pp.distance_to(L[1])
		if d < bd:
			bd = d
			best = L[0]
	if best == "":
		var np: Array = world.nearest_place(pp)
		if np[1] < 70.0:
			best = np[0]
		elif pp.distance_to(world.center) < 330.0:
			best = CITY[world.region][0]
	if best != place:
		place = best
		if best != "":
			hud.sign_show(best)


func _update_camera(dt: float) -> void:
	var target := player_pos()
	var want := 6.8 * zoom
	if pcar != null:
		var sp: float = pcar.vel.length()
		target += pcar.vel * 0.42
		want = lerpf(9.5, 19.0, clampf(sp / 11.0, 0.0, 1.0)) * zoom
	else:
		target += player.facing * minf(player.speed_now * 0.3, 1.0)
	view_h = lerpf(view_h, want, minf(1.0, dt * 1.8))
	cam_pos = cam_pos.lerp(target, minf(1.0, dt * (6.0 if pcar == null else 5.0)))
	var off := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 0.35
	cam.position = Vector3(cam_pos.x + off.x, CAM_HEIGHT, cam_pos.y + off.y)
	if drunk > 0.0:
		cam.rotation_degrees = Vector3(-90, 0, sin(time * 0.9) * 9.0 * _sway())
		cam.position.x += sin(time * 1.1) * 0.5 * _sway()
	elif cam.rotation_degrees.z != 0.0:
		cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.fov = rad_to_deg(2.0 * atan(view_h * 0.5 / CAM_HEIGHT))


func _update_lights(dt: float) -> void:
	for v in vehicles:
		if v.siren and v.mode != "wreck" and v.pos.distance_squared_to(cam_pos) < 900.0:
			var blue := int(time * 7.0 + v.pos.x) % 2 == 0
			var c := Color(0.25, 0.45, 1.0) if blue else (Color(1.0, 0.2, 0.2) if v.fac == "policja" else Color(1.0, 0.65, 0.15))
			if int(time * 28.0) % 2 == 0:
				fx.siren_flash(v.pos + v.perp() * (0.12 if blue else -0.12), c)
	var on := night_cur >= 0.02
	lights.set_active(on)
	if not on:
		return
	_lamp_t -= dt
	if _lamp_t <= 0.0:
		_lamp_t = 0.4
		_lamp_cache = world.nearest_lamps(cam_pos, 120)
	lights.begin(cam_pos)
	events.lights(lights)
	roadlife.lights(lights)
	for lp in _lamp_cache:
		lights.point(lp, 6.6, world.lamp_color(lp), 0.86)
	if pcar == null:
		lights.point(player.pos, 2.6, Color(1.0, 0.90, 0.72), 0.6)
	for v in vehicles:
		if v.pos.distance_squared_to(cam_pos) > 1300.0 or v.mode == "wreck" or v.mode == "parked":
			continue
		lights.cone(v.pos + v.dir * v.length * 0.45, v.dir, 9.0, 3.4, Color(1.0, 0.93, 0.74), 0.62)
		lights.point(v.pos - v.dir * v.length * 0.5, 1.2, Color(1.0, 0.12, 0.08), 0.8 if v._in_thr < 0.0 else 0.35)
		if v.siren:
			lights.point(v.pos, 4.2, Color(0.25, 0.4, 1.0) if int(time * 7.0 + v.pos.x) % 2 == 0 else Color(1.0, 0.2, 0.2), 0.4)
	for a in actors:
		if a.fac == "zakon" and a.state != "ko":
			lights.point(a.pos, 1.4, Color(0.4, 0.7, 1.0), 0.6)
	for s in spots:
		if s["kind"] != "pks" and s["pos"].distance_squared_to(cam_pos) < 400.0:
			lights.point(s["pos"], 2.2, Color(1.0, 0.9, 0.7), 0.6)
	lights.end()


func _update_sun() -> void:
	var s := get_viewport().get_visible_rect().size
	sun.update(cam_pos, view_h, s.x / maxf(s.y, 1.0), clock * 24.0, night_cur)
	if sun.level > 0:
		cam.cull_mask &= ~WorldScript.OLD_SHADOWS
	else:
		cam.cull_mask |= WorldScript.OLD_SHADOWS
	postfx.set_sun(cam, sun.level > 1 and state != "bus", night_cur)


func _update_shadows() -> void:
	var i := 0
	var off := 0.065 if sun.level == 0 else 0.0
	var P := ScaleCfg.PEOPLE
	var list := []
	if pcar == null:
		list.append([player.pos, 0.62 * P, 0.62 * P, 0.0])
	for a in actors:
		if a.pos.distance_squared_to(cam_pos) < 500.0:
			list.append([a.pos, 0.58 * P, 0.58 * P, 0.0])
	for v in vehicles:
		if v.pos.distance_squared_to(cam_pos) < 900.0:
			list.append([v.pos, v.width * 1.3, v.length * 1.14, v.rotation.y])
	for w in crowd.people:
		if w.pos.distance_squared_to(cam_pos) < 500.0:
			list.append([w.pos, 0.56 * P, 0.56 * P, 0.0])
	for q in list:
		if i >= 420:
			break
		var p: Vector2 = q[0]
		_shadow_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[3]) * Basis.from_scale(Vector3(q[1], 1.0, q[2])), Vector3(p.x + off, 0.060, p.y + off)))
		i += 1
	_shadow_mm.visible_instance_count = i
	_shadow_mat.set_shader_parameter("strength", 0.38 if sun.level == 0 else 0.20)      # z mapa slonca zostaje tylko plama styku z ziemia


# ------------------------------------------------------------------ zapis
func _snapshot() -> Dictionary:
	var p := player_pos()
	return {"v": 3, "region": world.region, "day": day, "wstyd": wstyd, "cash": cash, "debt": debt, "rep": rep, "done": missions.done, "ammo": player.ammo, "weapon": player.weapon,
		"hp": player.hp, "armor": player.armor, "clock": clock, "pos": [p.x, p.y], "stats": stats, "heat": heat, "played": played, "hero": hero, "hs": hs, "points": points, "at": int(Time.get_unix_time_from_system())}


## Autozapis wybranego konta.
func save_game() -> void:
	accounts.write("auto", _snapshot())


## Zapis reczny w miejscu 1-3.
func save_to(slot: String) -> bool:
	var good: bool = accounts.write(slot, _snapshot())
	if good:
		save_game()
	return good


## Wczytuje zapis wybranego konta i od razu wraca do gry.
func load_from(slot: String) -> bool:
	var d: Dictionary = accounts.read(slot)
	if d.is_empty():
		return false
	var h := hero
	_restore(d)
	if hero == "" and h != "":                                # zapis sprzed wyboru postaci
		set_hero(h)
	state = "play"
	save_game()
	hud.message("Wczytano: %s." % ("autozapis" if slot == "auto" else "miejsce " + slot))
	return true


## Przelacza konto: swiat ustawia sie wedlug jego autozapisu, a nowe konto zaczyna od zera.
func use_account(id: String) -> void:
	accounts.select(id)
	_restore(accounts.read("auto"))
	state = "menu"


func create_account(n: String, h := "") -> String:
	var e: String = accounts.create(n)
	if e == "":
		_restore({"hero": h})
		save_game()
		state = "menu"
	return e


func remove_account(id: String) -> void:
	var was: String = accounts.current
	accounts.remove(id)
	if accounts.current != was:
		_restore(accounts.read("auto"))


func to_menu() -> void:
	if state != "bus" and state != "down":
		save_game()
	mouse_fire = false
	state = "menu"


## Wybor postaci na koncie sprzed tej funkcji.
func set_hero(h: String) -> void:
	hero = h
	player.dress(h)
	player.hp = minf(player.hp, hp_max())
	save_game()


## Ustawia caly swiat wedlug zapisu; pusty zapis to nowa gra.
func _restore(d: Dictionary) -> void:
	if missions.active():
		missions._cleanup()
	if pcar != null:
		pcar = null
		sfx.engine(false)
	player.visible = true
	player.stun = 0.0
	player.slow = 0.0
	player.foam = 0.0
	player.stamina = 1.0
	player.ch.rotation.x = 0.0
	player.ch.position.y = 0.0
	btn_fire = false
	btn_sprint = false
	mouse_fire = false
	joy_active = false
	arrest = 0.0
	unseen = 0.0
	drunk = 0.0
	rain = 0.0
	rain_target = 0.0
	_act_say = []
	_wind_t = 150.0
	_save_t = 30.0
	boost = 0.0
	crash = 0.0
	recover = 0.0
	dlg = {}
	heroes.clear()
	roadlife.post.clear()
	press.reset()
	var p := _apply(d)
	load_region(_region_of(d), p)
	night_cur = _night_target()
	world.set_night(night_cur)
	fade = 1.0


static func _region_of(d: Dictionary) -> String:
	return d.get("region", "makow") if CITY.has(d.get("region", "")) else "makow"


## Przepisuje dane zapisu do gry i zwraca pozycje gracza (INF: start na Rynku).
func _apply(d: Dictionary) -> Vector2:
	cash = float(d.get("cash", 60.0))
	debt = float(d.get("debt", DEBT_START))
	day = int(d.get("day", 4))
	clock = float(d.get("clock", 0.36))
	wstyd = int(d.get("wstyd", 0))
	heat = clampf(float(d.get("heat", 0.0)), 0.0, 100.0)
	played = float(d.get("played", 0.0))
	for k in rep:
		rep[k] = float(d.get("rep", {}).get(k, 0.0))
	for k in stats:
		stats[k] = int(d.get("stats", {}).get(k, 0))
	missions.done = (d.get("done", {}) as Dictionary).duplicate()
	hero = d.get("hero", "") if HeroesScript.LIST.has(d.get("hero", "")) else ""
	hs = (d.get("hs", {}) as Dictionary).duplicate(true)
	points = int(d.get("points", 0))
	player.dress(hero)
	player.ammo = Weapons.START.duplicate()
	for k in d.get("ammo", {}):
		if Weapons.LIST.has(k) and not Weapons.START.has(k):
			player.ammo[k] = int(d["ammo"][k])
	player.weapon = d.get("weapon", "piesci") if player.ammo.has(d.get("weapon", "")) else "piesci"
	player.hp = clampf(float(d.get("hp", 100.0)), 30.0, hp_max())
	player.armor = float(d.get("armor", 0.0))
	if int(d.get("v", 3)) < 2:                              # zapis sprzed nowej mapy: mniejszy dlug i start na Rynku
		debt = minf(debt, DEBT_START)
		return Vector2.INF
	return Vector2(d["pos"][0], d["pos"][1]) if d.has("pos") else Vector2.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if accounts != null and accounts.current != "" and state in ["play", "pause", "map", "shop", "dialog"]:
			save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and hud != null:      # przycisk Wstecz na Androidzie
		if state == "menu" and hud.screen == "":
			get_tree().quit()
		else:
			_back()


## Esc / Wstecz: zamyka biezacy ekran albo wlacza pauze.
func _back() -> void:
	if state == "menu" or state == "pause":
		if not hud.back() and state == "pause":
			state = "play"
	elif state == "map" or state == "shop":
		state = "play"
	elif state == "dialog":                                   # Esc: ostatnia opcja, o ile nie jest ucieczka przed policja
		if (dlg["opts"] as Array).back()[1] != _stop_flee:
			dialog_pick((dlg["opts"] as Array).size() - 1)
	elif state == "play":
		mouse_fire = false
		hud.open_screen("")
		state = "pause"


# ------------------------------------------------------------------ testy
func _autoplay_step(dt: float) -> void:
	if state == "map" or state == "shop":
		state = "play"
	if state == "dialog":                                     # bot tez musi cos odpowiedziec
		dialog_pick(rng.randi() % (dlg["opts"] as Array).size())
	_auto_t -= dt
	if _auto_t <= 0.0:
		_auto_t = rng.randf_range(0.5, 1.6)
		_auto_dir = Vector2.from_angle(rng.randf() * TAU) if pcar == null else Vector2(rng.randf_range(-1, 1), -1.0 if rng.randf() < 0.85 else 1.0)
		if rng.randf() < 0.12:
			give(Weapons.ORDER[1 + rng.randi() % (Weapons.ORDER.size() - 1)])
			next_weapon(1)
		if rng.randf() < 0.30 or near_vehicle() != null:
			use()
		if rng.randf() < 0.05 and not missions.active():
			missions.start(missions.LIST[rng.randi() % missions.LIST.size()])
	if rng.randf() < dt * 6.0:
		attack()


func _run_demo() -> void:
	var p: Vector2 = player.pos
	match _demo:
		"fight", "all":
			for id in Weapons.ORDER:
				give(id, 2.0)
			var i := 0
			for f in Factions.ORDER:
				for k in 2:
					var a = spawn_actor(f, _free_near(p + Vector2.from_angle(TAU * i / 16.0) * 2.4, 0.3), {"boss": k == 0 and f == "bractwo"})
					a.stun = 5.0
					i += 1
		"weapons":
			for id in Weapons.ORDER:
				give(id, 2.0)
			var foe = spawn_actor("ferajna", _free_near(p + Vector2(2.6, 0), 0.3))
			foe.stun = 5.0
			foe = spawn_actor("ferajna", _free_near(p + Vector2(3.6, 1.0), 0.3))
			foe.stun = 5.0
			combat.fire(player, "trafo", p, Vector2(1, 0))
			combat.fire(player, "golebie", p, Vector2(0, -1))
			combat.fire(player, "pacholek", p, Vector2(-1, 0))
			combat.add_zone(p + Vector2(-2, 2), 1.3, 20.0)
		"chase":
			var r: Dictionary = world.roads.nearest(p, 60.0)
			var v = spawn_vehicle(2, r["p"], (r["dir"] as Vector2).angle(), "parked")
			enter_vehicle(v)
			v.vel = v.dir * 8.0
			heat = 70.0
			for k in 3:
				var c = spawn_vehicle(10 if k < 2 else 12, r["p"] - r["dir"] * (2.4 + k * 2.2) + (r["dir"] as Vector2).orthogonal() * (0.5 if k % 2 == 0 else -0.5), v.ang, "chase", "policja" if k < 2 else "wor")
				c.siren = true
				c.vel = c.dir * 8.0
			view_h = 13.0
		"cars":
			var i := 0
			for b in Cars.LIST.size():
				if Cars.two_wheels(b):
					continue
				var v = spawn_vehicle(b, p + Vector2(-9.0 + (i % 13) * 1.5, -4.0 + (i / 13) * 3.4), -PI * 0.5, "parked")
				v.keep = true
				i += 1
			view_h = 14.0
			zoom = 1.8
		"boom":
			combat.blast(p + Vector2(2.4, 0), 2.4, 60.0, null)
			fx.fireworks(p + Vector2(-2, 0))
		"map":
			hud.map_mode = "map"
			state = "map"
		"shop":
			state = "shop"
			cash = 2000
		"mission":
			missions.start(missions.LIST[1])
		"bus":
			cash = 500.0
			var id := "ostroleka" if world.region == "makow" else "makow"
			bus_to(id)
			for i in 300:
				_bus_tick(0.03)
		"konta", "zapisz", "pauza", "menu", "nowe":            # przykladowe konta w osobnym katalogu, prawdziwe zostaja nietkniete
			accounts.root = "user://konta_demo"
			for a in accounts.list.duplicate():
				accounts.remove(a["id"])
			accounts.open("")
			for a in accounts.list.duplicate():
				accounts.remove(a["id"])
			for q in [["Zenek", "mlawa", 812.0, 1034.0, 9], ["Halina", "makow", 60.0, 1000.0, 0], ["Kuzyn z Tarniewa", "serock", 15420.0, 0.0, 27]]:
				accounts.create(q[0])
				var d := _snapshot()
				d.merge({"region": q[1], "cash": q[2], "debt": q[3], "played": 760.0 * (q[4] + 1), "day": 4 + q[4]}, true)
				d["done"] = {}
				for i in q[4]:
					d["done"][str(i)] = true
				accounts.write("auto", d)
				accounts.write("1", d)
			accounts.select("k1")
			state = "pause" if _demo in ["zapisz", "pauza"] else "menu"
			hud.open_screen({"menu": "", "pauza": ""}.get(_demo, _demo))
		"busmap":
			hud.map_mode = "bus"
			state = "map"
		"nielubiani", "manifestacja", "rondo", "przemarsz":    # cala smietanka towarzyska albo blokada drogi
			if _demo == "nielubiani":
				var i := 0
				for id in NotoriousScript.WHO:
					var a = spawn_actor("ped", _free_near(p + Vector2(-5.4 + (i % 7) * 1.8, -2.2 + (i / 7) * 2.2), 0.2), notorious.opt(id))
					a.sd["pcd"] = 99.0
					a.sd["talk"] = 0.3 * i
					i += 1
				view_h = 8.0
			else:
				var k: String = {"manifestacja": "pasy"}.get(_demo, _demo)
				if notorious._reg == "":
					notorious.tick(0.0)
				for i in 40:
					if notorious.start_demo(k, world.center, 0.0, 900.0):
						break
				if not notorious.demo.is_empty():
					player.pos = _free_near(world.roadside(notorious.demo["pos"] + Vector2(3, 0), 1.0), 0.8)
					player._sync()
					_teleport_cleanup()
					for i in 700:
						for v in vehicles.duplicate():
							v.tick(0.04)
						_collide(0.04)
						crowd.tick(0.04)
						events.tick(0.04)
						notorious.tick(0.04)
						if i % 4 == 0:
							_director()
				view_h = 13.0
				zoom = 1.9
		"event":
			var e: Dictionary = events.running()
			if not e.is_empty():
				player.pos = _free_near(e["pos"] + Vector2(2.4, 3.2), 1.5)
				player._sync()
				_teleport_cleanup()
				for i in 250:
					events.tick(0.04)
					crowd.tick(0.04)
				view_h = 15.0
				zoom = 1.8
