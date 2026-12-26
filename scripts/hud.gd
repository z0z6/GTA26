extends Control
## Interfejs Szarej Strefy: jezyk polskich znakow drogowych i tablic miejscowosci. Wszystko rysowane wektorami w kodzie.
## Czcionki: Anton i Oswald (SIL OFL, katalog fonts/).

const FONT_D: Font = preload("res://fonts/Anton-Regular.ttf")
const FONT_UI_FILE: Font = preload("res://fonts/Oswald-Variable.ttf")
const LOGO: Texture2D = preload("res://textures/logo.webp")
const HEROES_TEX: Texture2D = preload("res://textures/heroes.webp")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")
const PressCard := preload("res://scripts/press_card.gd")

const GREEN := Color("#0b6b43")
const BLUE := Color("#1c4f9c")
const YELLOW := Color("#ffc20e")
const PAPER := Color("#f3f0e4")
const INK := Color("#15181c")
const TAR := Color(0.075, 0.085, 0.10, 0.90)
const RED := Color("#d8322c")

var game
var font: Font
var map_mode := "map"
var btns := {}
var _msg := ""
var _msg_t := 0.0
var _head := ""
var _head_sub := ""
var _head_t := 0.0
var _sign := ""
var _sign_t := 0.0
var _car := ""
var _car_t := 0.0
var _hurt := 0.0
var _wflash := 0.0
var _oflash := 0.0
var _rep_f := ""
var _rep_t := 0.0
var _last := 0
var _route := PackedVector2Array()
var _route_t := 0.0
var _clicks: Array = []
var _hp := 100.0
var screen := ""                    # ekran w menu i pauzie: "" glowny, konta, nowe, zapisz, wczytaj, pytanie
var _edit: LineEdit
var _sel := 0
var _err := ""
var _ask := {}                      # {text, yes, act, back}
var _info := {}                     # podsumowania zapisow, czytane raz przy otwarciu ekranu
var _mouse := Vector2.ZERO
var _ov: Texture2D
var _mini: ColorRect
var _ovk := 0.5                     # piksele podgladu na kafel
var _border := ["", ""]
var _border_t := 0.0
var _white := 0.0
var _hero := "dilerek"              # postac podswietlona na ekranie wyboru
var _new_name := ""                 # nazwa zakladanego konta
var _limit := 50
var _limit_t := 0.0
var _zoom := 1.0
var _route_to := Vector2.INF
var press_rect := Rect2()             # karta prasowki na ekranie (dotkniecie ja chowa)
var _press_i := 0                    # ktora notka w archiwum, 0 = najnowsza
var _up := 0.0                       # o ile karta podnosi komunikaty i predkosciomierz


## Nowe miasto: inny podglad mapy.
func region_changed() -> void:
	_ov = load("res://data/regions/%s.webp" % game.world.region)
	_ovk = 1.0 / float(game.world.meta["ov"])
	_route = PackedVector2Array()
	_route_to = Vector2.INF
	_head_t = 0.0
	_msg_t = 0.0
	_border_t = 0.0


func border_show(a: String, b: String) -> void:
	_border = [a, b]
	_border_t = 4.5


func map_wheel(d: int) -> void:
	_zoom = clampf(_zoom * (1.5 if d > 0 else 1.0 / 1.5), 1.0, 11.4)


func _ready() -> void:
	var fv := FontVariation.new()
	fv.base_font = FONT_UI_FILE
	fv.variation_opentype = {0x77676874: 560}
	font = fv
	_mini = ColorRect.new()
	_mini.show_behind_parent = true
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.visible = false
	add_child(_mini)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn("fire", "OGIEŃ", Vector2(-128, -128), Vector2(104, 104))
	_btn("use", "AUTO", Vector2(-240, -96), Vector2(98, 72))
	_btn("run", "BIEG", Vector2(-120, -214), Vector2(90, 72))
	_btn("gun", "BROŃ", Vector2(-240, -182), Vector2(98, 72))
	_btn("map", "MAPA", Vector2(-232, 14), Vector2(74, 44))
	_btn("menu", "MENU", Vector2(-314, 14), Vector2(74, 44))
	_btn("opp", "OKAZJA", Vector2(-352, -96), Vector2(100, 72))
	_btn("bribe", "KOPERTA", Vector2(-352, -182), Vector2(100, 72))
	btns["opp"].button_down.connect(func():
		game.heroes.hold = true
		game.opp_press())
	btns["opp"].button_up.connect(func(): game.heroes.hold = false)
	btns["bribe"].pressed.connect(func(): game.try_bribe())
	btns["fire"].button_down.connect(func(): game.btn_fire = true)
	btns["fire"].button_up.connect(func(): game.btn_fire = false)
	btns["run"].button_down.connect(func(): game.btn_sprint = true)
	btns["run"].button_up.connect(func(): game.btn_sprint = false)
	btns["use"].pressed.connect(func(): game.use())
	btns["gun"].pressed.connect(func(): game.next_weapon(1))
	btns["map"].pressed.connect(func(): game.toggle_map())
	btns["menu"].pressed.connect(func(): game._back())
	_edit = LineEdit.new()
	_edit.max_length = 18
	_edit.placeholder_text = "Nazwa gracza"
	_edit.add_theme_font_override("font", font)
	_edit.add_theme_font_size_override("font_size", 24)
	_edit.visible = false
	_edit.text_submitted.connect(func(_t2: String): _do("utworz"))
	_edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_edit.accept_event()
			back())
	add_child(_edit)


func _btn(id: String, text: String, off: Vector2, sz: Vector2) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT_D)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", PAPER)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.12, 0.14, 0.62) if st != "pressed" else Color(1.0, 0.76, 0.05, 0.75)
		sb.border_color = Color(PAPER, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(14)
		b.add_theme_stylebox_override(st, sb)
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	var top := off.y > 0.0
	b.anchor_top = 0.0 if top else 1.0
	b.anchor_bottom = b.anchor_top
	b.offset_left = off.x
	b.offset_top = off.y
	b.offset_right = off.x + sz.x
	b.offset_bottom = off.y + sz.y
	add_child(b)
	btns[id] = b


# ------------------------------------------------------------------ zdarzenia z gry
func message(t: String) -> void:
	_msg = t
	_msg_t = 5.5


func headline(a: String, b: String) -> void:
	_head = a
	_head_sub = b
	_head_t = 7.0


func sign_show(t: String) -> void:
	_sign = t
	_sign_t = 3.4


func car_name(t: String) -> void:
	_car = t
	_car_t = 2.6


func hurt_flash() -> void:
	_hurt = 1.0


func white_flash() -> void:
	_white = 1.0


func open_dialog() -> void:
	_sel = 0
	_clicks = []


func weapon_flash() -> void:
	_wflash = 1.6


func objective_flash() -> void:
	_oflash = 1.0
	_route_t = 0.0


func rep_flash(f: String) -> void:
	_rep_f = f
	_rep_t = 3.0


func fmt(n: float) -> String:
	var s := str(int(round(absf(n))))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += " "
		out += s[i]
	return ("−" if n < -0.5 else "") + out


# ------------------------------------------------------------------ prymitywy
func _t(s: String, p: Vector2, fs: int, c: Color, al := 0, f: Font = null, ol := 0) -> void:
	var ft: Font = f if f != null else font
	var x := p.x
	if al != 0:
		x -= ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * (0.5 if al == 1 else 1.0)
	if ol > 0:
		draw_string_outline(ft, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, Color(0.03, 0.04, 0.05, 0.9 * c.a))
	draw_string(ft, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _w(s: String, fs: int, f: Font = null) -> float:
	return (f if f != null else font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _plate(r: Rect2, bg: Color, rad := 7, border := Color(0, 0, 0, 0), bw := 2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(rad)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	draw_style_box(sb, r)


func _wrap(s: String, fs: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if _w(t, fs) > w and line != "":
			out.append(line)
			line = word
		else:
			line = t
	out.append(line)
	return out


func _scr(p: Vector2, y := 0.4) -> Vector2:
	return game.cam.unproject_position(Vector3(p.x, y, p.y))


# ------------------------------------------------------------------ rysowanie
func _draw() -> void:
	if game == null:
		return
	if _ov == null:
		region_changed()
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _last) / 1000.0, 0.0, 0.1)
	_last = now
	for k in ["_msg_t", "_head_t", "_sign_t", "_car_t", "_hurt", "_wflash", "_oflash", "_rep_t", "_border_t", "_white", "_limit_t"]:
		set(k, maxf(0.0, get(k) - dt * (2.0 if k == "_hurt" else 3.0 if k == "_white" else 1.0)))
	var sz := size
	_mini.visible = false
	_edit.visible = screen == "nowe" and game.state == "menu"
	for id in btns:
		btns[id].visible = game.touch and game.state == "play"
	if game.touch and game.state == "play":
		btns["opp"].visible = game.in_queue() or not game.heroes.near().is_empty() or (game.mod("scooter", 0.0) > 0.0 and game.pcar == null)
		btns["opp"].text = "PREZENT" if game.in_queue() else "OKAZJA" if not game.heroes.near().is_empty() else "HULAJNOGA"
		btns["opp"].add_theme_font_size_override("font_size", 20 if btns["opp"].text.length() < 8 else 16)
		btns["bribe"].visible = game.bribe_target() != null
	btns["use"].text = "WYJDŹ" if game.pcar != null else "UŻYJ"
	btns["run"].text = "RĘCZNY" if game.pcar != null else "BIEG"
	if game.state == "bus":
		_bus(sz)
		if game.fade > 0.0:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.035, 0.04, clampf(game.fade, 0, 1)))
		return
	if game.rain > 0.05 and game.state != "map":
		_rain(sz)
	if game.state == "menu":
		_menu(sz)
		return
	if game.state != "map":
		_world_overlay()
		_play_hud(sz, dt)
	match game.state:
		"map":
			_map(sz)
		"shop":
			_shop(sz)
		"pause":
			_pause(sz)
		"dialog":
			_dialog(sz)
		"down":
			_down(sz)
	if _white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 0.96, 0.75 * _white * _white))
	if game.fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.035, 0.04, clampf(game.fade, 0, 1)))


