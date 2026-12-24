extends Node3D
## Czlowiek (albo krasnal): przechodzien, czlonek frakcji lub funkcjonariusz. Zachowanie zalezy od frakcji (factions.gd → beh).

const CharacterScript := preload("res://scripts/character.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")
const Models := preload("res://scripts/models.gd")

var game
var world
var fac := "ped"
var info := {}
var pos := Vector2.ZERO
var facing := Vector2(0, 1)
var ch
var radius := 0.12
var hp := 25.0
var hp_max := 25.0
var spd := 1.2
var weapon := ""
var cd := 0.0
var state := "idle"                 # idle, wander, flee, guard, fight, ko
var timer := 1.0
var goal := Vector2.ZERO
var home := Vector2.ZERO
var target = null                   # gracz, Actor albo null
var stun := 0.0
var slow := 0.0
var foam := 0.0
var stone := 0.0
var burn := 0.0
var _burn_by = null
var mission := false
var boss := false
var angry := 0.0                    # sprowokowany: atakuje gracza bez wzgledu na szacun
var loot := 0.0
var say := ""
var say_t := 0.0
var say_cd := 3.0
var think_t := 0.0
var orbit := 1.0
var push := Vector2.ZERO
var label := ""
var post := false                   # policjant na kontroli drogowej: stoi, dopoki nie ma dymu
var vid := 0                        # ktory glos ma ta osoba
var star := ""                      # znana osoba: klucz w notorious.gd → WHO
var sd := {}                        # jej pamiec: cele, zegary, humory
var _foot := 0.0
var _scream := 0.0


func setup(g, faction: String, p: Vector2, opt := {}) -> void:
	game = g
	world = g.world
	fac = faction
	pos = p
	home = p
	boss = opt.get("boss", false)
	mission = opt.get("mission", false)
	var kind := fac
	if fac == "ped":
		kind = "npc"
	elif fac == "windyk":
		kind = ["wind", "chw", "kon", "kom"][game.rng.randi() % 4]
	var m: Dictionary = opt["m"] if opt.has("m") else Models.person(kind, game.rng, boss)
	label = m["name"]
	ch = CharacterScript.new()
	add_child(ch)
	ch.setup(m["mesh"], m["scale"])
	radius = 0.24 * ScaleCfg.PEOPLE * float(m["scale"])
	orbit = 1.0 if game.rng.randf() < 0.5 else -1.0
	vid = game.rng.randi() % 60
	if fac == "ped":
		spd = game.rng.randf_range(0.55, 0.95)
		hp = 25.0
		state = "idle"
		loot = game.rng.randi_range(5, 60)
		star = opt.get("star", "")
		if star != "":
			label = game.NotoriousScript.WHO[star]["name"]
			hp = 55.0
	else:
		info = game.Factions.info(fac)
		hp = info["hp"] * (3.2 if boss else 1.0)
		spd = info["spd"] * game.rng.randf_range(0.92, 1.08)
		var gs: Array = info["guns"]
		weapon = gs[game.rng.randi() % gs.size()] if not boss else gs[0]
		if boss:
			label = info.get("boss", label)
		state = "guard"
		loot = game.rng.randi_range(20, 90) * (6 if boss else 1)
	hp_max = hp
	facing = Vector2.from_angle(game.rng.randf() * TAU)
	timer = game.rng.randf_range(0.4, 3.0)
	say_cd = game.rng.randf_range(2.0, 12.0)
	position = Vector3(pos.x, 0, pos.y)


func is_law() -> bool:
	return game.Factions.LAW.has(fac)


func speak(t: String, dur := 2.2) -> void:
	if say_t > 0.6:
		return
	say = t
	say_t = dur
	game.sfx.voice(vid, pos, t.length() > 24, base_sc())


func base_sc() -> float:
	return ch.base_scale if ch != null else 1.0


func alarm(from: Vector2, panic := 1.0) -> void:
	if fac != "ped" or state == "ko":
		return
	var away := pos - from
	goal = away.normalized() if away.length() > 0.01 else Vector2.from_angle(game.rng.randf() * TAU)
	state = "flee"
	timer = 1.6 + panic * 2.0
	if game.rng.randf() < 0.5:
		speak(["Ratunku!", "Co jest?!", "Ludzie, co się dzieje!", "Dzwonię na straż!", "Uciekajmy!"][game.rng.randi() % 5], 1.8)


func hurt(d: float, from: Vector2, by, imp := 0.0) -> void:
	if state == "ko":
		return
	hp -= d
	ch.flash()
	push += (pos - from).normalized() * imp
	if fac == "ped":
		if star == "" or not game.notorious.on_hurt(self, by):
			alarm(from, 1.5)
	elif by == game.player:
		angry = 14.0
		target = game.player
		game.rouse(fac, pos)
	elif by != null and by is Node3D and target == null:
		target = by
	if hp <= 0.0:
		_ko(by)


func _ko(by) -> void:
	state = "ko"
	timer = 9.0
	hp = 0.0
	ch.rotation.x = -PI * 0.5
	ch.position.y = 0.07
	ch.animate(0.0, 0.1)
	say_t = 0.0
	speak(["Ała…", "Leżę.", "Moje plecy!", "Poproszę przerwę.", "Dość na dziś."][game.rng.randi() % 5], 2.0)
	game.on_ko(self, by)


