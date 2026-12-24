extends Node3D
## Pojazd: jedna fizyka dla gracza, ruchu ulicznego, sluzb i uciekinierow. Jednostki: kafle (4,32 m), sekundy.
## mode: parked, traffic, player, chase (sluzby/frakcja), flee (cel zlecenia), block (blokada), wreck

const Cars := preload("res://scripts/cars.gd")
const ROLL := [1.0, 0.95, 0.9, 0.95, 0.62, 0.72, 0.42, 1.0, 1.0, 1.0, 1.0, 0.7, 1.0, 1.0, 1.0, 1.0]

var game
var world
var pos := Vector2.ZERO
var ang := 0.0
var dir := Vector2.RIGHT
var vel := Vector2.ZERO
var speed := 0.0
var length := 1.0
var width := 0.42
var body := 1
var car_name := ""
var brand := -1                     # marka (cars.gd): razem z typem daje model
var spec: Array = []                # osiagi tego modelu
var star := ""                      # znany kierowca (notorious.gd)
var rush := 1.0                     # > 1: jezdzi szybciej niz inni
var _driver: Node3D                 # widoczny tylko w kabriolecie
var mode := "parked"
var fac := ""
var hp := 80.0
var hp_max := 80.0
var own := false                    # auto gracza: kupione albo oddane, nie kradzione
var jam := false                    # stoi w korku
var keep := false                   # auto ze zlecenia: nie znika
var stall := 0.0                    # zgaszony silnik (prad, fotoradar)
var burn := 0.0
var foam := 0.0
var honk_cd := 0.0
var siren := false
var crew := 2                       # ilu ludzi wysiadzie z wozu poscigowego
var thrown := 0.0                   # leci rzucone magnesem: taranuje
var mesh_i: MeshInstance3D
var cruise := 3.0
var pa := -1
var pb := -1
var pway := -1
var pn: Array = []
var _path := PackedVector2Array()
var _path_t := 0.0
var _stuck := 0.0
var _rev := 0.0
var _smoke_t := 0.0
var _in_thr := 0.0
var idle_t := 0.0


func perp() -> Vector2:
	return Vector2(-dir.y, dir.x)


func setup(g, btype: int, p: Vector2, a: float, md: String, faction := "", opt := {}) -> void:
	game = g
	world = g.world
	body = btype
	pos = p
	ang = a
	mode = md
	fac = faction
	var paint := Color(0, 0, 0, 0)
	if opt.has("paint"):
		paint = opt["paint"]
	if faction != "":
		paint = Color(game.Factions.info(faction).get("paint", "#808080"))
	var m: Dictionary = Cars.build(btype, game.rng, paint, opt)
	length = m["length"]
	width = m["width"]
	car_name = m["name"]
	brand = m["brand"]
	spec = m["spec"]
	star = opt.get("star", "")
	mesh_i = MeshInstance3D.new()
	mesh_i.mesh = m["mesh"]
	mesh_i.material_override = world.car_mat
	mesh_i.scale = Vector3.ONE * float(m["scale"])
	add_child(mesh_i)
	if body == 15:
		_seat_driver()
	hp = spec[4]
	hp_max = hp
	_sync()


func _sync() -> void:
	dir = Vector2.from_angle(ang)
	position = Vector3(pos.x, 0.0, pos.y)
	rotation.y = atan2(-dir.x, -dir.y)


## Kierowca w otwartym aucie: glowa i ramiona nad fotelem.
func _seat_driver() -> void:
	var m: Dictionary = game.Models.person("npc", game.rng)
	var mi := MeshInstance3D.new()
	mi.mesh = m["mesh"]
	mi.material_override = world.obj_mat
	mi.scale = Vector3.ONE * float(m["scale"]) * 1.25 * game.ScaleCfg.PEOPLE
	mi.position = Vector3(-width * 0.21, 0.02, length * 0.04)
	add_child(mi)
	_driver = mi


func occupied() -> bool:
	return mode == "traffic" or mode == "chase" or mode == "flee" or mode == "player"


func corners() -> Array:
	var f := dir * length * 0.5
	var s := perp() * width * 0.5
	return [pos + f + s, pos + f - s, pos - f + s, pos - f - s, pos + s, pos - s, pos + f, pos - f]


func overlaps(p: Vector2, r: float) -> bool:
	var rel := p - pos
	return absf(rel.dot(dir)) < length * 0.5 + r and absf(rel.dot(perp())) < width * 0.5 + r


