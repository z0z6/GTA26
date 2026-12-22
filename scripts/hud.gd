extends Control
## Interfejs Szarej Strefy: jezyk polskich znakow drogowych i tablic miejscowosci. Wszystko rysowane wektorami w kodzie.
## Czcionki: Anton i Oswald (SIL OFL, katalog fonts/).

const FONT_D: Font = preload("res://fonts/Anton-Regular.ttf")
const FONT_UI_FILE: Font = preload("res://fonts/Oswald-Variable.ttf")
const OVERVIEW: Texture2D = preload("res://data/overview.png")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")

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


func _ready() -> void:
	var fv := FontVariation.new()
	fv.base_font = FONT_UI_FILE
	fv.variation_opentype = {0x77676874: 560}
	font = fv
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn("fire", "OGIEŃ", Vector2(-128, -128), Vector2(104, 104))
	_btn("use", "AUTO", Vector2(-240, -96), Vector2(98, 72))
	_btn("run", "BIEG", Vector2(-120, -214), Vector2(90, 72))
	_btn("gun", "BROŃ", Vector2(-240, -182), Vector2(98, 72))
	_btn("map", "MAPA", Vector2(-232, 14), Vector2(74, 44))
	btns["fire"].button_down.connect(func(): game.btn_fire = true)
	btns["fire"].button_up.connect(func(): game.btn_fire = false)
	btns["run"].button_down.connect(func(): game.btn_sprint = true)
	btns["run"].button_up.connect(func(): game.btn_sprint = false)
	btns["use"].pressed.connect(func(): game.use())
	btns["gun"].pressed.connect(func(): game.next_weapon(1))
	btns["map"].pressed.connect(func(): game.toggle_map())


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
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _last) / 1000.0, 0.0, 0.1)
	_last = now
	for k in ["_msg_t", "_head_t", "_sign_t", "_car_t", "_hurt", "_wflash", "_oflash", "_rep_t"]:
		set(k, maxf(0.0, get(k) - dt * (2.0 if k == "_hurt" else 1.0)))
	var sz := size
	for id in btns:
		btns[id].visible = game.touch and game.state == "play"
	btns["use"].text = "WYJDŹ" if game.pcar != null else "UŻYJ"
	btns["run"].text = "RĘCZNY" if game.pcar != null else "BIEG"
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
		"down":
			_down(sz)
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
		if a.state == "ko" and a.timer > 5.0:
			var c := _scr(a.pos, 0.3)
			for k in 3:
				var an := Time.get_ticks_msec() / 250.0 + TAU * k / 3.0
				_star(c + Vector2(cos(an) * 12, sin(an) * 5 - 8), 4.0, YELLOW)
	for f in game.floats:
		var c: Color = f["col"]
		c.a = clampf(f["t"] / 0.4, 0.0, 1.0)
		_t(f["text"], _scr(f["pos"], 0.4) + Vector2(0, -14 - f["rise"] * 24.0), 17, c, 1, FONT_D, 5)
	if game.state == "play":
		var s: Dictionary = game.near_spot(1.6 if game.pcar != null else 0.95)
		var key := "UŻYJ" if game.touch else "E"
		if not s.is_empty() and (s["kind"] == "garage") == (game.pcar != null):
			var tx: String = s["label"]
			if s["kind"] == "garage":
				tx += "  ·  malowanie i naprawa %d zł" % game.GARAGE_COST
			_prompt(_scr(s["pos"], 0.6) + Vector2(0, -34), key, tx)
		elif game.pcar == null:
			var v = game.near_vehicle()
			if v != null:
				_prompt(_scr(v.pos, 0.4) + Vector2(0, -36), key, v.car_name)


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
	# --- zdrowie, kamizelka, kondycja: pasy na jezdni
	_hp = lerpf(_hp, pl.hp, minf(1.0, dt * 8.0))
	var bx := 198.0
	_lane_bar(Vector2(bx, 20), 160.0, _hp / 100.0, RED if pl.hp < 30.0 and int(t * 4.0) % 2 == 0 else Color("#e9e4d3"), "ZDROWIE")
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
	# --- kasa, dlug, bron
	var rx := sz.x - 18.0
	_t(fmt(game.cash) + " zł", Vector2(rx, 46), 34, PAPER, 2, FONT_D, 7)
	if game.debt > 0.0:
		_t("dług " + fmt(game.debt) + " zł", Vector2(rx, 66), 15, Color("#ffb3a3"), 2, null, 4)
	var hh := int(game.clock * 24.0)
	_t("%02d:%02d" % [hh, int(fposmod(game.clock * 24.0, 1.0) * 60.0)], Vector2(rx, 84), 14, Color(PAPER, 0.85), 2, null, 3)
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
		_rep_plate(Vector2(16, 222), tf)
	# --- zatrzymanie
	if game.arrest > 0.05:
		var p := _scr(pl.pos, 0.5) + Vector2(0, -52)
		_plate(Rect2(p.x - 52, p.y - 8, 104, 16), TAR, 4)
		draw_rect(Rect2(p.x - 49, p.y - 5, 98 * clampf(game.arrest / 1.5, 0, 1), 10), Color("#6d8dff"))
		_t("ZATRZYMANIE! UCIEKAJ", p + Vector2(0, -14), 15, PAPER, 1, FONT_D, 4)
	# --- tablica miejscowosci
	if _sign_t > 0.0:
		var a := clampf(_sign_t / 0.5, 0, 1) * clampf((3.4 - _sign_t) / 0.25, 0, 1)
		var w := _w(_sign, 30) + 48.0
		var r := Rect2(sz.x * 0.5 - w * 0.5, 62, w, 48)
		_plate(r, Color(GREEN, a), 8, Color(1, 1, 1, a), 3)
		_t(_sign, Vector2(sz.x * 0.5, r.position.y + 35), 30, Color(1, 1, 1, a), 1)
	if _car_t > 0.0 and game.pcar != null:
		_t(_car, Vector2(sz.x * 0.5, sz.y - 40), 22, Color(PAPER, clampf(_car_t, 0, 1)), 1, FONT_D, 6)
	if game.pcar != null:
		var kmh := int(absf(game.pcar.speed) * ScaleCfg.METRES_PER_TILE * 3.6 * 0.72)
		_t("%d km/h" % kmh, Vector2(sz.x * 0.5, sz.y - 12), 15, Color(PAPER, 0.9), 1, null, 4)
	# --- naglowek i komunikat
	if _head_t > 0.0:
		var a := clampf(_head_t / 0.6, 0, 1) * clampf((7.0 - _head_t) / 0.25, 0, 1)
		var lines := _wrap(_head_sub, 18, minf(620.0, sz.x - 80.0))
		var h := 66.0 + lines.size() * 23.0
		var w := 0.0
		for l in lines:
			w = maxf(w, _w(l, 18))
		w = maxf(w, _w(_head.to_upper(), 34, FONT_D)) + 56.0
		var r := Rect2(sz.x * 0.5 - w * 0.5, sz.y * 0.60, w, h)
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
		var r := Rect2(sz.x * 0.5 - w * 0.5 - 16, sz.y - 66 - lines.size() * 22.0, w + 32, lines.size() * 22.0 + 14)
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