## Czy ta postac jest teraz wroga wobec gracza.
func hostile() -> bool:
	if fac == "ped":
		return false
	if is_law():
		return game.heat_level() > 0
	if fac == "windyk":
		return mission or game.debt > 0.0
	return mission or angry > 0.0 or game.rep_of(fac) <= -30.0


func _pick_target() -> void:
	target = null
	var bd := 9.0 if not mission and fac != "windyk" else 40.0
	if is_law():
		bd = 18.0
	if hostile() and game.state == "play":
		var d: float = pos.distance_to(game.player_pos())
		if d < bd:
			target = game.player
			bd = d
	if is_law():
		return
	var foes: Array = info.get("foes", [])
	for a in game.actors:
		if a == self or a.state == "ko" or a.fac == fac or a.fac == "ped":
			continue
		if foes.has(a.fac):
			var d: float = pos.distance_to(a.pos)
			if d < minf(bd, 6.5):
				bd = d
				target = a


func _tpos() -> Vector2:
	return game.player_pos() if target == game.player else target.pos


func _speed() -> float:
	var s := spd
	match info.get("beh", ""):
		"night":
			s *= lerpf(0.9, 1.45, game.night_cur)
		"wet":
			if game.rain > 0.3 or world.under_at(pos + Vector2(3, 0)) == 7 or world.under_at(pos - Vector2(3, 0)) == 7:
				s *= 1.8
	if slow > 0.0:
		s *= 0.38
	s *= clampf(1.0 - foam * 0.3, 0.1, 1.0)
	return s * world.speed_at(pos)


func tick(dt: float) -> void:
	if say_t > 0.0:
		say_t -= dt
	if state == "ko":
		timer -= dt
		return
	for k in ["cd", "slow", "stun", "angry"]:
		var v: float = get(k)
		if v > 0.0:
			set(k, v - dt)
	if foam > 0.0 and stone <= 0.0:
		foam = maxf(0.0, foam - dt * 0.4)
	if stone > 0.0:
		stone -= dt
		if stone <= 0.0:
			foam = 0.0
			ch.mat.set_shader_parameter("tint", Color.WHITE)
	if burn > 0.0:
		burn -= dt
		if game.rng.randf() < dt * 14.0:
			game.fx.fire_puff(pos, 0.22)
		hp -= 7.0 * dt
		if hp <= 0.0:
			_ko(_burn_by)
			return
	if push.length_squared() > 0.001:
		_move(push * dt * 5.0)
		push *= exp(-6.0 * dt)
	var mv := Vector2.ZERO
	var sp := 0.0
	if stun <= 0.0 and stone <= 0.0:
		if fac == "ped":
			var r := _ped(dt)
			mv = r[0]
			sp = r[1]
		else:
			var r := _fighter(dt)
			mv = r[0]
			sp = r[1]
	if mv != Vector2.ZERO:
		var p0 := pos
		_move(mv * sp * dt)
		if pos.distance_to(p0) < sp * dt * 0.25:
			timer -= dt * 3.0
			_move(Vector2(-mv.y, mv.x) * orbit * sp * dt)
			if game.rng.randf() < dt * 2.0:
				orbit = -orbit
	if mv != Vector2.ZERO:
		_foot += sp * dt
		if _foot > 0.85:
			_foot = 0.0
			if pos.distance_squared_to(game.cam_pos) < 60.0:
				game.sfx.step(pos, 0.10)
	ch.animate(sp if mv != Vector2.ZERO else 0.0, dt)
	ch.face(facing, dt)
	position = Vector3(pos.x, 0, pos.y)


func _move(d: Vector2) -> void:
	var nx := pos + Vector2(d.x, 0.0)
	if not world.blocked(nx, radius):
		pos = nx
	var ny := pos + Vector2(0.0, d.y)
	if not world.blocked(ny, radius):
		pos = ny