func _wall() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for c in corners():
		if world.is_solid_at(c):
			sum += c
			n += 1
	return Vector2.INF if n == 0 else sum / n


func physics(dt: float, thr: float, steer: float, hand: bool) -> void:
	var sp: Array = spec
	_in_thr = thr
	if stall > 0.0:
		stall -= dt
		thr = 0.0
	if foam > 0.0:
		foam = maxf(0.0, foam - dt * 0.35)
		thr *= clampf(1.0 - foam * 0.4, 0.0, 1.0)
	var c: int = world.class_at(pos)
	var roll: float = lerpf(ROLL[c], 1.0, sp[6])
	if c == 7:
		roll = 1.0
	var top: float = sp[0] * roll
	if body == 13 and mode == "player" and game.hs.get("charge", 0.0) > 0.0:
		top *= 1.45
	var vf := vel.dot(dir)
	var vr := vel.dot(perp())
	if thr > 0.0:
		if vf < 0.0:
			vf += 12.0 * dt
		elif vf < top:
			vf += float(sp[1]) * thr * clampf(1.25 - vf / top, 0.05, 1.0) * dt
	elif thr < 0.0:
		if vf > 0.3:
			vf = maxf(0.0, vf - 13.0 * -thr * dt)
		else:
			vf = maxf(vf - float(sp[1]) * 0.7 * dt, -top * 0.35)
	else:
		vf = move_toward(vf, 0.0, 1.8 * dt)
	if absf(vf) > top:
		vf = move_toward(vf, top * signf(vf), 9.0 * dt)
	if foam > 0.8:
		vf = move_toward(vf, 0.0, 10.0 * dt)
	var slip: bool = game.combat.slippery(pos)
	var grip: float = sp[2]
	if hand:
		grip = 1.5
		vf = move_toward(vf, 0.0, 3.5 * dt)
	if slip:
		grip = 0.35
	elif game.rain > 0.3:
		grip *= 0.7
	vr *= exp(-grip * dt)
	vel = dir * vf + perp() * vr
	var turn: float = steer * float(sp[3]) * clampf(vf / 2.2, -1.0, 1.0) / (1.0 + absf(vf) * 0.045)
	if hand:
		turn *= 1.45
	if slip and absf(vf) > 1.0:
		turn += sin(game.time * 7.0 + pos.x) * 2.2
	var ang0 := ang
	ang = wrapf(ang + turn * dt, -PI, PI)
	dir = Vector2.from_angle(ang)
	if (absf(vr) > 1.8 or (hand and absf(vf) > 3.0)) and _near_cam():
		game.fx.skid_car(self)
	var stepn := maxi(1, int(ceil(vel.length() * dt / 0.2)))
	for i in stepn:
		var p0 := pos
		pos += vel * dt / stepn
		var hit := _wall()
		if hit != Vector2.INF:
			pos = p0
			ang = ang0
			dir = Vector2.from_angle(ang)
			var n := (pos - hit).normalized()
			var vn := vel.dot(n)
			if vn < 0.0:
				vel -= n * vn * 1.3
				_bump(-vn, hit)
			if _wall() != Vector2.INF:
				pos += n * 0.06
			break
	speed = vel.dot(dir)
	_sync()


func _near_cam() -> bool:
	return pos.distance_squared_to(game.cam_pos) < 900.0


func _bump(v: float, at: Vector2) -> void:
	if v < 1.6:
		return
	damage((v - 1.6) * 4.0, null)
	if _near_cam():
		game.fx.spark_burst(at, int(clampf(v * 1.5, 3, 12)), 3.5)
		game.sfx.at("crash", at, clampf(v / 9.0, 0.2, 1.0))
	if mode == "player":
		game.shake = maxf(game.shake, clampf(v * 0.05, 0.05, 0.5))


func damage(d: float, by) -> void:
	if mode == "wreck":
		return
	hp -= d
	if by == game.player and d > 1.0:
		if mode == "chase" and game.Factions.LAW.has(fac):
			game.crime(6.0, pos)
		elif mode == "traffic":
			game.crime(2.0, pos)
			panic()
	if hp <= 0.0 and burn <= 0.0:
		burn = 2.2
		if mode == "traffic" or mode == "chase" or mode == "flee":
			game.bail_out(self)