func _rain(sz: Vector2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var n := int(110 * game.rain)
	for i in n:
		var sx := fposmod(sin(i * 12.99) * 43758.5, 1.0)
		var sp := 0.9 + fposmod(sin(i * 78.2) * 1234.5, 1.0) * 0.8
		var y := fposmod(sx * 7.3 + t * sp * 1.7, 1.15) - 0.1
		var p := Vector2(fposmod(sx + t * 0.05, 1.0) * sz.x, y * sz.y)
		draw_line(p, p + Vector2(-3, 17), Color(0.75, 0.82, 0.9, 0.23), 1.2)


func _world_overlay() -> void:
	for a in game.actors:
		if a.say_t > 0.0 and a.pos.distance_squared_to(game.cam_pos) < 260.0:
			_bubble(_scr(a.pos, 0.5), a.say, game.Factions.color(a.fac) if a.fac != "ped" else INK)
		if a.state != "ko" and a.hp < a.hp_max and a.fac != "ped" and a.pos.distance_squared_to(game.cam_pos) < 260.0:
			var p := _scr(a.pos, 0.45) + Vector2(-13, -6)
			draw_rect(Rect2(p, Vector2(26, 4)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(p, Vector2(26 * clampf(a.hp / a.hp_max, 0, 1), 4)), game.Factions.color(a.fac))
		if a.star != "" and a.state != "ko" and a.pos.distance_squared_to(game.cam_pos) < 200.0:      # znani maja wizytowke
			_t(a.label, _scr(a.pos, 0.0) + Vector2(0, 26), 13, Color(game.NotoriousScript.WHO[a.star]["col"]).lightened(0.35), 1, null, 4)
		if a.state == "ko" and a.timer > 5.0:
			var c := _scr(a.pos, 0.3)
			for k in 3:
				var an := Time.get_ticks_msec() / 250.0 + TAU * k / 3.0
				_star(c + Vector2(cos(an) * 12, sin(an) * 5 - 8), 4.0, YELLOW)
	for q in game.events.says:
		if q["pos"].distance_squared_to(game.cam_pos) < 300.0:
			_bubble(_scr(q["pos"], 0.5), q["text"], q["col"])
	if not game._act_say.is_empty():
		_bubble(_scr(game.player_pos(), 0.5), game._act_say[0], Color("#e8761f"))
	for f in game.floats:
		var c: Color = f["col"]
		c.a = clampf(f["t"] / 0.4, 0.0, 1.0)
		_t(f["text"], _scr(f["pos"], 0.4) + Vector2(0, -14 - f["rise"] * 24.0), 17, c, 1, FONT_D, 5)
	if game.state == "play":
		_opps()
		var s: Dictionary = game.near_spot(1.6 if game.pcar != null else 0.95)
		var key := "UŻYJ" if game.touch else "E"
		if not s.is_empty() and (s["kind"] == "garage") == (game.pcar != null):
			var tx: String = s["label"]
			if s["kind"] == "garage":
				tx += "  ·  malowanie i naprawa %d zł" % int(game.GARAGE_COST * game.mod("garage", 1.0))
			elif s["kind"] == "disc" and not game.Shops.is_open(s["fac"], game.clock * 24.0, game.day % 7):
				tx += "  ·  zamknięte"
			elif s["kind"] == "clinic" and game.player.hp < game.hp_max() - 1.0:
				tx = "Przychodnia  ·  leczenie %d zł" % game.clinic_cost()
			_prompt(_scr(s["pos"], 0.6) + Vector2(0, -34), key, tx)
		elif game.notorious.near() != null:
			var a = game.notorious.near()
			_prompt(_scr(a.pos, 0.6) + Vector2(0, 52), key, game.notorious.prompt(a))
		elif game.pcar == null:
			var v = game.near_vehicle()
			if v != null:
				_prompt(_scr(v.pos, 0.4) + Vector2(0, -36), key, v.car_name)


## Znaczniki okazji postaci: kolo z symbolem, pierscien postepu przy przytrzymaniu i podpowiedz.
func _opps() -> void:
	if game.hero == "":
		return
	var H = game.heroes
	var col := Color(H.LIST[game.hero]["col"])
	var n: Dictionary = H.near()
	var t := Time.get_ticks_msec() / 1000.0
	for o in H.opps:
		var q := _scr(o["pos"], 0.7) + Vector2(0, -16 - absf(sin(t * 2.6)) * 5.0)
		if not Rect2(Vector2.ZERO, size).grow(20).has_point(q):
			continue
		draw_circle(q, 13.0, INK)
		draw_circle(q, 11.0, col)
		draw_colored_polygon(PackedVector2Array([q + Vector2(-5, 11), q + Vector2(5, 11), q + Vector2(0, 18)]), INK)
		var sg: String = H.OPS[o["k"]][0]
		_t(sg, q + Vector2(0, 6), 16 if sg.length() < 2 else 13, Color.WHITE, 1, FONT_D)
		if o["prog"] > 0.0:
			draw_arc(q, 16.0, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, o["prog"]), 28, YELLOW, 4.0, true)
	if not n.is_empty():
		_prompt(_scr(n["pos"], 0.7) + Vector2(0, -54), "OKAZJA" if game.touch else "G", H.OPS[n["k"]][1] + "  ·  przytrzymaj")
	var b = game.bribe_target()
	if b != null:
		_prompt(_scr(b.pos, 0.5) + Vector2(0, -98 if game.arrest > 0.05 else -52), "KOPERTA" if game.touch else "B", "Łapówka %d zł  ·  szansa %d%%" % [game.bribe_cost(), int(game.bribe_chance() * 100.0)])


## Wycinek atlasu z portretem postaci.
func _portrait(h: String, r: Rect2, frame: Color, bw := 3, dim := 1.0) -> void:
	var i: int = game.HeroesScript.ORDER.find(h)
	draw_rect(r.grow(bw), INK)
	if i < 0:
		draw_rect(r, Color("#3a4048"))
		_t("?", r.get_center() + Vector2(0, r.size.y * 0.2), int(r.size.y * 0.6), PAPER, 1, FONT_D)
	else:
		var src := Rect2((i % 5) * 384.0, (i / 5) * 480.0, 384.0, 480.0)
		var k := r.size.x / r.size.y                          # przycina do proporcji ramki, od gory
		if k > 0.8:
			src.size.y = 384.0 / k
		else:
			src.position.x += (384.0 - 480.0 * k) * 0.5
			src.size.x = 480.0 * k
		draw_texture_rect_region(HEROES_TEX, r, src, Color(dim, dim, dim))
	draw_rect(r.grow(bw * 0.5), frame, false, bw)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


func _bubble(p: Vector2, s: String, edge: Color) -> void:
	var w := _w(s, 14) + 16.0
	var x := clampf(p.x - w * 0.5, 4.0, size.x - w - 4.0)
	_plate(Rect2(x, p.y - 34, w, 23), Color(PAPER, 0.95), 5, edge, 2)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - 4, p.y - 12), Vector2(p.x + 4, p.y - 12), Vector2(p.x, p.y - 5)]), edge)
	_t(s, Vector2(x + 8, p.y - 17), 14, INK)


func _prompt(p: Vector2, key: String, s: String) -> void:
	var kw := _w(key, 15, FONT_D) + 14.0
	var w := _w(s, 15) + kw + 18.0
	var x := clampf(p.x - w * 0.5, 6.0, size.x - w - 6.0)
	_plate(Rect2(x, p.y - 13, w, 26), TAR, 6)
	_plate(Rect2(x + 3, p.y - 10, kw, 20), YELLOW, 4)
	_t(key, Vector2(x + 3 + kw * 0.5, p.y + 6), 15, INK, 1, FONT_D)
	_t(s, Vector2(x + kw + 11, p.y + 5), 15, PAPER)


## Prasowka: karta wjezdza z dolu, na telefonie obok przyciskow.
func _press_card(sz: Vector2) -> void:
	press_rect = Rect2()
	_up = 0.0
	var P = game.press
	if P.cur.is_empty():
		return
	var w := minf(580.0, sz.x - (382.0 if game.touch else 40.0))
	if w < 340.0:
		return
	var h: float = PressCard.layout(self, P.cur, w)["h"]
	var k: float = P.slide()
	_up = (h + 6.0) * clampf(k, 0.0, 1.0)
	press_rect = Rect2(14.0 if game.touch else (sz.x - w) * 0.5, sz.y - (h + 10.0) * k, w, h)
	var tip := ""
	if int(P.cur["nr"]) <= 4:
		tip = "dotknij, by schować" if game.touch else "T: schowaj"
	PressCard.draw(self, P.cur, press_rect.position, w, false, tip)