func _minimap(r: Rect2) -> void:
	var pp: Vector2 = game.player_pos()
	var span := 74.0 if game.pcar == null else 120.0                 # kafle od srodka
	_plate(r.grow(3), INK, 9, PAPER, 2)
	var src := Rect2((pp - Vector2(span, span)) * 0.5, Vector2(span, span))
	draw_texture_rect_region(OVERVIEW, r, src)
	var k := r.size.x / (span * 2.0)
	var put := func(w: Vector2) -> Vector2:
		return r.get_center() + (w - pp) * k
	_route_t -= 0.016
	if _route_t <= 0.0:
		_route_t = 1.2
		var wp: Vector2 = game.missions.waypoint() if game.missions.active() else Vector2.INF
		_route = game.world.roads.route(pp, wp) if wp != Vector2.INF else PackedVector2Array()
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
		"kasa":
			draw_circle(q, r, GREEN)
			_t("K", q + Vector2(0, r * 0.75), int(r * 2.0), PAPER, 1, FONT_D)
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
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.05, 0.06, 0.52))
	var c := sz * 0.5
	var w := minf(640.0, sz.x - 40.0)
	var r := Rect2(c.x - w * 0.5, c.y - 168, w, 150)
	_plate(r, GREEN, 14, Color.WHITE, 5)
	_t("SZARA STREFA", Vector2(c.x, r.position.y + 86), 74, Color.WHITE, 1, FONT_D)
	_t("Maków Mazowiecki i okolice, 10 km dookoła Rynku", Vector2(c.x, r.position.y + 126), 20, Color(1, 1, 1, 0.92), 1)
	# tabliczka "koniec" jak przy wyjezdzie z miejscowosci
	var r2 := Rect2(c.x - 230, c.y + 8, 460, 44)
	_plate(r2, YELLOW, 8, INK, 3)
	var tap := "Dotknij, żeby zacząć" if game.touch else "Enter albo klik: zaczynamy"
	_t(tap, Vector2(c.x, r2.position.y + 30), 22, Color(INK, 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() / 500.0))), 1)
	var help := ["WASD ruch i jazda   ·   E wsiądź / użyj   ·   mysz albo spacja atak   ·   Q / Tab / kółko broń", "Shift bieg   ·   spacja w aucie: ręczny   ·   M mapa   ·   R radio   ·   H klakson   ·   Esc pauza"]
	if game.touch:
		help = ["Lewa strona ekranu: ruch i jazda. Po prawej: ogień, użyj, bieg, broń, mapa."]
	for i in help.size():
		_t(help[i], Vector2(c.x, c.y + 88 + i * 24), 16, PAPER, 1, null, 4)
	_t("Mapa: © autorzy OpenStreetMap (ODbL). Frakcje, firmy i postacie są zmyślone.", Vector2(c.x, sz.y - 16), 13, Color(PAPER, 0.8), 1, null, 3)