func panic() -> void:
	if mode == "traffic":
		cruise = 7.0


func explode() -> void:
	mode = "wreck"
	burn = 0.0
	siren = false
	idle_t = 0.0
	mesh_i.material_override = game.wreck_mat
	vel *= 0.3
	game.on_vehicle_exploded(self)


func perp_push(imp: Vector2) -> void:
	vel += imp / mass()


func mass() -> float:
	return spec[5]


# ------------------------------------------------------------------ prowadzenie
func start_traffic(r: Dictionary, forward: bool) -> void:
	forward = forward or world.roads.one_way(r["way"])
	pa = r["a"] if forward else r["b"]
	pb = r["b"] if forward else r["a"]
	pway = r["way"]
	pn = world.roads.next_node(pa, pb, game.rng)
	cruise = float(world.roads.SPEED[world.roads.kind(pway)]) * game.rng.randf_range(0.45, 0.62)
	var d: Vector2 = (world.roads.nodes[pb] - world.roads.nodes[pa]).normalized()
	ang = d.angle()
	pos = r["p"] + Vector2(-d.y, d.x) * _lane(pway)
	vel = d * cruise * 0.7
	_sync()


func _lane(wi: int) -> float:
	return maxf(0.0, minf(world.roads.width(wi) * 0.25, world.roads.width(wi) * 0.5 - width * 0.5 - 0.03))


func _lane_target(look: float) -> Vector2:
	var A: Vector2 = world.roads.nodes[pa]
	var B: Vector2 = world.roads.nodes[pb]
	var d := B - A
	var l := d.length()
	d /= maxf(l, 0.001)
	var s := (pos - A).dot(d)
	if s + 0.35 >= l or pos.distance_to(B) < 0.6:
		if pn.is_empty():
			return B
		var old := pb
		pa = pb
		pb = pn[0]
		pway = pn[1]
		pn = world.roads.next_node(old if pa != old else pa, pb, game.rng)
		if pn.is_empty() or pn[0] == pb:
			pn = world.roads.next_node(pa, pb, game.rng)
		if mode == "traffic":
			cruise = lerpf(cruise, float(world.roads.SPEED[world.roads.kind(pway)]) * 0.55, 0.6)
		return _lane_target(look)
	s += look
	if s <= l or pn.is_empty():
		return game.roadlife.shift(self, A + d * minf(s, l) + Vector2(-d.y, d.x) * _lane(pway))
	var C: Vector2 = world.roads.nodes[pn[0]]
	var e := (C - B)
	var el := e.length()
	e /= maxf(el, 0.001)
	return B + e * minf(s - l, el) + Vector2(-e.y, e.x) * _lane(pn[1])


func _drive_to(t: Vector2, want: float, dt: float) -> void:
	var to := t - pos
	var da := angle_difference(ang, to.angle())
	var steer := clampf(da * 2.6, -1.0, 1.0)
	var lim := want * clampf(1.15 - absf(da) * 0.75, 0.22, 1.0)
	var thr := clampf((lim - speed) * 0.9, -1.0, 1.0)
	if _rev > 0.0:
		_rev -= dt
		physics(dt, -0.8, -steer, false)
		return
	physics(dt, thr, steer, false)
	if absf(speed) < 0.35 and want > 1.0 and stall <= 0.0 and foam < 0.8:
		_stuck += dt
		if _stuck > 1.1:
			_stuck = 0.0
			_rev = 0.9
	else:
		_stuck = maxf(0.0, _stuck - dt * 2.0)


## Wolna droga przed maska (do 5 kafli).
func _gap() -> float:
	var best := 99.0
	var s := perp()
	for o in game.vehicles:
		if o == self:
			continue
		var rel: Vector2 = o.pos - pos
		var ahead := rel.dot(dir)
		if ahead < 0.2 or ahead > 5.0:
			continue
		if absf(rel.dot(s)) < (width + maxf(o.width, absf(o.dir.dot(s)) * o.length)) * 0.5 + 0.05:
			best = minf(best, ahead - length * 0.5 - maxf(o.width, absf(o.dir.dot(dir)) * o.length) * 0.5)
	if game.pcar == null:
		best = minf(best, _see(game.player.pos))
	for a in game.actors:
		if a.state != "ko":
			best = minf(best, _see(a.pos))
	return best