func _play_hud(sz: Vector2, dt: float) -> void:
	var pl = game.player
	var t := Time.get_ticks_msec() / 1000.0
	if _hurt > 0.0:
		for i in 5:
			draw_rect(Rect2(Vector2(i, i) * 7.0, sz - Vector2(i, i) * 14.0), Color(RED, 0.24 * _hurt * (1.0 - i / 5.0)), false, 8.0)
	# --- minimapa (tabliczka) z ulica
	var mr := Rect2(16, 16, 168, 168)
	_minimap(mr)
	var st: String = game.street if game.street != "" else game.place
	if st != "":
		var w := minf(_w(st, 15) + 20.0, 230.0)
		_plate(Rect2(16, 190, w, 24), BLUE, 4, PAPER, 1)
		_t(st, Vector2(26, 207), 15, PAPER)
	if game.gmina > 0:
		var gq: Array = game.world.gminas[game.gmina]
		_t("gmina %s%s" % [gq[0], "" if gq[1] == "" else " (miasto na prawach powiatu)" if gq[1] == gq[0] else ", pow. " + gq[1]], Vector2(20, 231 if st != "" else 206), 12, Color(PAPER, 0.85), 0, null, 3)
	if _border_t > 0.0:
		var ba := clampf(_border_t / 0.5, 0, 1) * clampf((4.5 - _border_t) / 0.25, 0, 1)
		var bw := maxf(_w(_border[0], 26), _w(_border[1], 16)) + 90.0
		var br := Rect2(sz.x * 0.5 - bw * 0.5, 72, bw, 80)
		_plate(br, Color(BLUE, ba), 8, Color(1, 1, 1, ba), 3)
		_t("Inny obszar administracyjny", Vector2(sz.x * 0.5, br.position.y + 18), 12, Color(1, 1, 1, ba * 0.8), 1)
		_t(_border[0], Vector2(sz.x * 0.5, br.position.y + 46), 26, Color(1, 1, 1, ba), 1)
		_t(_border[1], Vector2(sz.x * 0.5, br.position.y + 67), 16, Color(1, 1, 1, ba * 0.9), 1)
	if game.wstyd > 0:
		_t("wstyd %d  ·  %s" % [game.wstyd, game.WSTYD[game.wstyd_level()]], Vector2(sz.x - 18.0, 158), 13, Color("#ffb0d0"), 2, null, 3)
	for e in game.events.today:
		if e["on"] and e["kind"] == "mecz" and e["pos"].distance_to(game.player_pos()) < 26.0:
			var a: String = game.events.CLUBS[game.world.region]
			var b: String = game.events.rival(game.day)
			var sc := "%d : %d" % e["score"]
			var mw := _w(a, 16) + _w(b, 16) + 150.0
			var mr2 := Rect2(clampf(sz.x * 0.5 - mw * 0.5, 510.0, maxf(510.0, sz.x - 170.0 - mw)), 14, mw, 34)
			_plate(mr2, TAR, 6)
			draw_rect(Rect2(mr2.position + Vector2(6, 6), Vector2(5, 22)), Color("#c8372d"))
			draw_rect(Rect2(mr2.end - Vector2(11, 28), Vector2(5, 22)), Color("#2f62b8"))
			_t(a, mr2.position + Vector2(18, 23), 16, PAPER)
			_t(b, Vector2(mr2.end.x - 18, mr2.position.y + 23), 16, PAPER, 2)
			_t(sc, Vector2(mr2.position.x + 18 + _w(a, 16) + 56, mr2.position.y + 26), 22, YELLOW, 1, FONT_D)
			_t("%d. minuta" % game.events.minute(e), Vector2(mr2.get_center().x, 62), 12, PAPER, 1, null, 3)
	# --- zdrowie, kamizelka, kondycja: pasy na jezdni
	_hp = lerpf(_hp, pl.hp, minf(1.0, dt * 8.0))
	var bx := 198.0
	if game.hero != "":
		var hc := Color(game.heroes.LIST[game.hero]["col"])
		_portrait(game.hero, Rect2(199, 18, 46, 58), hc if game.heat_level() == 0 or int(t * 3.0) % 2 == 0 else Color("#6d8dff"), 3, 0.55 if pl.hp < 30.0 and int(t * 4.0) % 2 == 0 else 1.0)
		bx = 258.0
	_lane_bar(Vector2(bx, 20), 160.0, _hp / game.hp_max(), RED if pl.hp < 30.0 and int(t * 4.0) % 2 == 0 else Color("#e9e4d3"), "ZDROWIE")
	if pl.armor > 0.5:
		_lane_bar(Vector2(bx, 48), 160.0, pl.armor / 100.0, Color("#ff8a1f"), "KAMIZELKA")
	elif game.pcar != null:
		_lane_bar(Vector2(bx, 48), 160.0, game.pcar.hp / game.pcar.hp_max, Color("#8fc3ff"), "KAROSERIA")
	elif pl.stamina < 0.98:
		_lane_bar(Vector2(bx, 48), 160.0, pl.stamina, Color("#9bd36a"), "ODDECH")
	# --- dym: poziom zainteresowania sluzb
	var lv: int = game.heat_level()
	if game.heat > 1.0:
		for i in 5:
			_puff(Vector2(bx + 13 + i * 30.0, 92), 11.0, i < lv, i == lv, t, i)
		if game.spotted and lv > 0:
			_t("WIDZĄ CIĘ", Vector2(bx, 122), 13, Color("#ff9d8a"), 0, null, 3)
		elif lv > 0:
			_t("ZNIKASZ…", Vector2(bx, 122), 13, Color("#bfe3b4"), 0, null, 3)
	# --- stan postaci: krotkie linie pod paskami
	var notes := []
	if game.drunk > 0.0:
		notes.append(["%s promila  ·  chwiejny krok %d s" % [str(game.promile()).replace(".", ","), int(game.drunk)], Color("#ffe07a")])
	if game.recover > 0.0:
		notes.append(["rekonwalescencja: wolny chód %d s" % int(game.recover), Color("#bfe9e9")])
	if game.boost > 0.0:
		notes.append(["kryształek: %d s" % int(game.boost + 1.0), Color("#7fe6f2")])
	if game.crash > 0.0:
		notes.append(["zjazd: nogi z waty %d s" % int(game.crash + 1.0), Color("#ff9d8a")])
	if game.hs.get("energy", 0.0) > 0.0:
		notes.append(["energetyk: %d s" % int(game.hs["energy"] + 1.0), Color("#9bd36a")])
	if game.hs.get("charge", 0.0) > 0.0:
		notes.append(["pełna bateria: %d s" % int(game.hs["charge"] + 1.0), Color("#9bd36a")])
	if game.hero == "dilerek":
		notes.append(["towar: %d" % int(game.hs.get("stash", 0)), Color(PAPER, 0.85)])
	if game.hs.get("nolic", false):
		notes.append(["bez prawa jazdy  ·  odzyskasz w urzędzie", Color("#ff9d8a")])
	elif game.points > 0:
		notes.append(["punkty karne: %d / 24" % game.points, Color(PAPER, 0.8)])
	if not game.heroes.errand.is_empty():
		notes.append(["dostawa: %d s, %d zł" % [int(game.heroes.errand["t"]), game.heroes.errand["pay"]], Color("#ffb070")])
		_arrow(game.heroes.errand["pos"], Color("#e8651f"))
	var ny := 296.0
	for q in notes:
		_t(q[0], Vector2(20, ny), 13, q[1], 0, null, 3)
		ny += 16.0
	# --- kasa, dlug, bron
	var rx := sz.x - 18.0
	_t(fmt(game.cash) + " zł", Vector2(rx, 46), 34, PAPER, 2, FONT_D, 7)
	if game.debt > 0.0:
		_t("dług " + fmt(game.debt) + " zł", Vector2(rx, 66), 15, Color("#ffb3a3"), 2, null, 4)
	var hh := int(game.clock * 24.0)
	_t("%s, %02d:%02d" % [game.events.DAYS[game.day % 7], hh, int(fposmod(game.clock * 24.0, 1.0) * 60.0)], Vector2(rx, 84), 14, Color(PAPER, 0.85), 2, null, 3)
	var W: Dictionary = game.Weapons.LIST[pl.weapon]
	var am: int = pl.ammo.get(pl.weapon, 0)
	var nm: String = W["name"]
	var ww := maxf(_w(nm, 17), 84.0) + 82.0
	var wr := Rect2(rx - ww, 96, ww, 44)
	_plate(wr, TAR if _wflash <= 0.0 else Color(0.25, 0.21, 0.04, 0.94), 7)
	_weapon_icon(pl.weapon, wr.position + Vector2(25, 22), 30.0)
	_t(nm, wr.position + Vector2(50, 20), 17, PAPER)
	_t("bez limitu" if am < 0 else str(am), wr.position + Vector2(50, 37), 14, YELLOW if am != 0 else RED)
	# --- cel zlecenia
	if game.missions.active():
		var o: String = game.missions.objective()
		var tm: float = game.missions.timer
		var w := _w(o, 18) + 34.0 + (74.0 if tm >= 0.0 else 0.0)
		var r := Rect2(sz.x * 0.5 - w * 0.5, 120, w, 34)
		_plate(r, YELLOW if _oflash > 0.0 and int(t * 8.0) % 2 == 0 else TAR, 7)
		_t(o, r.position + Vector2(17, 24), 18, INK if _oflash > 0.0 and int(t * 8.0) % 2 == 0 else PAPER)
		if tm >= 0.0:
			_t("%d:%02d" % [int(tm) / 60, int(tm) % 60], Vector2(r.end.x - 14, r.position.y + 25), 21, YELLOW if tm > 15.0 else RED, 2, FONT_D)
		_arrow(game.missions.waypoint(), YELLOW)
		if game.missions.step_data()["t"] == "queue" and game.missions.st.get("in", false):       # wyswietlacz numerkow
			var q: Dictionary = game.missions.st
			var nr := Rect2(sz.x * 0.5 - 130, 162, 260, 62)
			_plate(nr, INK, 6, Color("#5a2a22"), 3)
			_t("OKIENKO OBSŁUGUJE", nr.position + Vector2(14, 18), 11, Color("#ff9d8a"))
			_t("%03d" % (q["my"] - q["num"]), nr.position + Vector2(14, 52), 32, Color("#ff5a3c"), 0, FONT_D)
			_t("TWÓJ NUMEREK", nr.position + Vector2(140, 18), 11, PAPER)
			_t("%03d" % q["my"], nr.position + Vector2(140, 52), 32, PAPER, 0, FONT_D)
			_t("PREZENT: bombonierka 40 zł" if game.touch else "G: bombonierka 40 zł", Vector2(sz.x * 0.5, 240), 13, YELLOW, 1, null, 4)
	elif game.stats["missions"] < 2:
		var best := Vector2.INF
		var bf := ""
		var bd := 1e9
		for f in game.hq:
			var d: float = game.hq[f].distance_to(game.player_pos())
			if d < bd:
				bd = d
				best = game.hq[f]
				bf = f
		if bd > 1.2:
			_arrow(best, game.Factions.color(bf))
	# --- rewir i szacun
	var tf := ""
	for f in game.hq:
		if game.hq[f].distance_to(game.player_pos()) < float(game.Factions.LIST[f]["turf"]):
			tf = f
			break
	if _rep_t > 0.0:
		tf = _rep_f
	if tf != "":
		_rep_plate(Vector2(16, 240), tf)
	# --- zatrzymanie
	if game.arrest > 0.05:
		var p := _scr(pl.pos, 0.5) + Vector2(0, -52)
		_plate(Rect2(p.x - 52, p.y - 8, 104, 16), TAR, 4)
		draw_rect(Rect2(p.x - 49, p.y - 5, 98 * clampf(game.arrest / 1.5, 0, 1), 10), Color("#6d8dff"))
		_t("ZATRZYMANIE! UCIEKAJ", p + Vector2(0, -14), 15, PAPER, 1, FONT_D, 4)
	# --- tablica miejscowosci
	if _sign_t > 0.0 and _border_t <= 0.0:
		var a := clampf(_sign_t / 0.5, 0, 1) * clampf((3.4 - _sign_t) / 0.25, 0, 1)
		var w := _w(_sign, 30) + 48.0
		var r := Rect2(sz.x * 0.5 - w * 0.5, 62, w, 48)
		_plate(r, Color(GREEN, a), 8, Color(1, 1, 1, a), 3)
		_t(_sign, Vector2(sz.x * 0.5, r.position.y + 35), 30, Color(1, 1, 1, a), 1)
	_press_card(sz)
	if _car_t > 0.0 and game.pcar != null:
		_t(_car, Vector2(sz.x * 0.5, sz.y - _up - 46), 22, Color(PAPER, clampf(_car_t, 0, 1)), 1, FONT_D, 6)
	if game.pcar != null:
		var kmh: int = game.kmh()
		if _limit_t <= 0.0:
			_limit_t = 0.35
			_limit = game.world.limit_at(game.pcar.pos)
		var lc := Vector2(sz.x * 0.5 - 52, sz.y - _up - 20)           # znak z ograniczeniem obok predkosci
		draw_circle(lc, 15.0, RED)
		draw_circle(lc, 11.5, Color.WHITE)
		_t(str(_limit), lc + Vector2(0, 5), 13, INK, 1, FONT_D)
		_t("%d km/h" % kmh, Vector2(sz.x * 0.5 - 28, sz.y - _up - 13), 18, Color("#ff8a78") if kmh > _limit + 10 else PAPER, 0, null, 4)
	# --- naglowek i komunikat
	if _head_t > 0.0:
		var a := clampf(_head_t / 0.6, 0, 1) * clampf((7.0 - _head_t) / 0.25, 0, 1)
		var lines := _wrap(_head_sub, 18, minf(620.0, sz.x - 80.0))
		var h := 66.0 + lines.size() * 23.0
		var w := 0.0
		for l in lines:
			w = maxf(w, _w(l, 18))
		w = maxf(w, _w(_head.to_upper(), 34, FONT_D)) + 56.0
		var r := Rect2(sz.x * 0.5 - w * 0.5, minf(sz.y * 0.60, sz.y - _up - h - 14.0) if _up > 0.0 else sz.y * 0.60, w, h)
		_plate(r, Color(YELLOW, 0.96 * a), 10, Color(INK, a), 4)
		_t(_head.to_upper(), Vector2(sz.x * 0.5, r.position.y + 46), 34, Color(INK, a), 1, FONT_D)
		for i in lines.size():
			_t(lines[i], Vector2(sz.x * 0.5, r.position.y + 73 + i * 23), 18, Color(INK, a), 1)
	elif _msg_t > 0.0:
		var a := clampf(_msg_t / 0.5, 0, 1)
		var lines := _wrap(_msg, 17, minf(560.0, sz.x - 80.0))
		var w := 0.0
		for l in lines:
			w = maxf(w, _w(l, 17))
		var r := Rect2(sz.x * 0.5 - w * 0.5 - 16, sz.y - _up - (66 if game.pcar == null else 88) - lines.size() * 22.0, w + 32, lines.size() * 22.0 + 14)
		_plate(r, Color(TAR, 0.92 * a), 7)
		for i in lines.size():
			_t(lines[i], Vector2(sz.x * 0.5, r.position.y + 23 + i * 22), 17, Color(PAPER, a), 1)
	_t("© autorzy OpenStreetMap", Vector2(sz.x - 10, sz.y - 6), 10, Color(1, 1, 1, 0.6), 2, null, 2)
	if game.joy_active:
		draw_arc(game.joy_origin, 44.0, 0, TAU, 36, Color(1, 1, 1, 0.45), 2.5, true)
		draw_circle(game.joy_origin + (game.joy_pos - game.joy_origin).limit_length(44.0), 18.0, Color(1, 1, 1, 0.4))


## Pasek jak pas jezdni: ciemny asfalt, przerywana linia, wypelnienie farba.
func _lane_bar(p: Vector2, w: float, k: float, c: Color, label: String) -> void:
	_plate(Rect2(p, Vector2(w, 20)), TAR, 4)
	var n := 16
	for i in n:
		var x := p.x + 5 + i * (w - 10) / n
		draw_rect(Rect2(x, p.y + 5, (w - 10) / n - 3, 10), c if float(i) / n < k else Color(1, 1, 1, 0.10))
	_t(label, p + Vector2(w + 8, 15), 12, Color(PAPER, 0.85), 0, null, 3)


func _puff(c: Vector2, r: float, on: bool, next: bool, t: float, i: int) -> void:
	var wob := sin(t * 3.0 + i) * 1.2 if on else 0.0
	var col := Color("#f0ede4") if on else Color(1, 1, 1, 0.15)
	if next:
		col = Color(1, 1, 1, 0.15 + 0.25 * absf(sin(t * 3.0)))
	for o in [Vector2(-0.55, 0.25), Vector2(0.55, 0.25), Vector2(0, -0.35), Vector2(0, 0.3)]:
		if on:
			draw_circle(c + o * r + Vector2(0, wob), r * 0.62 + 1.5, Color(0, 0, 0, 0.55))
	for o in [Vector2(-0.55, 0.25), Vector2(0.55, 0.25), Vector2(0, -0.35), Vector2(0, 0.3)]:
		draw_circle(c + o * r + Vector2(0, wob), r * 0.62, col)
	if on:
		draw_circle(c + Vector2(0, r * 0.15 + wob), r * 0.35, Color("#ff7a3d"))


func _rep_plate(p: Vector2, f: String) -> void:
	var L: Dictionary = game.Factions.LIST[f]
	var v: float = game.rep_of(f)
	var w := maxf(_w(L["short"], 16, FONT_D) + 86.0, 168.0)
	_plate(Rect2(p, Vector2(w, 34)), TAR, 6)
	draw_rect(Rect2(p.x + 6, p.y + 6, 6, 22), Color(L["col"]))
	_t(L["short"], p + Vector2(20, 18), 15, PAPER, 0, FONT_D)
	_t(("szacun %+d" % int(v)) if v >= 0.0 else "wrogo %d" % int(v), p + Vector2(w - 8, 17), 13, Color("#9be58a") if v >= 0.0 else Color("#ff9d8a"), 2)
	var bw := w - 28.0
	draw_rect(Rect2(p.x + 20, p.y + 25, bw, 4), Color(1, 1, 1, 0.15))
	var mid := p.x + 20 + bw * 0.5
	draw_rect(Rect2(mid if v >= 0 else mid + bw * 0.5 * v / 100.0, p.y + 25, absf(bw * 0.5 * v / 100.0), 4), Color(L["col"]))


## Strzalka na skraju ekranu z odlegloscia w metrach.
func _arrow(w: Vector2, col: Color) -> void:
	if w == Vector2.INF or size.x < 200.0:
		return
	var p := _scr(w, 0.0)
	var c := size * 0.5
	var pp: Vector2 = game.player_pos()
	var m: float = pp.distance_to(w) * ScaleCfg.METRES_PER_TILE
	var dir := (w - pp).normalized()
	var on := Rect2(Vector2(30, 60), size - Vector2(60, 110)).has_point(p)
	if on:
		var b := absf(sin(Time.get_ticks_msec() / 260.0)) * 7.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -44 - b), p + Vector2(13, -44 - b), p + Vector2(0, -24 - b)]), INK)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -42 - b), p + Vector2(9, -42 - b), p + Vector2(0, -28 - b)]), col)
		return
	var q := c + dir * minf(size.y * 0.36, size.x * 0.36)
	var s := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([q + dir * 22, q - dir * 12 + s * 17, q - dir * 5, q - dir * 12 - s * 17]), INK)
	draw_colored_polygon(PackedVector2Array([q + dir * 16, q - dir * 8 + s * 11, q - dir * 3, q - dir * 8 - s * 11]), col)
	var lab := "%d m" % (int(m / 10.0) * 10) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")
	_t(lab, q - dir * 30 + Vector2(0, 5), 14, PAPER, 1, null, 4)