func _pause(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.04, 0.05, 0.6))
	var c := sz * 0.5
	_plate(Rect2(c.x - 210, c.y - 90, 420, 170), TAR, 12, PAPER, 3)
	_t("PAUZA", Vector2(c.x, c.y - 34), 44, PAPER, 1, FONT_D)
	_t("Esc wraca do gry. Postęp zapisuje się sam.", Vector2(c.x, c.y + 4), 17, PAPER, 1)
	var s: Dictionary = game.stats
	_t("Zlecenia %d   ·   nokauty %d   ·   pożyczone auta %d" % [s["missions"], s["ko"], s["stolen"]], Vector2(c.x, c.y + 40), 16, YELLOW, 1)


func _down(sz: Vector2) -> void:
	var k := clampf((4.2 - game.down_t) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.05, 0.06, 0.62 * k))
	var sor: bool = game.down_kind == "sor"
	var a := "NA SOR" if sor else "NA DOŁEK"
	var b := "Szpital w Makowie. Czas oczekiwania: osiem godzin, ale ciebie przyjmą od ręki." if sor else "Komenda. Broń zostaje w depozycie, portfel lżejszy, kawa niedobra."
	var c := sz * 0.5
	var w := maxf(_w(b, 18) + 50.0, 420.0)
	_plate(Rect2(c.x - w * 0.5, c.y - 70, w, 128), PAPER if sor else BLUE, 12, RED if sor else PAPER, 5)
	_t(a, Vector2(c.x, c.y + 4), 62, RED if sor else PAPER, 1, FONT_D)
	_t(b, Vector2(c.x, c.y + 38), 18, INK if sor else PAPER, 1)


func _shop_items() -> Array:
	var o := [["apteczka", "Oscypek regeneracyjny", 60, "Pełne zdrowie"], ["kamizelka", "Kamizelka odblaskowa", 200, "Pancerz 100"]]
	for id in game.Weapons.ORDER:
		var w: Dictionary = game.Weapons.LIST[id]
		if w["cost"] > 0:
			o.append([id, w["name"], w["cost"], "+%d" % w["box"]])
	return o