func _ped(dt: float) -> Array:
	var rng: RandomNumberGenerator = game.rng
	timer -= dt
	say_cd -= dt
	think_t -= dt
	if think_t <= 0.0 and sd.get("block", 0.0) <= 0.0:
		think_t = 0.3
		for c in game.vehicles:
			var rel: Vector2 = pos - c.pos
			if absf(c.speed) > 1.5 and rel.length_squared() < 16.0:
				var ahead: float = rel.dot(c.dir) * signf(c.speed)
				if ahead > 0.0 and absf(rel.dot(c.perp())) < 0.6:
					goal = c.perp() * (1.0 if rel.dot(c.perp()) >= 0.0 else -1.0)
					state = "flee"
					timer = 0.7
					if rng.randf() < 0.3:
						speak("Jak jedziesz?!")
	if star != "" and state != "flee":
		return game.notorious.act(self, dt)
	if say_cd <= 0.0:
		say_cd = rng.randf_range(12.0, 45.0)
		if state != "flee":
			speak(game.ped_line() if rng.randf() < 0.5 else ["Dzień dobry.", "Znowu korek na Mickiewicza.", "W Zalewie woda ciepła?", "Do sklepu idę.", "Podobno mają rondo budować.",
				"Pani, a słyszała pani?", "Gdzie ten autobus?", "Krasnal mi portfel zabrał!", "Kiedyś to było."][rng.randi() % 9])
	match state:
		"idle":
			if timer <= 0.0:
				for i in 8:
					var t := pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 9.0)
					var u: int = world.under_at(t)
					if world.blocked(t, radius) or u == 7 or u == 6 or u == 4 or world.is_road_at(t):
						continue
					goal = t
					state = "wander"
					timer = 14.0
					break
				if state == "idle":
					timer = 1.0
		"wander":
			var to := goal - pos
			if to.length() < 0.3 or timer <= 0.0:
				state = "idle"
				timer = rng.randf_range(0.6, 4.0)
			else:
				facing = to.normalized()
				return [facing, spd * world.speed_at(pos)]
		"flee":
			if timer <= 0.0:
				state = "idle"
				timer = rng.randf_range(0.5, 2.0)
			else:
				facing = goal
				return [goal, 2.3]
	return [Vector2.ZERO, 0.0]


func _fighter(dt: float) -> Array:
	var rng: RandomNumberGenerator = game.rng
	think_t -= dt
	say_cd -= dt
	if think_t <= 0.0:
		think_t = 0.35 + rng.randf() * 0.2
		_pick_target()
		if info.get("beh", "") == "calm":
			for a in game.actors:
				if a != self and a.fac == fac and a.state != "ko" and a.pos.distance_squared_to(pos) < 6.0:
					hp = minf(hp_max, hp + 1.6)
	if target != null and target != game.player and (not is_instance_valid(target) or target.state == "ko"):
		target = null
	if say_cd <= 0.0:
		say_cd = rng.randf_range(5.0, 14.0)
		if target != null or rng.randf() < 0.4:
			var lines: Array = info["say"]
			speak(lines[rng.randi() % lines.size()], 2.4)
	if state == "flee":
		timer -= dt
		if timer <= 0.0:
			state = "guard"
		var aw: Vector2 = (pos - game.player_pos()).normalized()
		facing = aw
		return [aw, _speed() * 1.15]
	if post and game.heat_level() == 0:
		return [Vector2.ZERO, 0.0]
	if target == null:
		timer -= dt
		if timer <= 0.0:
			timer = rng.randf_range(1.5, 5.0)
			goal = home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 4.0)
		var to := goal - pos
		if to.length() > 0.35 and not world.is_solid_at(goal):
			facing = to.normalized()
			return [facing, _speed() * 0.42]
		return [Vector2.ZERO, 0.0]
	# --- walka
	var tp := _tpos()
	var off := tp - pos
	var d := off.length()
	var sees: bool = d < 8.0 and world.los(pos, tp)
	var w: Dictionary = game.Weapons.LIST[weapon]
	var rg: float = w["range"]
	var in_car: bool = target == game.player and game.pcar != null
	if sees:
		facing = off.normalized()
	if cd <= 0.0 and sees and d < rg * 0.92 + (0.35 if in_car else 0.0):
		cd = maxf(float(w["cd"]) * rng.randf_range(2.2, 3.4), 0.7)
		if fac == "windyk" and target == game.player and not in_car:
			game.on_debt_touch(self)
		elif info.get("beh", "") == "thief" and target == game.player and not in_car:
			game.on_theft(self)
		elif is_law() and target == game.player and d < 0.8 and not in_car:
			pass                                          # zatrzymanie liczy main.gd
		else:
			game.combat.fire(self, weapon, pos, facing.rotated(rng.randf_range(-0.09, 0.09)), tp)
	var go := off.normalized()
	if not sees or d > 7.0:
		if target == game.player:
			var nt: Vector2 = game.flow.next_target(pos)
			if nt != Vector2.ZERO:
				go = (nt - pos).normalized()
	var s := _speed()
	var want := rg * 0.6
	match info.get("beh", ""):
		"ambush":
			if d > 5.5 and sees and angry <= 0.0 and not mission:
				return [Vector2.ZERO, 0.0]
			s *= 1.2 if d < 5.5 else 1.0
		"kite":
			want = rg * 0.8
			if d < rg * 0.45:
				return [-go, s]
		"orbit":
			if d < 3.2 and sees:
				var tang := Vector2(-go.y, go.x) * orbit
				return [(tang + go * clampf(d - 2.4, -0.7, 0.7)).normalized(), s]
		"charge", "hunt", "thief":
			want = 0.35
	if is_law():
		want = 0.4 if (in_car == false and game.heat_level() <= 3) else rg * 0.6
	if in_car:
		want = maxf(want, 0.5)
	if d < want and sees:
		return [Vector2.ZERO, 0.0]
	for o in game.actors:
		if o != self and o.state != "ko" and o.fac == fac:
			var q: Vector2 = pos - o.pos
			var od := q.length()
			if od > 0.001 and od < 0.4:
				go += q / od * 0.7
	if not sees:
		facing = go.normalized()
	return [go.normalized(), s]