## Trasa liczona od nowa tylko wtedy, gdy cel sie zmienil albo gracz z niej zjechal. W innym razie skracamy juz przejechany kawalek.
func _follow(pp: Vector2, wp: Vector2) -> void:
	if wp == Vector2.INF:
		_route = PackedVector2Array()
		_route_to = wp
		return
	if _route.size() > 1 and _route_to.distance_to(wp) < 6.0:
		var bd := 1e9
		var bi := 0
		for i in range(1, mini(_route.size(), 60)):
			var d := Geometry2D.get_closest_point_to_segment(pp, _route[i - 1], _route[i]).distance_to(pp)
			if d < bd:
				bd = d
				bi = i
		if bd < 10.0:
			_route = _route.slice(bi - 1)
			_route[0] = Geometry2D.get_closest_point_to_segment(pp, _route[0], _route[1])
			return
	_route = game.world.roads.route(pp, wp)
	_route_to = wp


func _minimap(r: Rect2) -> void:
	var pp: Vector2 = game.player_pos()
	var foot: bool = game.pcar == null
	var span := 60.0 if foot else 130.0                              # kafle od srodka
	if foot:                                                         # pieszo: ostra mapa z kafli, liczona w shaderze
		_mini.material = game.world.mini_mat
		_mini.position = r.position
		_mini.size = r.size
		game.world.mini_mat.set_shader_parameter("center", pp)
		game.world.mini_mat.set_shader_parameter("span", span)
		draw_rect(r.grow(1.5), PAPER, false, 3.0)
	else:
		_plate(r.grow(3), INK, 9, PAPER, 2)
	_mini.visible = foot
	if not foot:
		draw_texture_rect_region(_ov, r, Rect2((pp - Vector2(span, span)) * _ovk, Vector2(span, span) * 2.0 * _ovk))
	var k := r.size.x / (span * 2.0)
	var put := func(w: Vector2) -> Vector2:
		return r.get_center() + (w - pp) * k
	_route_t -= 0.016
	if _route_t <= 0.0:
		_route_t = 0.8
		var wp: Vector2 = game.missions.waypoint() if game.missions.active() else Vector2.INF
		_follow(pp, wp)
	for i in range(1, _route.size()):
		var a: Vector2 = put.call(_route[i - 1])
		var b: Vector2 = put.call(_route[i])
		if r.has_point(a) and r.has_point(b):
			draw_line(a, b, Color(YELLOW, 0.95), 3.0)
		elif r.has_point(a) or r.has_point(b):
			var ins := a if r.has_point(a) else b
			var out := b if r.has_point(a) else a
			for z in 6:
				var m := ins.lerp(out, 0.5)
				if r.has_point(m):
					ins = m
				else:
					out = m
			draw_line(a if r.has_point(a) else b, ins, Color(YELLOW, 0.95), 3.0)
	for s in game.spots:
		var q: Vector2 = put.call(s["pos"])
		if r.grow(-6).has_point(q):
			_spot_icon(q, s, 6.0)
	for e in game.events.today:
		var h: float = game.clock * 24.0
		if h >= e["h0"] and h < e["h1"]:
			var q: Vector2 = (put.call(e["pos"]) as Vector2)
			if r.grow(-7).has_point(q):
				_star(q, 9.0, INK)
				_star(q, 7.0, Color("#c98cff"))
	for c in game.roadlife.cams:
		if c["pos"].distance_squared_to(pp) < span * span * 2.0 and game.day > c["dead"] + 1:
			var q: Vector2 = put.call(c["pos"])
			if r.grow(-5).has_point(q):
				_cam_icon(q, 4.0)
	for w in game.roadlife.works:
		_work_mark(put.call(w["A"]), put.call(w["B"]), put.call(w["mid"]), w["kind"], r.grow(-6), 5.0)
	if not game.notorious.demo.is_empty():
		_demo_mark(put.call(game.notorious.demo["pos"]), r.grow(-7), 6.0)
	for o in game.heroes.opps:
		var q: Vector2 = put.call(o["pos"])
		if r.grow(-4).has_point(q):
			draw_circle(q, 4.0, INK)
			draw_circle(q, 2.8, Color(game.heroes.LIST[game.hero]["col"]).lightened(0.25))
	if not game.heroes.errand.is_empty():
		var q: Vector2 = (put.call(game.heroes.errand["pos"]) as Vector2).clamp(r.position + Vector2(8, 8), r.end - Vector2(8, 8))
		draw_circle(q, 6.0, INK)
		draw_circle(q, 4.0, Color("#e8651f"))
	for v in game.vehicles:
		if v.mode == "chase" or v.mode == "block":
			var q: Vector2 = put.call(v.pos)
			if r.grow(-3).has_point(q):
				draw_circle(q, 3.5, Color("#6d8dff") if int(Time.get_ticks_msec() / 160) % 2 == 0 else RED)
	for a in game.actors:
		if a.mission and a.state != "ko":
			var q: Vector2 = put.call(a.pos)
			if r.grow(-3).has_point(q):
				draw_circle(q, 3.0, RED)
	if game.missions.active() and game.missions.waypoint() != Vector2.INF:
		var q: Vector2 = put.call(game.missions.waypoint())
		q = q.clamp(r.position + Vector2(8, 8), r.end - Vector2(8, 8))
		draw_circle(q, 6.5, INK)
		draw_circle(q, 4.5, YELLOW)
	var ang: float = (game.pcar.dir if game.pcar != null else game.player.facing).angle()
	var c := r.get_center()
	var d := Vector2.from_angle(ang)
	draw_colored_polygon(PackedVector2Array([c + d * 9, c - d * 6 + d.orthogonal() * 6, c - d * 3, c - d * 6 - d.orthogonal() * 6]), Color.WHITE)


func _cam_icon(q: Vector2, r: float) -> void:
	draw_rect(Rect2(q - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), INK)
	draw_rect(Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), YELLOW)
	draw_circle(q, r * 0.55, INK)


## Roboty i korek: odcinek ulicy i znak.
func _work_mark(a: Vector2, b: Vector2, m: Vector2, kind: String, r: Rect2, s: float) -> void:
	if not r.has_point(m):
		return
	if r.has_point(a) and r.has_point(b):
		draw_line(a, b, RED if kind == "zamkniete" else Color("#ff8a1f"), 3.0)
	if kind == "zamkniete":
		draw_circle(m, s, RED)
		draw_rect(Rect2(m - Vector2(s * 0.65, s * 0.22), Vector2(s * 1.3, s * 0.44)), PAPER)
	else:
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 1.2), m + Vector2(s * 1.2, s), m + Vector2(-s * 1.2, s)]), RED)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 0.6), m + Vector2(s * 0.7, s * 0.7), m + Vector2(-s * 0.7, s * 0.7)]), YELLOW)


## Manifestacja: czerwona tabliczka na kiju.
func _demo_mark(q: Vector2, r: Rect2, s: float) -> void:
	if not r.has_point(q):
		return
	draw_line(q + Vector2(0, s * 1.5), q, INK, 3.0)
	draw_rect(Rect2(q - Vector2(s * 1.35, s), Vector2(s * 2.7, s * 1.5)), INK)
	draw_rect(Rect2(q - Vector2(s * 1.1, s * 0.78), Vector2(s * 2.2, s * 1.06)), RED)
	draw_line(q + Vector2(-s * 0.7, -s * 0.25), q + Vector2(s * 0.7, -s * 0.25), PAPER, 2.0)