## Odleglosc zderzaka od czlowieka stojacego na torze jazdy (99 = nikogo).
func _see(q: Vector2) -> float:
	var rel := q - pos
	var ahead := rel.dot(dir)
	return ahead - length * 0.5 - 0.25 if ahead > 0.2 and ahead < 3.6 and absf(rel.dot(perp())) < width * 0.5 + 0.14 else 99.0


func tick(dt: float) -> void:
	honk_cd -= dt
	if _driver != null:
		_driver.visible = occupied()
	if thrown > 0.0:
		thrown -= dt
	if burn > 0.0:
		burn -= dt
		if _near_cam():
			game.fx.fire_puff(pos + dir * length * 0.3, 0.5)
		if burn <= 0.0:
			explode()
			return
	elif hp < hp_max * 0.4 and mode != "wreck":
		_smoke_t -= dt
		if _smoke_t <= 0.0 and _near_cam():
			_smoke_t = 0.12
			game.fx.smoke_puff(pos + dir * length * 0.35, 0.18, 0.7, 1.1, Color(0.25, 0.25, 0.25, 0.4), 0.3)
	match mode:
		"player":
			pass
		"traffic":
			var gap := minf(minf(_gap(), game.roadlife.gate(self)), game.notorious.gate(self))
			var want := minf(minf(cruise * rush, game.roadlife.pace(self)), game.notorious.pace(self))
			if game.rain > 0.3:
				want *= 0.85
			if gap < 2.6:
				want = minf(want, maxf(0.0, (gap - 0.35) * 2.0))
				if gap < 1.0 and honk_cd <= 0.0 and speed < 0.6:
					honk_cd = game.rng.randf_range(2.5, 6.0)
					if _near_cam():
						game.sfx.at("horn", pos, 0.4)
			var t := _lane_target(clampf(speed * 0.45, 0.7, 2.6))
			if gap < 1.2:
				idle_t += dt
				_stuck = 0.0
				if idle_t > (9.0 if not jam else 90.0) and not _near_cam():
					game.remove_vehicle(self)
					return
			else:
				idle_t = 0.0
			_drive_to(t, want, dt)
		"flee":
			if pa < 0:
				var r: Dictionary = world.roads.nearest(pos, 60.0)
				if r.is_empty():
					mode = "parked"
					return
				start_traffic(r, (r["dir"] as Vector2).dot(pos - game.player_pos()) > 0.0)
			var far: float = clampf(pos.distance_to(game.player_pos()) / 14.0, 0.0, 1.0)
			_drive_to(_lane_target(clampf(speed * 0.4, 0.8, 3.0)), lerpf(8.6, 5.0, far), dt)
			if honk_cd <= 0.0 and _near_cam():
				honk_cd = 1.4
				game.sfx.at("horn", pos, 0.6)
		"chase":
			_chase(dt)
		"block", "parked", "wreck":
			if vel.length_squared() > 0.0004:
				physics(dt, 0.0, 0.0, mode == "block")
				if mode != "parked":
					vel *= exp(-3.0 * dt)
				else:
					vel *= exp(-1.2 * dt)
			if mode == "wreck":
				idle_t += dt


func _chase(dt: float) -> void:
	var tp: Vector2 = game.player_pos()
	var d := pos.distance_to(tp)
	if game.pcar == null and d < 3.4 and speed < 3.5:
		game.disembark(self)
		return
	if game.pcar != null and d < 1.9 and game.pcar.vel.length() < 0.8 and vel.length() < 1.5:
		game.disembark(self)
		return
	var want: float = spec[0]
	if d < 9.0 and world.los(pos, tp):
		var lead := Vector2.ZERO
		if game.pcar != null:
			lead = game.pcar.vel * clampf(d / 14.0, 0.0, 0.7)
		elif d < 5.0:
			want = 3.0
		_drive_to(tp + lead, want, dt)
		return
	_path_t -= dt
	if _path_t <= 0.0:
		_path_t = 1.4 + game.rng.randf() * 0.6
		_path = world.roads.route(pos, tp)
	while _path.size() > 0 and pos.distance_to(_path[0]) < 1.3 + absf(speed) * 0.12:
		_path.remove_at(0)
	if _path.size() > 1 and (_path[1] - _path[0]).dot(pos - _path[0]) > 0.0:
		_path.remove_at(0)
	_drive_to(_path[0] if _path.size() > 0 else tp, want * 0.95, dt)