func _shop(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.04, 0.05, 0.6))
	_clicks.clear()
	var list := _shop_items()
	var cols := 2
	var cw := minf(400.0, (sz.x - 60.0) / 2.0)
	var rows := int(ceil(list.size() / 2.0))
	var h := rows * 40.0 + 92.0
	var r := Rect2(sz.x * 0.5 - cw - 16, maxf(8.0, sz.y * 0.5 - h * 0.5), cw * 2 + 32, h)
	_plate(r, Color(0.12, 0.10, 0.12, 0.97), 12, Color("#b0508a"), 4)
	_t("JARMARK", r.position + Vector2(22, 44), 34, PAPER, 0, FONT_D)
	_t("W kieszeni: %s zł" % fmt(game.cash), Vector2(r.end.x - 22, r.position.y + 40), 19, YELLOW, 2)
	for i in list.size():
		var it: Array = list[i]
		var q := Rect2(r.position + Vector2(12 + (i % cols) * (cw + 8), 60 + (i / cols) * 40.0), Vector2(cw, 35))
		var can: bool = game.cash >= it[2]
		_plate(q, Color(1, 1, 1, 0.09 if can else 0.03), 6)
		if i < 2:
			draw_circle(q.position + Vector2(20, 17), 9, Color("#ff9a9a") if i == 0 else Color("#ff8a1f"))
		else:
			_weapon_icon(it[0], q.position + Vector2(20, 17), 22.0)
		var a := 1.0 if can else 0.45
		_t(it[1], q.position + Vector2(42, 23), 16, Color(PAPER, a))
		_t("%s   %s zł" % [it[3], fmt(it[2])], Vector2(q.end.x - 10, q.position.y + 23), 15, Color(YELLOW, a), 2)
		_clicks.append([q, it[0]])
	_t("Kliknij, żeby kupić. E albo Esc zamyka.", Vector2(sz.x * 0.5, r.end.y - 12), 14, Color(PAPER, 0.8), 1)
	_clicks.append([Rect2(r.end.x - 60, r.end.y - 30, 60, 30), "zamknij"])


func shop_key(i: int) -> void:
	var l := _shop_items()
	if i < l.size():
		game.buy(l[i][0])


func click(p: Vector2) -> void:
	for c in _clicks:
		if (c[0] as Rect2).has_point(p):
			if game.state == "shop":
				if c[1] == "zamknij":
					game.state = "play"
				else:
					game.buy(c[1])
			elif game.state == "map" and map_mode == "pks":
				game.pks_to(c[1][1], c[1][0])
			return
	if game.state == "map" or game.state == "shop":
		game.state = "play"


func _map(sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color("#0d0f12"))
	_clicks.clear()
	var s := sz.y - 24.0
	var side := maxf(0.0, sz.x - s - 36.0)
	var r := Rect2(12, 12, s, s)
	draw_texture_rect(OVERVIEW, r, false)
	var k := s / float(game.world.w)
	for i in range(1, _route.size()):
		draw_line(r.position + _route[i - 1] * k, r.position + _route[i] * k, YELLOW, 2.0)
	var mp := get_viewport().get_mouse_position()
	for p in game.world.places:
		var q: Vector2 = r.position + p[1] * k
		var hot := map_mode == "pks" and mp.distance_to(q) < 9.0
		if map_mode == "pks":
			draw_circle(q, 5.0 if not hot else 8.0, Color("#4f8be0"))
			_clicks.append([Rect2(q - Vector2(9, 9), Vector2(18, 18)), p])
		else:
			draw_circle(q, 2.0, Color(PAPER, 0.7))
		_t(p[0], q + Vector2(0, -6 if not hot else -10), 9 if not hot else 16, Color(PAPER, 0.85 if not hot else 1.0), 1, null, 3)
	if map_mode == "pks":
		var q0: Vector2 = game.world.place_pos("Rynek")
		var q: Vector2 = r.position + q0 * k
		draw_circle(q, 7.0, Color("#4f8be0"))
		_clicks.append([Rect2(q - Vector2(12, 12), Vector2(24, 24)), ["Maków Mazowiecki", q0]])
	for sp in game.spots:
		if sp["kind"] != "pks" and (sp["kind"] == "board" or map_mode == "map"):
			_spot_icon(r.position + sp["pos"] * k, sp, 5.0)
	if game.missions.active() and game.missions.waypoint() != Vector2.INF:
		var q: Vector2 = r.position + game.missions.waypoint() * k
		draw_arc(q, 9.0 + 3.0 * sin(Time.get_ticks_msec() / 200.0), 0, TAU, 24, YELLOW, 3.0)
	var me: Vector2 = r.position + game.player_pos() * k
	draw_circle(me, 6.0, INK)
	draw_circle(me, 4.0, Color.WHITE)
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
	var row := (sz.y - 90.0) / 8.0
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