func _spot_icon(q: Vector2, s: Dictionary, r: float) -> void:
	match s["kind"]:
		"board":
			draw_rect(Rect2(q - Vector2(r, r), Vector2(r, r) * 2), INK)
			draw_rect(Rect2(q - Vector2(r, r) + Vector2(1.5, 1.5), Vector2(r, r) * 2 - Vector2(3, 3)), game.Factions.color(s["fac"]))
		"garage":
			draw_circle(q, r, BLUE)
			_t("W", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"shop":
			draw_circle(q, r, Color("#b0508a"))
			_t("J", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"bron":
			draw_circle(q, r * 1.1, Color("#c0392b"))
			_t("B", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"clinic":
			draw_circle(q, r * 1.1, PAPER)
			draw_rect(Rect2(q - Vector2(r * 0.7, r * 0.25), Vector2(r * 1.4, r * 0.5)), RED)
			draw_rect(Rect2(q - Vector2(r * 0.25, r * 0.7), Vector2(r * 0.5, r * 1.4)), RED)
		"urzad":
			draw_circle(q, r * 1.1, Color("#5b6470"))
			_t("U", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"disc":
			var dc := Color(game.Shops.CHAINS[s["fac"]][2])
			draw_rect(Rect2(q - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), INK)
			draw_rect(Rect2(q - Vector2(r, r) * 0.6, Vector2(r, r) * 1.2), dc)
		"kasa":
			draw_circle(q, r, GREEN)
			_t("K", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"dworzec":
			draw_rect(Rect2(q - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), PAPER)
			draw_rect(Rect2(q - Vector2(r, r) * 0.95, Vector2(r, r) * 1.9), Color("#1f55b5"))
			_t("D", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"gosc":
			draw_circle(q, r, Color("#e8761f"))
			_t("!", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
		"food", "loteria", "mowa":
			pass
		"pks":
			draw_rect(Rect2(q - Vector2(r, r) * 0.55, Vector2(r, r) * 1.1), Color("#4f8be0"))


# ------------------------------------------------------------------ ikony broni
func _weapon_icon(id: String, c: Vector2, s: float) -> void:
	var k := s * 0.5
	var P := func(a: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in range(0, a.size(), 2):
			o.append(c + Vector2(a[i], a[i + 1]) * k)
		return o
	match id:
		"piesci":
			for i in 4:
				draw_circle(c + Vector2(-0.55 + i * 0.36, -0.2) * k, k * 0.26, Color("#f0c8a0"))
			draw_rect(Rect2(c + Vector2(-0.75, -0.1) * k, Vector2(1.45, 0.8) * k), Color("#e6b48c"))
		"kamien":
			draw_colored_polygon(P.call([-0.8, 0.3, -0.5, -0.45, 0.1, -0.7, 0.75, -0.25, 0.8, 0.35, 0.2, 0.7, -0.5, 0.65]), Color("#8d8f90"))
			draw_colored_polygon(P.call([-0.5, -0.45, 0.1, -0.7, 0.75, -0.25, 0.05, -0.1]), Color("#b4b6b5"))
		"rzut":
			draw_colored_polygon(P.call([-0.9, 0.1, -0.3, -0.5, 0.8, -0.3, 0.9, 0.35, -0.7, 0.55]), Color("#9a6a4a"))
			draw_circle(c + Vector2(0.3, -0.05) * k, k * 0.3, Color("#3b2a1e"))
		"pistolet":
			draw_colored_polygon(P.call([-0.9, -0.5, 0.95, -0.5, 0.95, -0.1, -0.1, -0.1, -0.25, 0.85, -0.75, 0.85, -0.6, -0.1, -0.9, -0.1]), Color("#c9ced6"))
		"pierogi":
			for o in [Vector2(-0.4, -0.3), Vector2(0.4, -0.1), Vector2(-0.1, 0.45)]:
				var pts := PackedVector2Array()
				for i in 9:
					pts.append(c + o * k + Vector2(cos(PI + PI * i / 8.0) * 0.45, sin(PI + PI * i / 8.0) * 0.42 + 0.15) * k)
				draw_colored_polygon(pts, Color("#f0e2bd"))
		"kiszonka":
			draw_rect(Rect2(c + Vector2(-0.5, -0.5) * k, Vector2(1.0, 1.35) * k), Color("#9fb84a"))
			draw_rect(Rect2(c + Vector2(-0.55, -0.85) * k, Vector2(1.1, 0.32) * k), YELLOW)
		"bimbromiot":
			draw_colored_polygon(P.call([0, -1, 0.6, -0.1, 0.5, 0.6, 0, 0.95, -0.5, 0.6, -0.6, 0.0]), Color("#ff7a1f"))
			draw_colored_polygon(P.call([0, -0.2, 0.3, 0.35, 0, 0.8, -0.3, 0.35]), Color("#ffe07a"))
		"dmuchawa":
			draw_rect(Rect2(c + Vector2(-0.9, -0.3) * k, Vector2(0.8, 0.9) * k), Color("#e8651f"))
			draw_colored_polygon(P.call([-0.1, -0.1, 0.9, -0.35, 0.9, 0.35, -0.1, 0.3]), Color("#33363b"))
			draw_arc(c + Vector2(1.0, 0) * k, k * 0.3, -1.0, 1.0, 6, PAPER, 1.5)
		"trafo":
			draw_colored_polygon(P.call([0.2, -1, -0.6, 0.1, -0.05, 0.1, -0.25, 1, 0.6, -0.2, 0.05, -0.2]), Color("#8fd0ff"))
		"magnes":
			draw_arc(c + Vector2(0, -0.1) * k, k * 0.6, PI, TAU, 14, RED, k * 0.42)
			for sx in [-0.6, 0.6]:
				draw_rect(Rect2(c + Vector2(sx - 0.21, -0.1) * k, Vector2(0.42, 0.5) * k), RED)
				draw_rect(Rect2(c + Vector2(sx - 0.21, 0.4) * k, Vector2(0.42, 0.35) * k), PAPER)
		"golebie":
			draw_colored_polygon(P.call([-0.9, 0.2, -0.1, -0.1, 0.2, -0.9, 0.5, -0.1, 0.95, -0.15, 0.5, 0.4, -0.2, 0.5]), Color("#c9d0d8"))
			draw_circle(c + Vector2(0.62, -0.12) * k, k * 0.07, INK)
		"megafon":
			draw_colored_polygon(P.call([-0.8, -0.2, 0.5, -0.8, 0.5, 0.8, -0.8, 0.3]), Color("#d9d4c8"))
			draw_rect(Rect2(c + Vector2(0.5, -0.85) * k, Vector2(0.25, 1.7) * k), RED)
		"pacholek":
			draw_colored_polygon(P.call([-0.15, -0.95, 0.15, -0.95, 0.55, 0.65, -0.55, 0.65]), Color("#ee6a1c"))
			draw_colored_polygon(P.call([-0.27, -0.3, 0.27, -0.3, 0.38, 0.12, -0.38, 0.12]), PAPER)
			draw_rect(Rect2(c + Vector2(-0.85, 0.65) * k, Vector2(1.7, 0.22) * k), Color("#ee6a1c"))
		"rakieta":
			draw_line(c + Vector2(-0.9, 0.9) * k, c + Vector2(0.2, -0.2) * k, Color("#c9a26a"), 2.5)
			draw_colored_polygon(P.call([0.9, -0.9, 0.65, -0.1, 0.1, 0.35, -0.3, -0.05, 0.1, -0.6]), RED)
		"kosiarka":
			draw_rect(Rect2(c + Vector2(-0.8, -0.35) * k, Vector2(1.6, 0.75) * k), Color("#d8402a"))
			for sx in [-0.55, 0.55]:
				draw_circle(c + Vector2(sx, 0.5) * k, k * 0.28, Color("#aab0b8"))
		"fotoradar":
			draw_rect(Rect2(c + Vector2(-0.5, -0.9) * k, Vector2(1.0, 1.2) * k), YELLOW)
			draw_circle(c + Vector2(0, -0.35) * k, k * 0.3, INK)
			draw_rect(Rect2(c + Vector2(-0.08, 0.3) * k, Vector2(0.16, 0.7) * k), Color("#aab0b8"))
		"beton":
			for o in [Vector2(-0.4, 0.2), Vector2(0.35, 0.3), Vector2(0, -0.35), Vector2(0.05, 0.1)]:
				draw_circle(c + o * k, k * 0.48, Color("#c9c9c4"))


# ------------------------------------------------------------------ ekrany
func _menu(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.05, 0.06, 0.50 if screen == "" else 0.78))
	_begin()
	if screen != "":
		_screen(sz)
		_end()
		return
	var c := sz * 0.5
	var lh := minf(sz.y * 0.57, sz.x * 0.60 * LOGO.get_height() / LOGO.get_width())
	var lw := lh * LOGO.get_width() / LOGO.get_height()
	draw_texture_rect(LOGO, Rect2(c.x - lw * 0.5, sz.y * 0.02, lw, lh), false)
	var y := sz.y * 0.635
	var acc = game.accounts
	if acc.current == "":
		_t("Załóż konto gracza, żeby zapisywać postęp.", Vector2(c.x, y), 18, PAPER, 1, null, 5)
		_button(Rect2(c.x - 230, y + 14, 460, 46), "Załóż konto i graj", "nowe", true)
	else:
		_t(_line(_summary("auto")), Vector2(c.x, y), 17, PAPER, 1, null, 5)
		_button(Rect2(c.x - 230, y + 14, 460, 46), "Graj jako %s" % acc.name_of(acc.current), "graj", true)
		if game.hero != "":
			_portrait(game.hero, Rect2(c.x - 312, y + 14, 70, 90), Color(game.heroes.LIST[game.hero]["col"]))
		_button(Rect2(c.x - 230, y + 68, 225, 36), "Wczytaj zapis", "wczytaj")
		_button(Rect2(c.x + 5, y + 68, 225, 36), "Konta graczy (%d)" % acc.list.size(), "konta")
	var help := ["WASD ruch i jazda   ·   E wsiądź / użyj   ·   mysz albo spacja atak   ·   Q / Tab / kółko broń", "G okazja postaci   ·   B łapówka   ·   Shift bieg   ·   spacja w aucie: ręczny   ·   M mapa   ·   R radio   ·   H klakson   ·   Esc pauza i zapis"]
	if game.touch:
		help = ["Lewa strona ekranu: ruch i jazda. Po prawej: ogień, użyj, bieg, broń, a okazja i koperta, gdy są w zasięgu. U góry: mapa i menu z zapisem."]
	for i in help.size():
		_t(help[i], Vector2(c.x, y + 124 + i * 19), 14, PAPER, 1, null, 4)
	_t("Gra jest satyrą. Nazwy, wydarzenia, instytucje i postacie są zmyślone. Gra nie jest powiązana z żadną gminą, urzędem ani firmą.", Vector2(c.x, sz.y - 21), 12, Color(PAPER, 0.9), 1, null, 3)
	_t("Układ ulic i terenu: © autorzy OpenStreetMap, licencja ODbL 1.0 (openstreetmap.org/copyright)", Vector2(c.x, sz.y - 6), 11, Color(PAPER, 0.75), 1, null, 3)
	_end()


func _pause(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.04, 0.05, 0.6))
	_begin()
	if screen != "":
		_screen(sz)
		_end()
		return
	var c := sz * 0.5
	var r := Rect2(c.x - 220, c.y - 269, 440, 538)
	_plate(r, TAR, 12, PAPER, 3)
	_t("PAUZA", Vector2(c.x, r.position.y + 56), 44, PAPER, 1, FONT_D)
	var acc = game.accounts
	_t("Konto: %s" % acc.name_of(acc.current) if acc.current != "" else "Gra bez konta", Vector2(c.x, r.position.y + 84), 18, YELLOW, 1)
	var y := r.position.y + 100
	for b in [["Wróć do gry", "wroc_gra"], ["Zapisz grę", "zapisz"], ["Wczytaj grę", "wczytaj"], ["Znani i nielubiani", "nielubiani"], ["Przegląd prasy", "prasa"], ["Grafika: %s" % game.sun.mode_name(), "grafika"], ["Zmień konto", "zmien"], ["Menu główne", "menu"]]:
		_button(Rect2(c.x - 170, y, 340, 40), b[0], b[1], b[1] == "wroc_gra")
		y += 46
	var s: Dictionary = game.stats
	_t("Zlecenia %d   ·   nokauty %d   ·   pożyczone auta %d" % [s["missions"], s["ko"], s["stolen"]], Vector2(c.x, r.end.y - 38), 15, PAPER, 1)
	_t("Autozapis działa co 30 sekund i przy wyjściu.", Vector2(c.x, r.end.y - 16), 14, Color(PAPER, 0.8), 1)
	_end()


# ------------------------------------------------------------------ konta i zapisy
func open_screen(s: String) -> void:
	screen = s
	_sel = 0
	_err = ""
	_info = {}
	if s == "postac":
		_sel = game.HeroesScript.ORDER.find(_hero)
	if s == "nowe":
		_edit.text = game.accounts._free_name()
		_edit.visible = true
		_edit.grab_focus()
		_edit.edit()                     # od Godota 4.4 samo skupienie nie wlacza pisania
		_edit.select_all()
	else:
		_edit.release_focus()


## Cofa o jeden ekran. false: nie bylo dokad.
func back() -> bool:
	if screen == "":
		return false
	open_screen({"nowe": "konta" if not game.accounts.list.is_empty() else "", "pytanie": _ask.get("back", ""), "postac": "nowe" if _new_name != "" else ""}.get(screen, ""))
	return true


func _begin() -> void:
	_clicks = []
	var m := get_viewport().get_mouse_position()
	_moved = m != _mouse
	_mouse = m


var _moved := false


func _end() -> void:
	_sel = clampi(_sel, 0, maxi(0, _clicks.size() - 1))


## Klawiatura w menu: strzalki wybieraja, Enter zatwierdza.
func key(k: int) -> void:
	if _clicks.is_empty():
		return
	if game.state == "dialog" and k >= KEY_1 and k <= KEY_9:
		game.dialog_pick(k - KEY_1)
		return
	if screen == "postac" and _sel < 10:                      # siatka 5 x 2
		if k in [KEY_DOWN, KEY_S]:
			_sel = _sel + 5 if _sel < 5 else 10
			return
		if k in [KEY_UP, KEY_W]:
			_sel = maxi(_sel - 5, 0) if _sel >= 5 else _sel
			return
	match k:
		KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D, KEY_TAB:
			_sel = (_sel + 1) % _clicks.size()
		KEY_UP, KEY_W, KEY_LEFT, KEY_A:
			_sel = posmod(_sel - 1, _clicks.size())
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_do(_clicks[_sel][1])


func _button(r: Rect2, t: String, act: String, main := false, danger := false) -> void:
	var i := _clicks.size()
	if _moved and r.has_point(_mouse):
		_sel = i
	var on: bool = _sel == i and not (game.touch and not _moved)
	var bg := YELLOW if main else Color(0.20, 0.23, 0.27, 0.96)
	if danger:
		bg = Color("#8c2a25")
	_plate(r, bg.lightened(0.16) if on else bg, 7, PAPER if on else INK, 3 if on else 2)
	_t(t, Vector2(r.get_center().x, r.get_center().y + 7), 20 if r.size.y > 34 else 16, INK if main else PAPER, 1)
	_clicks.append([r, act])


func _summary(slot: String, id := "") -> Dictionary:
	var k: String = slot + "/" + (id if id != "" else game.accounts.current)
	if not _info.has(k):
		_info[k] = game.accounts.read(slot, id)
	return _info[k]


func _line(d: Dictionary) -> String:
	if d.is_empty():
		return "brak zapisu"
	var h: float = float(d.get("clock", 0.0)) * 24.0
	var hn: String = game.heroes.LIST[d["hero"]]["name"] + "   ·   " if game.heroes.LIST.has(d.get("hero", "")) else ""
	return hn + "%s, %s %02d:%02d   ·   %s zł, dług %s zł   ·   zlecenia: %d" % [game.CITY[game._region_of(d)][0], game.events.DAYS[int(d.get("day", 0)) % 7], int(h), int(fposmod(h, 1.0) * 60.0),
		fmt(d.get("cash", 0.0)), fmt(d.get("debt", 0.0)), (d.get("done", {}) as Dictionary).size()]


func _when(d: Dictionary) -> String:
	if d.is_empty() or not d.has("at"):
		return ""
	var t := Time.get_datetime_dict_from_unix_time(int(d["at"]) + int(Time.get_time_zone_from_system()["bias"]) * 60)
	var m := int(float(d.get("played", 0.0)) / 60.0)
	return "%02d.%02d.%d, %02d:%02d   ·   czas gry %s" % [t["day"], t["month"], t["year"], t["hour"], t["minute"], "%d min" % m if m < 60 else "%d h %02d min" % [m / 60, m % 60]]


func _screen(sz: Vector2) -> void:
	if sz.x < 200.0:
		return
	var acc = game.accounts
	var w := minf(820.0, sz.x - 32.0)
	var c := sz * 0.5
	match screen:
		"konta":
			var rh := minf(58.0, (sz.y - 170.0) / maxf(1.0, acc.list.size()))
			var h: float = 128.0 + rh * acc.list.size()
			var r := Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)
			_panel(r, "KONTA GRACZY")
			var y := r.position.y + 62
			for a in acc.list:
				var d := _summary("auto", a["id"])
				var q := Rect2(r.position.x + 14, y, w - 116, rh - 6)
				_row(q, a["name"], _line(d), _when(d), "konto:" + a["id"], a["id"] == acc.current)
				_button(Rect2(q.end.x + 8, y, 80, rh - 6), "Usuń", "usun:" + a["id"])
				y += rh
			var bw := (w - 38.0) * 0.5
			if acc.list.size() < acc.MAX:
				_button(Rect2(r.position.x + 14, y + 8, bw, 42), "Nowe konto", "nowe", true)
			else:
				_t("Limit %d kont" % acc.MAX, Vector2(r.position.x + 14 + bw * 0.5, y + 35), 17, Color(PAPER, 0.7), 1)
			_button(Rect2(r.end.x - 14 - bw, y + 8, bw, 42), "Wróć", "cofnij")
		"nowe":
			var r := Rect2(c.x - 260, minf(c.y - 130, sz.y * 0.16), 520, 236)       # wysoko: na telefonie pod spodem jest klawiatura
			_panel(r, "NOWE KONTO")
			_edit.position = r.position + Vector2(24, 72)
			_edit.size = Vector2(472, 46)
			_t(_err if _err != "" else "Nowa gra od zera. Za chwilę wybierzesz postać.", Vector2(c.x, r.position.y + 146), 16, Color("#ff9d8a") if _err != "" else PAPER, 1)
			_button(Rect2(r.position.x + 24, r.end.y - 62, 230, 44), "Dalej: postać", "utworz", true)
			_button(Rect2(r.end.x - 254, r.end.y - 62, 230, 44), "Anuluj", "cofnij")
		"postac":
			_pick(sz)
		"nielubiani":
			_notorious(sz)
		"prasa":
			_press_archive(sz)
		"zapisz", "wczytaj":
			var slots: Array = acc.SLOTS if screen == "wczytaj" else acc.SLOTS.slice(1)
			var h := 142.0 + slots.size() * 68.0
			var r := Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)
			_panel(r, "ZAPISZ GRĘ" if screen == "zapisz" else "WCZYTAJ GRĘ", acc.name_of(acc.current))
			var y := r.position.y + 62
			for s in slots:
				var d := _summary(s)
				var q := Rect2(r.position.x + 14, y, w - 28, 62)
				var nm: String = "Autozapis" if s == "auto" else "Miejsce " + s
				if d.is_empty() and screen == "wczytaj":
					_plate(q, Color(1, 1, 1, 0.04), 7)
					_t(nm, q.position + Vector2(16, 26), 19, Color(PAPER, 0.45))
					_t("puste", q.position + Vector2(16, 48), 15, Color(PAPER, 0.45))
				else:
					_row(q, nm, _line(d) if not d.is_empty() else "puste", _when(d), "slot:" + s, false)
				y += 68
			_t(_err if _err != "" else "Zlecenie w toku nie zapisuje się: po wczytaniu weźmiesz je od nowa." if screen == "zapisz" else "Wczytany zapis zastąpi autozapis tego konta.", Vector2(c.x, y + 16), 15, Color("#ff9d8a") if _err != "" else Color(PAPER, 0.85), 1)
			_button(Rect2(c.x - 110, y + 28, 220, 40), "Wróć", "cofnij")
		"pytanie":
			var lines := _wrap(_ask["text"], 19, 500.0)
			var h := 100.0 + lines.size() * 26.0
			var r := Rect2(c.x - 280, c.y - h * 0.5, 560, h)
			_plate(r, TAR, 12, PAPER, 3)
			for i in lines.size():
				_t(lines[i], Vector2(c.x, r.position.y + 40 + i * 26), 19, PAPER, 1)
			_button(Rect2(c.x + 8, r.end.y - 60, 240, 44), "Nie", "cofnij")         # pierwsza, wiec Enter nie kasuje przez pomylke
			_button(Rect2(c.x - 248, r.end.y - 60, 240, 44), _ask["yes"], "tak", false, true)


## Przeglad prasy: ostatnie notki w calosci, z komentarzem, i czestotliwosc.
func _press_archive(sz: Vector2) -> void:
	var A: Array = game.hs.get("prasa", [])
	var r := Rect2(sz.x * 0.5 - 400, sz.y * 0.5 - 220, 800, 440)
	_panel(r, "PRZEGLĄD PRASY", "" if A.is_empty() else "%d z %d" % [_press_i + 1, A.size()])
	if A.is_empty():
		_t("Prasa jeszcze o tobie nie słyszała. Daj jej powód.", r.get_center(), 20, PAPER, 1)
	else:
		_press_i = clampi(_press_i, 0, A.size() - 1)
		var s: Dictionary = A[A.size() - 1 - _press_i]
		var h: float = PressCard.layout(self, s, 740.0, true)["h"]
		var ago: int = game.day - int(s["day"])
		PressCard.draw(self, s, Vector2(r.position.x + 30, r.position.y + 62 + (300.0 - h) * 0.5), 740.0, true, "dzisiaj" if ago <= 0 else "wczoraj" if ago == 1 else "%d dni temu" % ago)
	var y := r.end.y - 56.0
	_button(Rect2(r.position.x + 20, y, 130, 40), "Starsza", "prasa_o:1", true)
	_button(Rect2(r.position.x + 158, y, 130, 40), "Nowsza", "prasa_o:-1")
	_button(Rect2(r.position.x + 296, y, 334, 40), "Częstotliwość: %s" % game.press.mode_name(), "prasa_tryb")
	_button(Rect2(r.end.x - 162, y, 142, 40), "Wróć", "cofnij")


## Kartoteka: kto komu zalazl za skore, wybory i wylacznik calej atrakcji.
func _notorious(sz: Vector2) -> void:
	var N = game.notorious
	var r := Rect2(sz.x * 0.5 - 468, sz.y * 0.5 - 262, 936, 524)
	_panel(r, "ZNANI I NIELUBIANI", "wybory %s" % N._when())
	var half := (r.size.x - 48.0) * 0.5
	var y := [r.position.y + 76.0, r.position.y + 76.0]
	for g in N.GROUPS:
		var col := 0 if g == "zly" else 1
		var x := r.position.x + 18.0 + col * (half + 12.0)
		_t(N.GROUPS[g], Vector2(x, y[col]), 15, YELLOW, 0, FONT_D)
		y[col] += 8.0
		for id in N.WHO:
			var W: Dictionary = N.WHO[id]
			if W["g"] != g:
				continue
			var q := Rect2(x, y[col], half, 31)
			var known: bool = N.met(id)
			_plate(q, Color(1, 1, 1, 0.07 if known else 0.03), 5)
			draw_rect(Rect2(q.position + Vector2(5, 5), Vector2(4, 21)), Color(W["col"], 1.0 if known else 0.4))
			_t(W["name"], q.position + Vector2(17, 14), 15, PAPER if known else Color(PAPER, 0.55))
			_t(W["tag"] if known else "Jeszcze się nie znacie. Korzystaj.", q.position + Vector2(17, 27), 12, Color(PAPER, 0.8 if known else 0.4))
			if known:
				_t("niechęć %d%%" % N.dislike(id), Vector2(q.end.x - 10, q.position.y + 15), 13, Color("#ff9d8a"), 2)
				var n := int(game.hs.get("popar", {}).get(id, 0))
				if n > 0:
					_t("twoje podpisy: %d" % n, Vector2(q.end.x - 10, q.position.y + 27), 11, Color("#9be58a"), 2)
			y[col] += 34.0
		y[col] += 18.0
	_button(Rect2(r.position.x + 18, r.end.y - 54, half, 40), "Atrakcja włączona: wyłącz" if N.on() else "Atrakcja wyłączona: włącz", "zin", true)
	_button(Rect2(r.end.x - 18 - half, r.end.y - 54, half, 40), "Wróć", "cofnij")


## Wybor postaci: portrety po lewej, opis wskazanej po prawej.
func _pick(sz: Vector2) -> void:
	var H: Dictionary = game.HeroesScript.LIST
	var O: Array = game.HeroesScript.ORDER
	var r := Rect2(sz.x * 0.5 - 470, sz.y * 0.5 - 262, 940, 524)
	_plate(r, Color(0.075, 0.085, 0.10, 0.97), 12, PAPER, 3)
	_t("KIM JESTEŚ?", r.position + Vector2(18, 42), 32, PAPER, 0, FONT_D)
	_t("Wybór jest na całą grę na tym koncie.", r.position + Vector2(190, 40), 15, Color(PAPER, 0.75))
	var cw := 98.0
	var chh := 122.0
	for i in O.size():
		var q := Rect2(r.position + Vector2(20 + (i % 5) * (cw + 9), 60 + (i / 5) * (chh + 28)), Vector2(cw, chh))
		if _moved and q.has_point(_mouse):
			_sel = i
		if _sel == i:
			_hero = O[i]
		var on: bool = _hero == O[i]
		_portrait(O[i], q, YELLOW if on else Color(H[O[i]]["col"]), 4 if on else 2, 1.0 if on else 0.82)
		var nm: String = H[O[i]]["name"]
		var fs := 13
		while _w(nm, fs) > cw + 8 and fs > 9:
			fs -= 1
		_t(nm, Vector2(q.get_center().x, q.end.y + 17), fs, YELLOW if on else PAPER, 1)
		_clicks.append([q, "postac:" + O[i]])
	var L: Dictionary = H[_hero]
	var x := r.position.x + 572.0
	var w := r.end.x - 18.0 - x
	_portrait(_hero, Rect2(x, r.position.y + 20, 132, 165), Color(L["col"]), 4)
	var y := r.position.y + 38.0
	for l in _wrap(L["name"].to_upper(), 25, w - 150.0):
		_t(l, Vector2(x + 148, y + 6), 24, Color(L["col"]).lightened(0.25), 0, FONT_D)
		y += 28.0
	y += 4.0
	for l in _wrap("„%s”" % L["tag"], 16, w - 150.0):
		_t(l, Vector2(x + 148, y + 4), 16, PAPER)
		y += 20.0
	y = r.position.y + 212.0
	for g in [["plus", "+", Color("#9be58a")], ["minus", "−", Color("#ff9d8a")]]:
		for q in L[g[0]]:
			_t(g[1], Vector2(x, y), 18, g[2], 0, FONT_D)
			for l in _wrap(q, 15, w - 20.0):
				_t(l, Vector2(x + 18, y), 15, PAPER)
				y += 19.0
			y += 2.0
	var yy := r.position.y + 374.0
	_t("DOMENA", Vector2(r.position.x + 20, yy), 16, YELLOW, 0, FONT_D)
	for l in _wrap(L["dom"], 16, 525.0):
		yy += 22.0
		_t(l, Vector2(r.position.x + 20, yy), 16, PAPER)
	_t("Okazję wykorzystasz, przytrzymując %s przy znaczniku." % ("OKAZJA" if game.touch else "G"), Vector2(r.position.x + 20, r.end.y - 22), 14, Color(PAPER, 0.7))
	if _err != "":
		_t(_err, Vector2(r.position.x + 20, r.end.y - 44), 15, Color("#ff9d8a"))
	_button(Rect2(x, r.end.y - 58, w - 104, 42), "Gram tą postacią", "wybierz", true)
	_button(Rect2(r.end.x - 110, r.end.y - 58, 92, 42), "Wróć", "cofnij")


## Okno rozmowy: gra stoi, dopoki gracz nie wybierze.
func _dialog(sz: Vector2) -> void:
	var D: Dictionary = game.dlg
	if D.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.04, 0.05, 0.5))
	_begin()
	var w := minf(600.0, sz.x - 40.0)
	var lines := _wrap(D["text"], 18, w - 48.0)
	var opts: Array = D["opts"]
	var h := 92.0 + lines.size() * 24.0 + opts.size() * 46.0
	var r := Rect2(sz.x * 0.5 - w * 0.5, sz.y * 0.5 - h * 0.5 + 20.0, w, h)
	_plate(r, Color(0.075, 0.085, 0.10, 0.97), 12, PAPER, 3)
	_plate(Rect2(r.position + Vector2(12, 12), Vector2(w - 24, 42)), D["col"], 7)
	_t(D["title"].to_upper(), r.position + Vector2(26, 43), 27, PAPER, 0, FONT_D, 4)
	_t("%s zł" % fmt(game.cash), Vector2(r.end.x - 26, r.position.y + 41), 19, PAPER, 2, null, 4)
	for i in lines.size():
		_t(lines[i], r.position + Vector2(24, 82 + i * 24), 18, PAPER)
	var y := r.position.y + 78.0 + lines.size() * 24.0
	for i in opts.size():
		var can: bool = opts[i].size() < 3 or opts[i][2]
		var q := Rect2(r.position.x + 24, y, w - 48, 40)
		if can:
			_button(q, "%s" % opts[i][0], "dlg:%d" % i)
		else:                                                  # niedostepne: widac, czego brakuje
			_plate(q, Color(1, 1, 1, 0.05), 7)
			_t("%s  ·  za mało gotówki" % opts[i][0], q.get_center() + Vector2(0, 6), 16, Color(PAPER, 0.45), 1)
			_clicks.append([Rect2(q.position, Vector2.ZERO), "dlg:%d" % i])
		if not game.touch:
			_t(str(i + 1), q.position + Vector2(14, 27), 18, Color(YELLOW, 1.0 if can else 0.4), 0, FONT_D)
		y += 46.0
	_end()


func _panel(r: Rect2, t: String, sub := "") -> void:
	_plate(r, Color(0.075, 0.085, 0.10, 0.97), 12, PAPER, 3)
	_t(t, r.position + Vector2(18, 44), 32, PAPER, 0, FONT_D)
	if sub != "":
		_t(sub, Vector2(r.end.x - 18, r.position.y + 42), 20, YELLOW, 2)


func _row(q: Rect2, nm: String, line: String, when: String, act: String, cur: bool) -> void:
	var i := _clicks.size()
	if _moved and q.has_point(_mouse):
		_sel = i
	var on: bool = _sel == i and not (game.touch and not _moved)
	_plate(q, Color(1, 1, 1, 0.17 if on else 0.08), 7, YELLOW if on else Color(YELLOW, 0.5) if cur else Color(0, 0, 0, 0), 2)
	var m := q.size.y * 0.5
	_t(nm, q.position + Vector2(16, m - 3), 19, YELLOW if cur else PAPER)
	if cur:
		_t("wybrane", q.position + Vector2(26 + _w(nm, 19), m - 4), 13, Color(YELLOW, 0.8))
	_t(when, Vector2(q.end.x - 14, q.position.y + m - 4), 13, Color(PAPER, 0.75), 2)
	_t(line, q.position + Vector2(16, m + 19), 15, Color(PAPER, 0.9))
	_clicks.append([q, act])


func _question(text: String, yes: String, act: Callable) -> void:
	_ask = {"text": text, "yes": yes, "act": act, "back": screen}
	open_screen("pytanie")


func _do(a: String) -> void:
	var acc = game.accounts
	game.sfx.play("click")
	var arg := a.get_slice(":", 1) if a.contains(":") else ""
	match a.get_slice(":", 0):
		"graj":
			if game.hero == "":                                    # konto sprzed wyboru postaci
				_new_name = ""
				open_screen("postac")
				return
			open_screen("")
			game.start_game()
		"dlg":
			game.dialog_pick(int(arg))
		"postac":
			if _hero == arg and not _moved and not game.touch and _sel == game.HeroesScript.ORDER.find(arg) and Input.is_key_pressed(KEY_ENTER):
				_do("wybierz")
			_hero = arg
			_sel = game.HeroesScript.ORDER.find(arg)
		"wybierz":
			if _new_name == "":
				game.set_hero(_hero)
			else:
				var e: String = game.create_account(_new_name, _hero)
				if e != "":
					open_screen("nowe")
					_err = e
					return
			open_screen("")
			game.start_game()
		"wroc_gra":
			game.state = "play"
		"grafika":
			game.sun.cycle()
		"zin":
			game.notorious.toggle()
		"prasa_tryb":
			game.press.cycle_mode()
		"prasa_o":
			_press_i = clampi(_press_i + int(arg), 0, maxi(0, (game.hs.get("prasa", []) as Array).size() - 1))
		"konta", "nowe", "wczytaj", "nielubiani", "prasa":
			_press_i = 0
			open_screen(a)
		"zapisz":
			open_screen(a)
			if acc.current == "":
				_err = "Najpierw załóż konto w menu głównym."
		"zmien":
			game.to_menu()
			open_screen("konta")
		"menu":
			game.to_menu()
			open_screen("")
		"cofnij":
			back()
		"utworz":
			var e: String = acc.check(_edit.text)
			if e != "":
				_err = e
				_edit.grab_focus()
				_edit.edit()
				return
			_new_name = _edit.text
			open_screen("postac")
		"konto":
			if arg != acc.current:
				game.use_account(arg)
			open_screen("")
		"usun":
			_question("Usunąć konto „%s” razem ze wszystkimi zapisami? Tego nie da się cofnąć." % acc.name_of(arg), "Usuń konto", func():
				game.remove_account(arg)
				open_screen("konta" if not game.accounts.list.is_empty() else ""))
		"slot":
			var nm := "autozapis" if arg == "auto" else "miejsce " + arg
			if screen == "zapisz":
				var go := func():
					if game.save_to(arg):
						open_screen("")
						game.state = "play"
						message("Zapisano: %s." % nm)
					else:
						open_screen("zapisz")
						_err = "Nie udało się zapisać. Sprawdź miejsce na dysku."
				if _summary(arg).is_empty():
					go.call()
				else:
					_question("Zastąpić zapis w: %s?" % nm, "Zastąp", go)
			else:
				var go := func():
					open_screen("")
					game.load_from(arg)
				if game.state == "pause" or arg != "auto":
					_question("Wczytać: %s? Bieżący postęp, którego nie masz w innym miejscu, przepadnie." % nm, "Wczytaj", go)
				else:
					go.call()
		"tak":
			(_ask["act"] as Callable).call()


func _down(sz: Vector2) -> void:
	var k := clampf((4.2 - game.down_t) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.05, 0.06, 0.62 * k))
	var sor: bool = game.down_kind == "sor"
	var a := "NA SOR" if sor else "NA DOŁEK"
	var b := "Szpital. Czas oczekiwania: osiem godzin, ale ciebie przyjmą od ręki." if sor else "Komenda. Broń zostaje w depozycie, portfel lżejszy, kawa niedobra."
	var c := sz * 0.5
	var w := maxf(_w(b, 18) + 50.0, 420.0)
	_plate(Rect2(c.x - w * 0.5, c.y - 70, w, 128), PAPER if sor else BLUE, 12, RED if sor else PAPER, 5)
	_t(a, Vector2(c.x, c.y + 4), 62, RED if sor else PAPER, 1, FONT_D)
	_t(b, Vector2(c.x, c.y + 38), 18, INK if sor else PAPER, 1)


## Asortyment otwartego sklepu: [id, nazwa, cena, opis, promocja].
func _shop_items() -> Array:
	var o := []
	if game.shop_kind.begins_with("disc:"):
		o = game.Shops.goods(game.shop_kind.substr(5), game.day)
		if game.mod("lift", 0.0) > 0.0:
			o.append(["podprowadz", "Podprowadź coś z półki", 0, "68% szans", false])
		return o
	if game.shop_kind == "bron":
		for id in game.Weapons.ORDER:
			var w: Dictionary = game.Weapons.LIST[id]
			if w["cost"] > 0:
				var own: bool = game.player.ammo.has(id)
				o.append([id, w["name"], game.Weapons.price(id, own), ("amunicja +%d" if own else "nowa, +%d") % w["box"], false])
		o.append(["kamizelka", "Kamizelka odblaskowa", 200, "Pancerz 100", false])
		return o
	return [["apteczka", "Oscypek regeneracyjny", 60, "Pełne zdrowie", false], ["kamizelka", "Kamizelka odblaskowa", 200, "Pancerz 100", false]]


func _shop(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.04, 0.05, 0.6))
	_clicks.clear()
	var list := _shop_items()
	var title := "JARMARK"
	var sub := "Kto nie kupi, ten potarguje."
	var col := Color("#b0508a")
	var fg := PAPER
	if game.shop_kind == "bron":
		title = "U WUJKA STACHA"
		sub = "Broń na każdą okazję. Ciocia nie wie."
		col = Color("#c0392b")
	elif game.shop_kind.begins_with("disc:"):
		var C: Array = game.Shops.CHAINS[game.shop_kind.substr(5)]
		title = (game.shop_name if game.shop_name != "" else C[0]).to_upper()
		sub = C[1]
		col = Color(C[2])
		fg = Color(C[3])
	var cw := minf(420.0, (sz.x - 60.0) / 2.0)
	var rows := int(ceil(list.size() / 2.0))
	var h := rows * 40.0 + 98.0
	var r := Rect2(sz.x * 0.5 - cw - 16, maxf(8.0, sz.y * 0.5 - h * 0.5), cw * 2 + 32, h)
	_plate(r, Color(0.10, 0.10, 0.115, 0.97), 12, col, 4)
	_plate(Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, 46)), col, 8)
	_t(title, r.position + Vector2(22, 43), 32, fg, 0, FONT_D)
	_t(sub, r.position + Vector2(38 + _w(title, 32, FONT_D), 40), 16, fg)
	_t("%s zł" % fmt(game.cash), Vector2(r.end.x - 22, r.position.y + 41), 22, fg, 2, FONT_D)
	var mp := get_viewport().get_mouse_position()
	for i in list.size():
		var it: Array = list[i]
		var q := Rect2(r.position + Vector2(12 + (i % 2) * (cw + 8), 62 + (i / 2) * 40.0), Vector2(cw, 35))
		var can: bool = game.cash >= it[2]
		_plate(q, Color(1, 1, 1, 0.17 if can and q.has_point(mp) else 0.09 if can else 0.03), 6, Color(YELLOW, 0.7) if it[4] else Color(0, 0, 0, 0), 2)
		if game.Weapons.LIST.has(it[0]):
			_weapon_icon(it[0], q.position + Vector2(20, 17), 22.0)
		else:
			draw_circle(q.position + Vector2(20, 17), 9, {"kamizelka": Color("#ff8a1f"), "kamizelka_r": Color("#ff8a1f"), "piwo": Color("#f0c23a"), "malpka": Color("#e8e04a"), "wino": Color("#a02a4a"), "energetyk": Color("#5ad86a"), "kawa": Color("#8a5a3a"), "podprowadz": Color("#2f5a8a")}.get(it[0], Color("#ff9a9a")))
			if i < 9:
				_t(str(i + 1), q.position + Vector2(20, 22), 12, INK, 1, FONT_D)
		var al := 1.0 if can else 0.45
		_t(it[1], q.position + Vector2(42, 23), 16, Color(PAPER, al))
		_t("%s%s   %s" % ["PROMOCJA  " if it[4] else "", it[3], fmt(it[2]) + " zł" if it[2] > 0 else ""], Vector2(q.end.x - 10, q.position.y + 23), 14, Color(YELLOW, al), 2)
		_clicks.append([q, it[0]])
	_t("Dotknij, żeby kupić. Dotknij obok, żeby wyjść." if game.touch else "Kliknij albo naciśnij cyfrę, żeby kupić. E albo Esc zamyka.", Vector2(sz.x * 0.5, r.end.y - 12), 14, Color(PAPER, 0.8), 1)
	_clicks.append([Rect2(r.end.x - 60, r.end.y - 30, 60, 30), "zamknij"])


func shop_key(i: int) -> void:
	var l := _shop_items()
	if i < l.size():
		game.buy(l[i][0])


func click(p: Vector2) -> void:
	for c in _clicks:
		if (c[0] as Rect2).has_point(p):
			if game.state in ["menu", "pause", "dialog"]:
				_do(c[1])
			elif game.state == "shop":
				if c[1] == "zamknij":
					game.state = "play"
				else:
					game.buy(c[1])
			elif game.state == "bus":
				game.bus_skip()
			elif c[1] is String and (c[1] as String).begins_with("zoom"):
				map_wheel(int((c[1] as String).substr(4)))
			elif game.state == "map" and map_mode == "bus":
				game.bus_to(c[1])
			elif game.state == "map" and map_mode == "pks":
				game.pks_to(c[1][1], c[1][0])
			return
	if game.state == "map" or game.state == "shop":
		game.state = "play"


func _map(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color("#0d0f12"))
	_clicks.clear()
	if sz.y < 200.0:
		return
	if map_mode == "bus":
		_bus_map(sz)
		return
	var s := sz.y - 24.0
	var side := maxf(0.0, sz.x - s - 36.0)
	var r := Rect2(12, 12, s, s)
	var W: float = game.world.w
	var span := W / _zoom
	var o: Vector2 = (game.player_pos() - Vector2(span, span) * 0.5).clamp(Vector2.ZERO, Vector2(W - span, W - span))
	draw_texture_rect_region(_ov, r, Rect2(o * _ovk, Vector2(span, span) * _ovk))
	var k := s / span
	var at := func(p: Vector2) -> Vector2:
		return r.position + (p - o) * k
	for i in range(1, _route.size()):
		var a: Vector2 = at.call(_route[i - 1])
		var b: Vector2 = at.call(_route[i])
		if r.has_point(a) and r.has_point(b):
			draw_line(a, b, YELLOW, 2.0)
	var mp := get_viewport().get_mouse_position()
	var hot := []
	var seats := {}
	for g in game.world.gminas:
		if g is Array:
			seats[g[0]] = true
	seats["Czerwunka Włościańska"] = true
	seats["Stary Szalków"] = true
	for p in game.world.places:
		var q: Vector2 = at.call(p[1])
		if not r.grow(-4).has_point(q):
			continue
		var big: bool = seats.has(p[0]) or p[2] == "town" or p[2] == "city"
		if map_mode == "pks" and (hot.is_empty() or mp.distance_to(q) < mp.distance_to(hot[0])):
			hot = [q, p]
		draw_circle(q, 4.0 if big else 2.0, Color("#4f8be0") if map_mode == "pks" else Color(PAPER, 0.8 if big else 0.5))
		if big or (_zoom > 2.8 and p[2] == "village") or _zoom > 5.0:
			_t(p[0], q + Vector2(0, -6), 13 if big else 10, Color(PAPER, 1.0 if big else 0.8), 1, null, 3)
	if map_mode == "pks" and not hot.is_empty() and mp.distance_to(hot[0]) < 26.0:
		draw_circle(hot[0], 8.0, YELLOW)
		_t(hot[1][0], hot[0] + Vector2(0, -12), 19, YELLOW, 1, null, 5)
		_clicks.append([Rect2(mp - Vector2(26, 26), Vector2(52, 52)), hot[1]])
	for sp in game.spots:
		if sp["kind"] != "pks" and (map_mode == "map" or sp["kind"] == "dworzec") and (_zoom > 2.0 or sp["kind"] in ["board", "dworzec", "bron", "clinic", "urzad"]) and (sp["kind"] != "disc" or _zoom > 3.5):
			var q: Vector2 = at.call(sp["pos"])
			if r.has_point(q):
				_spot_icon(q, sp, 5.0)
	for w in game.roadlife.works:
		_work_mark(at.call(w["A"]), at.call(w["B"]), at.call(w["mid"]), w["kind"], r, 7.0)
	if not game.notorious.demo.is_empty():
		_demo_mark(at.call(game.notorious.demo["pos"]), r, 8.0)
		if _zoom > 2.0:
			_t("Manifestacja: " + game.notorious.demo["q"]["w"], at.call(game.notorious.demo["pos"]) + Vector2(0, 24), 13, Color("#ffd0c0"), 1, null, 4)
	if _zoom > 1.5:
		for c in game.roadlife.cams:
			var q: Vector2 = at.call(c["pos"])
			if r.has_point(q) and game.day > c["dead"] + 1:
				_cam_icon(q, 4.5)
	for e in game.events.today:
		var q: Vector2 = at.call(e["pos"])
		if r.has_point(q):
			_star(q, 10.0, INK)
			_star(q, 8.0, Color("#c98cff"))
			if _zoom > 2.0:
				_t("%s %d-%d" % [e["name"], int(e["h0"]), int(e["h1"])], q + Vector2(0, 22), 13, Color("#e6c8ff"), 1, null, 4)
	if game.missions.active() and game.missions.waypoint() != Vector2.INF:
		var q: Vector2 = at.call(game.missions.waypoint())
		draw_arc(q.clamp(r.position, r.end), 9.0 + 3.0 * sin(Time.get_ticks_msec() / 200.0), 0, TAU, 24, YELLOW, 3.0)
	var me: Vector2 = at.call(game.player_pos())
	draw_circle(me, 6.0, INK)
	draw_circle(me, 4.0, Color.WHITE)
	_t("Kółko myszy albo + i −: powiększenie", r.position + Vector2(10, r.size.y - 10), 13, Color(PAPER, 0.8), 0, null, 3)
	if game.touch:
		for i in 2:
			var b := Rect2(r.end.x - 56, r.position.y + 10 + i * 54, 46, 46)
			_plate(b, TAR, 8, PAPER, 2)
			_t("+" if i == 0 else "−", b.get_center() + Vector2(0, 11), 30, PAPER, 1, FONT_D)
			_clicks.push_front([b, "zoom%d" % (1 if i == 0 else -1)])
	# prawa kolumna: frakcje
	if side < 200.0:
		return
	var x := r.end.x + 16.0
	var y := 40.0
	_t("DOKĄD JEDZIEMY?" if map_mode == "pks" else "KTO TU RZĄDZI", Vector2(x, y), 28, PAPER, 0, FONT_D)
	y += 14.0
	if map_mode == "pks":
		for l in _wrap("Kliknij miejscowość. Bilet kosztuje %d zł. Klik obok albo Esc: zostajesz." % game.PKS_COST, 16, side):
			y += 22.0
			_t(l, Vector2(x, y), 16, PAPER)
		return
	var row := (sz.y - 150.0) / 8.0
	_t("Dziś: " + ("nic szczególnego" if game.events.today.is_empty() else ", ".join(game.events.today.map(func(e): return "%s %d:%02d-%d:%02d" % [e["name"], int(e["h0"]), int(fposmod(e["h0"], 1.0) * 60), int(e["h1"]) % 24, int(fposmod(e["h1"], 1.0) * 60)]))), Vector2(x, y + 14), 14, Color("#e6c8ff"))
	y += 26.0
	for f in game.Factions.ORDER:
		var L: Dictionary = game.Factions.LIST[f]
		var v: float = game.rep_of(f)
		draw_rect(Rect2(x, y + 4, 5, row - 10), Color(L["col"]))
		_t(L["name"], Vector2(x + 14, y + 18), 16, PAPER)
		_t(L["type"], Vector2(x + 14 + _w(L["name"], 16) + 8, y + 18), 12, Color(PAPER, 0.6))
		_t("%+d" % int(v), Vector2(x + side - 4, y + 19), 18, Color("#9be58a") if v >= 0 else Color("#ff9d8a"), 2, FONT_D)
		var yy := y + 34.0
		for l in _wrap(L["goal"], 13, side - 20.0):
			if yy > y + row - 4.0:
				break
			_t(l, Vector2(x + 14, yy), 13, Color(PAPER, 0.8))
			yy += 15.0
		y += row


# ------------------------------------------------------------------ autobus
## Wspolrzedne miast na schemacie polaczen (z ich polozenia geograficznego).
const GEO := {"makow": Vector2(21.0985, 52.8655), "pultusk": Vector2(21.0833, 52.7027), "przasnysz": Vector2(20.8807, 53.0190), "ciechanow": Vector2(20.6197, 52.8814),
	"rozan": Vector2(21.3920, 52.8883), "ostroleka": Vector2(21.5758, 53.0862), "mlawa": Vector2(20.3841, 53.1128), "serock": Vector2(21.0706, 52.5107)}


func _bus_map(sz: Vector2) -> void:
	if sz.x < 300.0:
		return
	_t("ODJAZDY: %s" % String(game.CITY[game.world.region][0]).to_upper(), Vector2(28, 48), 32, PAPER, 0, FONT_D)
	var rows := []
	for id in game.CITY:
		if id != game.world.region:
			rows.append(id)
	var s := minf(sz.y - 90.0, sz.x * 0.52)
	var r := Rect2(sz.x - s - 20.0, 66.0, s, sz.y - 90.0)
	_plate(r, Color("#1a2620"), 10, Color(PAPER, 0.3), 2)
	var at := func(id: String) -> Vector2:
		var g: Vector2 = GEO[id]
		return r.position + Vector2((g.x - 20.25) / 1.45 * r.size.x, (53.20 - g.y) / 0.80 * r.size.y)
	var mp := get_viewport().get_mouse_position()
	var y := 78.0
	var w := r.position.x - 48.0
	var hh := minf(64.0, (sz.y - 130.0) / rows.size())
	for id in rows:
		var b := Rect2(28, y, w, hh - 8.0)
		var fare: int = game.bus_fare(id)
		var km: float = game.BusRideScript.info(game.routes, game.world.region, id)["km"]
		var hot := b.has_point(mp) or mp.distance_to(at.call(id)) < 20.0
		_plate(b, Color("#e8b41f") if hot else TAR, 6)
		var c := INK if hot else PAPER
		_t(game.CITY[id][0], b.position + Vector2(14, hh * 0.5 + 3), 20, c)
		_t("%s km    %d zł" % [("%.0f" % km), fare], Vector2(b.end.x - 14, b.position.y + hh * 0.5 + 3), 17, c, 2)
		_clicks.append([b, id])
		_clicks.append([Rect2((at.call(id) as Vector2) - Vector2(20, 20), Vector2(40, 40)), id])
		var a: Vector2 = at.call(game.world.region)
		var q: Vector2 = at.call(id)
		var d: Array = game.BusRideScript.info(game.routes, game.world.region, id)["p"]
		var back: bool = not game.routes.has(game.world.region + "-" + id)
		var p0 := Vector2(d[0], d[1])
		var p1 := Vector2(d[d.size() - 2], d[d.size() - 1])
		var pts := PackedVector2Array()                          # ksztalt drogi wpisany miedzy oba miasta
		var rot := (q - a) if not back else (a - q)
		var base := a if not back else q
		var ang := rot.angle() - (p1 - p0).angle()
		var sc := rot.length() / maxf(1.0, p0.distance_to(p1))
		for i in range(0, d.size(), 2):
			pts.append(base + ((Vector2(d[i], d[i + 1]) - p0) * sc).rotated(ang))
		draw_polyline(pts, YELLOW if hot else Color(PAPER, 0.35), 4.0 if hot else 2.0, true)
		y += hh
	for id in game.CITY:
		var q: Vector2 = at.call(id)
		var here: bool = id == game.world.region
		draw_circle(q, 9.0, INK)
		draw_circle(q, 7.0, YELLOW if here else Color("#4f8be0"))
		_t(game.CITY[id][0], q + Vector2(0, -14), 15, YELLOW if here else PAPER, 1, null, 4)
	_t("W kieszeni: %s zł. Bez pieniędzy też pojedziesz: różnicę dopiszą do długu." % fmt(game.cash), Vector2(28, sz.y - 14), 14, Color(PAPER, 0.85))


func _bus(sz: Vector2) -> void:
	if game.rain > 0.05:
		_rain(sz)
	var rd = game.ride
	if rd == null:
		return
	var a: String = game.CITY[rd.from_id][0]
	var b: String = game.CITY[rd.to_id][0]
	var u: float = rd.progress()
	var x0 := 70.0
	var x1 := sz.x - 70.0
	_plate(Rect2(24, 18, sz.x - 48, 70), TAR, 10)
	draw_line(Vector2(x0, 50), Vector2(x1, 50), Color(PAPER, 0.35), 5.0)
	draw_line(Vector2(x0, 50), Vector2(lerpf(x0, x1, u), 50), YELLOW, 5.0)
	for q in rd.villages:
		draw_circle(Vector2(lerpf(x0, x1, q[1]), 50), 3.5, PAPER if q[1] > u else YELLOW)
	draw_circle(Vector2(x0, 50), 7.0, GREEN)
	draw_circle(Vector2(x1, 50), 7.0, GREEN)
	draw_rect(Rect2(lerpf(x0, x1, u) - 13, 42, 26, 15), Color("#e8b41f"))
	draw_rect(Rect2(lerpf(x0, x1, u) + 5, 44, 6, 6), INK)
	_t(a, Vector2(x0 - 20, 80), 15, PAPER)
	_t(b, Vector2(x1 + 20, 80), 15, PAPER, 2)
	_t("następna miejscowość: %s  ·  zostało %.0f km" % [rd.next_village(), (1.0 - u) * rd.km], Vector2(sz.x * 0.5, 80), 15, YELLOW, 1)
	# mapka z ksztaltem trasy
	var m := Rect2(24, sz.y - 184, 160, 160)
	_plate(m, TAR, 10)
	var pts := PackedVector2Array()
	for q in rd.shape:
		pts.append(m.position + Vector2(14, 14) + q * 132.0)
	draw_polyline(pts, Color(PAPER, 0.8), 2.5, true)
	var L := 0.0
	for i in range(1, pts.size()):
		L += pts[i].distance_to(pts[i - 1])
	var go := L * u
	for i in range(1, pts.size()):
		var l := pts[i].distance_to(pts[i - 1])
		if go <= l:
			var c := pts[i - 1].lerp(pts[i], go / maxf(l, 0.01))
			draw_circle(c, 6.0, INK)
			draw_circle(c, 4.5, YELLOW)
			break
		go -= l
	var tx := "Dotknij, żeby pominąć" if game.touch else "E: pomiń przejazd"
	var w := _w(tx, 15) + 26.0
	_plate(Rect2(sz.x - w - 24, sz.y - 54, w, 30), TAR, 6)
	_t(tx, Vector2(sz.x - 37, sz.y - 34), 15, PAPER, 2)
	_clicks = [[Rect2(sz.x - w - 60, sz.y - 90, w + 60, 90), "pomin"]]
	_t("© autorzy OpenStreetMap", Vector2(sz.x - 10, sz.y - 6), 10, Color(1, 1, 1, 0.6), 2, null, 2)
