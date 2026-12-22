extends Node3D
## Dzialanie broni (gracz i przeciwnicy uzywaja tych samych funkcji), pociski, plamy, drony, golebie i fotoradary.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")

var game
var world
var shots: Array = []               # pociski
var zones: Array = []               # plamy: {pos, r, t, kind, node}
var drones: Array = []
var mines: Array = []
var _magnet = null
var _magnet_t := 0.0
var _mesh := {}
var _next_item := 0


func setup(g) -> void:
	game = g
	world = g.world
	_build_meshes()


func _c(h: String, a := 1.0) -> Color:
	var c := Color(h)
	c.a = a
	return c


func _build_meshes() -> void:
	var mb := MeshBuilder.new()                          # pierog
	mb.sphere(Vector3.ZERO, Vector3(0.075, 0.03, 0.05), _c("#f0e2bd"), 0.0, 8, 4)
	mb.box(Vector3(0, 0, 0.045), Vector3(0.12, 0.014, 0.02), _c("#d9c28e"))
	_mesh["pierogi"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # sloik
	mb.cylinder_y(Vector3.ZERO, 0.055, 0.12, _c("#9fb84a"), 0.0, 8)
	mb.cylinder_y(Vector3(0, 0.07, 0), 0.058, 0.025, _c("#c9a227"), 0.0, 8)
	_mesh["kiszonka"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # pacholek
	mb.box(Vector3.ZERO, Vector3(0.17, 0.02, 0.17), _c("#2a2a2a"))
	mb.frustum(0.01, 0.2, [-0.06, 0.06, -0.06, 0.06], [-0.015, 0.015, -0.015, 0.015], _c("#ee6a1c"), _c("#ffffff"))
	mb.box(Vector3(0, 0.1, 0), Vector3(0.09, 0.035, 0.09), _c("#f4f0e4"))
	_mesh["pacholek"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # rakieta
	mb.box(Vector3(0, 0, 0), Vector3(0.05, 0.05, 0.2), _c("#cf2f3a"))
	mb.box(Vector3(0, 0, 0.18), Vector3(0.012, 0.012, 0.22), _c("#b08a55"))
	mb.box(Vector3(0, 0, -0.12), Vector3(0.03, 0.03, 0.05), _c("#ffe08a", 0.5))
	_mesh["rakieta"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # golab
	mb.sphere(Vector3.ZERO, Vector3(0.045, 0.035, 0.08), _c("#9aa3b0"), 0.0, 7, 4)
	mb.box(Vector3(0, 0.02, 0), Vector3(0.24, 0.008, 0.06), _c("#c9d0d8"))
	mb.sphere(Vector3(0, 0.03, -0.08), Vector3(0.025, 0.025, 0.028), _c("#5b7a72"), 0.0, 6, 4)
	_mesh["golebie"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # kosiarka
	mb.box(Vector3(0, 0.07, 0), Vector3(0.24, 0.08, 0.3), _c("#d8402a"))
	mb.cylinder_y(Vector3(0, 0.13, -0.02), 0.07, 0.05, _c("#2a2c30"), 0.0, 8)
	for sx in [-0.12, 0.12]:
		for sz in [-0.12, 0.12]:
			mb.box(Vector3(sx, 0.035, sz), Vector3(0.03, 0.07, 0.07), _c("#17181a"))
	mb.box(Vector3(0, 0.09, -0.155), Vector3(0.1, 0.02, 0.01), _c("#ff4030", 0.5))
	_mesh["kosiarka"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # fotoradar
	mb.cylinder_y(Vector3(0, 0.15, 0), 0.02, 0.3, _c("#7a7d80"), 0.0, 6)
	mb.box(Vector3(0, 0.34, 0), Vector3(0.13, 0.16, 0.1), _c("#f0c400"))
	mb.box(Vector3(0, 0.36, -0.055), Vector3(0.07, 0.05, 0.01), _c("#101010"))
	mb.box(Vector3(0, 0.3, -0.055), Vector3(0.05, 0.025, 0.01), _c("#fff6d0", 0.5))
	_mesh["fotoradar"] = mb.to_mesh()
	mb = MeshBuilder.new()                               # kropla betonu
	mb.sphere(Vector3.ZERO, Vector3(0.05, 0.045, 0.05), _c("#c9c9c4"), 0.0, 6, 4)
	_mesh["beton"] = mb.to_mesh()


func _node(mesh: Mesh, sc := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = world.obj_mat
	mi.scale = Vector3.ONE * sc
	add_child(mi)
	return mi


func clear() -> void:
	for s in shots:
		s["node"].queue_free()
	for d in drones:
		d["node"].queue_free()
	for m in mines:
		m["node"].queue_free()
	for z in zones:
		z["node"].queue_free()
	shots.clear()
	drones.clear()
	mines.clear()
	zones.clear()


# ------------------------------------------------------------------ wybor celow
func _foe(by, a) -> bool:
	if a == by or a.state == "ko":
		return false
	if by == game.player:
		return true
	return a.fac != by.fac and a.fac != "ped" and (by.target == a or (by.info.get("foes", []) as Array).has(a.fac))


func _by_player(by) -> bool:
	return by == game.player


## Aktorzy w stozku przed strzelcem.
func _cone(by, from: Vector2, dir: Vector2, rg: float, cosw: float) -> Array:
	var out := []
	for a in game.actors:
		if a == by or a.state == "ko" or (not _by_player(by) and a.fac == by.fac):
			continue
		var o: Vector2 = a.pos - from
		var d := o.length()
		if d < rg + a.radius and (d < 0.25 or o.dot(dir) / d > cosw) and world.los(from, a.pos):
			out.append(a)
	return out


func _player_in_cone(by, from: Vector2, dir: Vector2, rg: float, cosw: float) -> bool:
	if _by_player(by):
		return false
	var o: Vector2 = game.player_pos() - from
	var d := o.length()
	return d < rg + 0.2 and (d < 0.3 or o.dot(dir) / d > cosw) and world.los(from, game.player_pos())


## Wspomaganie celowania gracza: najlepszy cel blisko kierunku patrzenia.
func assist(from: Vector2, dir: Vector2, rg: float) -> Vector2:
	var best := dir
	var bs := 1e9
	for a in game.actors:
		if a.state == "ko" or (a.fac == "ped"):
			continue
		if a.is_law() and game.heat_level() == 0:
			continue
		var o: Vector2 = a.pos - from
		var d := o.length()
		if d > rg or d < 0.05:
			continue
		var c := o.dot(dir) / d
		if c < 0.80:
			continue
		var s := d + (1.0 - c) * 18.0 - (2.0 if a.hostile() else 0.0)
		if s < bs and world.los(from, a.pos):
			bs = s
			best = o / d
	for p in game.props:
		var o: Vector2 = p["pos"] - from
		var d := o.length()
		if d < rg and d > 0.05 and o.dot(dir) / d > 0.85 and d + 3.0 < bs:
			bs = d + 3.0
			best = o / d
	return best


# ------------------------------------------------------------------ strzal
## Zwraca true, gdy zuzyto amunicje.
func fire(by, wid: String, from: Vector2, dir: Vector2, aim := Vector2.INF) -> bool:
	var w: Dictionary = game.Weapons.LIST[wid]
	var rg: float = w["range"]
	var dmg: float = w["dmg"] * (1.0 if _by_player(by) else 0.42)
	if aim == Vector2.INF:
		aim = from + dir * rg * 0.8
	match w["kind"]:
		"melee":
			var hit := false
			for a in _cone(by, from, dir, rg, 0.2):
				if _by_player(by) or _foe(by, a):
					a.hurt(dmg, from, by, 0.2)
					hit = true
					break
			if not hit and _player_in_cone(by, from, dir, rg, 0.0):
				game.hurt_player(dmg, from, by)
				hit = true
			if not hit:
				for p in game.props:
					if p["pos"].distance_to(from) < rg + 0.35:
						game.hurt_prop(p, dmg)
						hit = true
						break
			if not hit and _by_player(by):
				for v in game.vehicles:
					if v.overlaps(from + dir * 0.4, 0.1):
						v.damage(4.0, by)
						hit = true
						break
			game.sfx.at("hit" if hit else "swing", from, 0.7)
			if hit:
				game.fx.smoke_puff(from + dir * 0.4, 0.1, 0.3, 0.3, Color(1, 1, 0.95, 0.5), 0.25)
			return true
		"throw":
			var items: Array = game.items
			var it: Dictionary = items[_next_item if wid != "kamien" else 0]
			if wid != "kamien":
				_next_item = game.rng.randi() % items.size()
			_lob(by, wid, it["mesh"], from, aim if not _by_player(by) else from + dir * _reach(from, dir, rg), dmg, 1.6 * ScaleCfg.PEOPLE)
			shots.back()["boom"] = it.get("boom", false)
			game.sfx.at("swing", from, 0.6)
		"hitscan":
			var r := cast(by, from, dir, rg)
			game.fx.gunshot(from + dir * 0.16, r["pos"], r["kind"])
			_apply(r, dmg, from, by, 0.35)
			game.sfx.at("shot", from, 0.9)
		"sticky":
			for k in 3 if _by_player(by) else 1:
				_shoot(by, wid, from, dir.rotated((k - 1) * 0.11 if _by_player(by) else 0.0), 10.0, rg, dmg, 1.0)
			game.sfx.at("plop", from, 0.8)
		"jar":
			_lob(by, wid, _mesh["kiszonka"], from, aim if not _by_player(by) else from + dir * _reach(from, dir, rg), dmg, 1.0)
			game.sfx.at("swing", from, 0.7)
		"flame":
			for k in 2:
				var d2 := dir.rotated(game.rng.randf_range(-0.22, 0.22))
				game.fx.flame(from + dir * 0.2, d2 * game.rng.randf_range(4.5, 7.0))
			for a in _cone(by, from, dir, rg, 0.86):
				a.hurt(dmg, from, by, 0.02)
				a.burn = 2.5
				a._burn_by = by
			for v in game.vehicles:
				if v != game.pcar and v.pos.distance_to(from + dir * 1.4) < 1.3:
					v.damage(dmg * 0.8, by)
			for p in game.props:
				if p["pos"].distance_to(from + dir * 1.4) < 1.2:
					game.hurt_prop(p, dmg)
			game.lights.flash(from + dir * 1.2, Color(1.0, 0.55, 0.15), 4.0, 0.12)
			game.sfx.loop("flame")
		"blow":
			game.fx.wind(from + dir * 0.2, dir)
			for a in _cone(by, from, dir, rg, 0.80):
				var k: float = 1.0 - a.pos.distance_to(from) / (rg + 0.5)
				a.push += dir * 0.55 * (0.4 + k)
				a.stun = maxf(a.stun, 0.15)
				if a.fac == "ped" and a.state != "flee":
					a.alarm(from, 0.5)
				elif a.fac != "ped":
					a.angry = maxf(a.angry, 4.0)
			for v in game.vehicles:
				if v == game.pcar:
					continue
				var o: Vector2 = v.pos - from
				if o.length() < rg + 0.5 and o.normalized().dot(dir) > 0.75:
					v.perp_push(dir * 0.75)
			for s in shots:
				if s["by"] != by and (s["pos"] as Vector2).distance_to(from) < rg and ((s["pos"] as Vector2) - from).normalized().dot(dir) > 0.6:
					s["by"] = by
					s["vel"] = dir * (s["vel"] as Vector2).length()
			game.sfx.loop("blower")
		"chain":
			_chain(by, from, dir, rg, dmg)
		"magnet":
			_magnet_pull(from, dir, rg)
			game.sfx.loop("hum")
		"homing":
			for k in 3:
				_shoot(by, wid, from, dir.rotated((k - 1) * 0.7), 5.5, 40.0, dmg, 1.0)
				shots.back()["home"] = true
				shots.back()["life"] = 4.5
			game.sfx.at("coo", from, 0.9)
		"shout":
			game.fx.ring(from + dir * 0.5, 0.5, rg * 1.5, 0.45, Color(0.75, 0.9, 1.0, 0.6))
			for a in _cone(by, from, dir, rg, 0.55):
				if _by_player(by) or _foe(by, a) or a.fac == "ped":
					if a.fac == "ped":
						a.alarm(from, 1.5)
					else:
						a.hurt(dmg, from, by, 0.35)
						a.stun = maxf(a.stun, 1.7)
			if _player_in_cone(by, from, dir, rg, 0.7):
				game.hurt_player(dmg, from, by)
				game.player.stun = maxf(game.player.stun, 0.7)
			game.sfx.at("shout", from, 0.9)
		"boomerang":
			_shoot(by, wid, from, dir, 8.5, 60.0, dmg, 1.2)
			var s: Dictionary = shots.back()
			s["boom_t"] = rg / 8.5
			s["life"] = 2.6
			s["pierce"] = true
			game.sfx.at("swing", from, 0.8)
		"rocket":
			_shoot(by, wid, from, dir, 5.0, rg, dmg, 1.0)
			shots.back()["acc"] = 16.0
			game.sfx.at("rocket", from, 0.9)
		"drone":
			drones.append({"pos": from + dir * 0.4, "dir": dir, "t": 14.0, "by": by, "hit": 0.0, "node": _node(_mesh["kosiarka"], 1.0)})
			game.sfx.at("engine_start", from, 0.8)
		"mine":
			mines.append({"pos": from + dir * 0.4, "t": 70.0, "n": 6, "cd": 0.0, "by": by, "node": _node(_mesh["fotoradar"], 1.2)})
			game.sfx.at("plop", from, 0.7)
		"foam":
			_shoot(by, wid, from, dir.rotated(game.rng.randf_range(-0.07, 0.07)), 9.0, rg, dmg, 1.0)
			game.sfx.loop("foam")
	return true


## Zasieg rzutu: do najblizszego celu w kierunku albo 70% zasiegu.
func _reach(from: Vector2, dir: Vector2, rg: float) -> float:
	var best := rg * 0.7
	for a in game.actors:
		if a.state == "ko" or a.fac == "ped":
			continue
		var o: Vector2 = a.pos - from
		var d := o.length()
		if d < rg and d > 0.2 and o.dot(dir) / d > 0.95:
			best = minf(best, d)
	return best


func _shoot(by, wid: String, from: Vector2, dir: Vector2, spd: float, rg: float, dmg: float, sc: float) -> void:
	shots.append({"w": wid, "by": by, "pos": from + dir * 0.18, "h": 0.22, "vel": dir * spd, "vy": 0.0, "g": 0.0, "life": rg / spd, "dmg": dmg, "node": _node(_mesh[wid], sc), "hits": []})


func _lob(by, wid: String, mesh: Mesh, from: Vector2, to: Vector2, dmg: float, sc: float) -> void:
	var d := maxf(from.distance_to(to), 0.5)
	var spd := 7.5
	var t := d / spd
	var g := 15.0
	shots.append({"w": wid, "by": by, "pos": from, "h": 0.3, "vel": (to - from).normalized() * spd, "vy": (0.5 * g * t * t - 0.12) / t, "g": g, "life": 5.0, "dmg": dmg, "node": _node(mesh, sc), "hits": []})


## Promien: {pos, kind: wall/car/body/"", obj}
func cast(by, from: Vector2, dir: Vector2, rg: float) -> Dictionary:
	var n := int(rg / 0.09)
	for k in range(2, n + 1):
		var q := from + dir * (k * 0.09)
		if world.is_solid_at(q) and world.class_at(q) != 7:
			return {"pos": q, "kind": "wall", "obj": null}
		for a in game.actors:
			if a != by and a.state != "ko" and q.distance_squared_to(a.pos) < (a.radius + 0.05) * (a.radius + 0.05):
				if not _by_player(by) and a.fac == by.fac:
					continue
				return {"pos": q, "kind": "body", "obj": a}
		if not _by_player(by) and game.pcar == null and q.distance_to(game.player.pos) < 0.18:
			return {"pos": q, "kind": "body", "obj": game.player}
		for v in game.vehicles:
			if v != game.pcar or not _by_player(by):
				if v.overlaps(q, 0.0):
					return {"pos": q, "kind": "car", "obj": v}
		for p in game.props:
			if q.distance_to(p["pos"]) < 0.3:
				return {"pos": q, "kind": "car", "obj": p}
	return {"pos": from + dir * rg, "kind": "", "obj": null}


func _apply(r: Dictionary, dmg: float, from: Vector2, by, imp: float) -> void:
	var o = r["obj"]
	if o == null:
		return
	if o is Dictionary:
		game.hurt_prop(o, dmg)
	elif o == game.player:
		game.hurt_player(dmg, from, by)
	elif r["kind"] == "body":
		o.hurt(dmg, from, by, imp)
	elif o == game.pcar:
		o.damage(dmg * 0.55, by)
	else:
		o.damage(dmg * 0.6, by)


func _chain(by, from: Vector2, dir: Vector2, rg: float, dmg: float) -> void:
	game.sfx.at("zap", from, 0.9)
	var cur := from
	var used := []
	var jumps := 4 if _by_player(by) else 1
	var reach := rg
	for j in jumps:
		var best = null
		var bd := reach
		for a in game.actors:
			if a == by or a.state == "ko" or used.has(a) or (not _by_player(by) and not _foe(by, a)):
				continue
			var o: Vector2 = a.pos - cur
			var d := o.length()
			if d < bd and (j > 0 or d < 0.4 or o.dot(dir) / d > 0.6) and world.los(cur, a.pos):
				bd = d
				best = a
		if best == null and j == 0:
			for v in game.vehicles:
				if v == game.pcar and _by_player(by):
					continue
				var o: Vector2 = v.pos - cur
				if o.length() < bd and o.normalized().dot(dir) > 0.8:
					bd = o.length()
					best = v
			if not _by_player(by) and _player_in_cone(by, from, dir, rg, 0.7):
				game.fx.bolt(cur, game.player_pos())
				if game.pcar != null:
					game.pcar.stall = maxf(game.pcar.stall, 1.2)
					game.pcar.damage(dmg * 0.4, by)
				else:
					game.hurt_player(dmg, from, by)
					game.player.stun = maxf(game.player.stun, 0.35)
				return
		if best == null:
			if j == 0:
				game.fx.bolt(cur, cur + dir * rg * 0.6)
			return
		game.fx.bolt(cur, best.pos)
		game.lights.flash(best.pos, Color(0.5, 0.75, 1.0), 4.0, 0.2)
		used.append(best)
		cur = best.pos
		reach = 3.4
		if best.has_method("physics"):
			best.stall = 3.0
			best.damage(dmg * 0.5, by)
			return
		best.hurt(dmg, from, by, 0.15)
		best.stun = maxf(best.stun, 0.9)


func _magnet_pull(from: Vector2, dir: Vector2, rg: float) -> void:
	if _magnet == null or not is_instance_valid(_magnet) or _magnet.pos.distance_to(from) > rg * 1.2:
		_magnet = null
		var bd := rg
		for v in game.vehicles:
			if v == game.pcar:
				continue
			var o: Vector2 = v.pos - from
			if o.length() < bd and o.normalized().dot(dir) > 0.7:
				bd = o.length()
				_magnet = v
		if _magnet != null and _magnet.occupied():
			game.crime(4.0, from)
	if _magnet == null:
		return
	_magnet_t = 0.12
	var hold: Vector2 = from + dir * (0.7 + _magnet.length * 0.5)
	var to: Vector2 = hold - _magnet.pos
	_magnet.stall = 0.6
	_magnet.vel = _magnet.vel.lerp(to * 5.0, 0.35).limit_length(9.0)
	for k in 2:
		var q: Vector2 = from.lerp(_magnet.pos, game.rng.randf())
		game.fx.mote(q, Color(0.75, 0.5, 1.0, 0.9))


func slippery(p: Vector2) -> bool:
	for z in zones:
		if p.distance_squared_to(z["pos"]) < z["r"] * z["r"]:
			return true
	return false


func add_zone(p: Vector2, r: float, t: float) -> void:
	var mb := MeshBuilder.new()
	var c := _c("#8fa53c", 0.9)
	for k in 7:
		var o := Vector2.from_angle(TAU * k / 7.0) * r * 0.5 * float(k > 0)
		mb.cylinder_y(Vector3(o.x, 0.031 + k * 0.0004, o.y), r * game.rng.randf_range(0.42, 0.6), 0.002, c, 0.0, 9)
	var n := _node(mb.to_mesh())
	n.position = Vector3(p.x, 0, p.y)
	zones.append({"pos": p, "r": r, "t": t, "node": n})


# ------------------------------------------------------------------ wybuch
func blast(p: Vector2, r: float, dmg: float, by) -> void:
	game.crowd.promote_near(p, r)
	game.crowd.alarm(p, r + 12.0)
	game.fx.explosion(p, r)
	game.sfx.at("boom", p, 1.0)
	for a in game.actors:
		if a.state == "ko":
			continue
		var d: float = a.pos.distance_to(p)
		if d < r:
			a.hurt(dmg * (1.0 - d / r * 0.6), p, by, 1.6)
			a.stun = maxf(a.stun, 0.8)
		elif d < r * 3.0:
			a.alarm(p, 1.4)
	for v in game.vehicles.duplicate():
		var d: float = maxf(0.0, v.pos.distance_to(p) - v.length * 0.4)
		if d < r:
			v.damage(dmg * 1.1 * (1.0 - d / r * 0.6), by)
			v.perp_push((v.pos - p).normalized() * 5.0)
	for q in game.props.duplicate():
		if q["pos"].distance_to(p) < r:
			game.hurt_prop(q, dmg)
	if game.pcar == null and game.player.pos.distance_to(p) < r:
		game.hurt_player(dmg * 0.4 * (1.0 - game.player.pos.distance_to(p) / r * 0.6), p, by)


# ------------------------------------------------------------------ petla
func tick(dt: float) -> void:
	if _magnet_t > 0.0:
		_magnet_t -= dt
		if _magnet_t <= 0.0 and is_instance_valid(_magnet):
			var f: Vector2 = game.aim_dir
			_magnet.vel = f * 13.0
			_magnet.stall = 1.2
			_magnet.thrown = 1.3
			_magnet = null
			game.sfx.at("whoosh", game.player.pos, 0.9)
	for i in range(shots.size() - 1, -1, -1):
		if not _tick_shot(shots[i], dt):
			shots[i]["node"].queue_free()
			shots.remove_at(i)
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		z["t"] -= dt
		if z["t"] < 1.0:
			(z["node"] as Node3D).scale = Vector3.ONE * maxf(z["t"], 0.02)
		if z["t"] <= 0.0:
			z["node"].queue_free()
			zones.remove_at(i)
			continue
		for a in game.actors:
			if a.state != "ko" and a.stun <= 0.0 and a.pos.distance_squared_to(z["pos"]) < z["r"] * z["r"] and game.rng.randf() < dt * 1.6:
				a.stun = 0.8
				a.push += a.facing * 0.5
				a.speak("Ślisko!", 1.2)
	for i in range(drones.size() - 1, -1, -1):
		if not _tick_drone(drones[i], dt):
			game.fx.smoke_puff(drones[i]["pos"], 0.2, 0.8, 0.8)
			drones[i]["node"].queue_free()
			drones.remove_at(i)
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		m["t"] -= dt
		m["cd"] -= dt
		var p: Vector2 = m["pos"]
		m["node"].position = Vector3(p.x, 0, p.y)
		if m["cd"] <= 0.0:
			for v in game.vehicles:
				if v != game.pcar and v.vel.length() > 2.0 and v.pos.distance_to(p) < 3.2:
					m["cd"] = 0.8
					m["n"] -= 1
					v.stall = 4.0
					v.vel *= 0.25
					game.lights.flash(p, Color(1, 1, 1), 8.0, 0.25)
					game.fx.ring(p, 0.3, 5.0, 0.2, Color(1, 1, 1, 0.9))
					game.sfx.at("camera", p, 1.0)
					game.earn(150, v.pos, "mandat")
					break
		if m["t"] <= 0.0 or m["n"] <= 0:
			m["node"].queue_free()
			mines.remove_at(i)


func _tick_shot(s: Dictionary, dt: float) -> bool:
	s["life"] -= dt
	var vel: Vector2 = s["vel"]
	var by = s["by"]
	if by != null and not is_instance_valid(by):
		by = null
		s["by"] = null
	if s.has("home"):
		var best = null
		var bd := 9.0
		for a in game.actors:
			if a.state == "ko" or a.fac == "ped" or a == by or (s["hits"] as Array).has(a):
				continue
			if a.is_law() and game.heat_level() == 0:
				continue
			var d: float = a.pos.distance_to(s["pos"])
			if d < bd:
				bd = d
				best = a
		if best != null:
			vel = vel.lerp((best.pos - s["pos"]).normalized() * 6.5, minf(1.0, dt * 5.0))
	if s.has("acc"):
		vel += vel.normalized() * s["acc"] * dt
		game.fx.spark_burst(s["pos"], 1, 2.0, 0.25)
		game.fx.smoke_puff(s["pos"], 0.1, 0.35, 0.5, Color(0.8, 0.75, 0.7, 0.4), 0.22)
	if s.has("boom_t"):
		s["boom_t"] -= dt
		if s["boom_t"] < 0.0 and by != null:
			var to: Vector2 = (game.player_pos() if by == game.player else by.pos) - s["pos"]
			vel = vel.lerp(to.normalized() * 9.0, minf(1.0, dt * 7.0))
			if to.length() < 0.35:
				if by == game.player and game.player.ammo.has("pacholek"):
					game.player.ammo["pacholek"] += 1
				return false
	s["vel"] = vel
	var n := maxi(1, int(ceil(vel.length() * dt / 0.12)))
	for k in n:
		var q: Vector2 = s["pos"] + vel * dt / n
		s["pos"] = q
		s["vy"] -= s["g"] * dt / n
		s["h"] += s["vy"] * dt / n
		var wall: bool = world.is_solid_at(q) and world.class_at(q) != 7
		if wall and not s.has("home"):
			if s.has("boom_t") and s["boom_t"] > 0.0:
				s["boom_t"] = 0.0
				s["pos"] = q - vel * dt / n * 1.5
				game.sfx.at("hit", q, 0.4)
				break
			return _impact(s, q, null, "wall")
		if s["g"] > 0.0 and s["h"] <= 0.03:
			return _impact(s, q, null, "ground")
		if s["h"] < 0.55:
			for a in game.actors:
				if a == by or a.state == "ko" or (s["hits"] as Array).has(a) or (by != null and by != game.player and a.fac == by.fac):
					continue
				if q.distance_squared_to(a.pos) < (a.radius + 0.1) * (a.radius + 0.1):
					if not _impact(s, q, a, "body"):
						return false
			if by != game.player and game.pcar == null and q.distance_to(game.player.pos) < 0.22 and not (s["hits"] as Array).has(game.player):
				if not _impact(s, q, game.player, "body"):
					return false
			if not s.has("home"):
				for v in game.vehicles:
					if (v == game.pcar and by == game.player) or (s["hits"] as Array).has(v):
						continue
					if v.overlaps(q, 0.03):
						if not _impact(s, q, v, "car"):
							return false
				for p in game.props:
					if q.distance_to(p["pos"]) < 0.35 and not (s["hits"] as Array).has(p):
						if not _impact(s, q, p, "prop"):
							return false
	var nd: Node3D = s["node"]
	var pp: Vector2 = s["pos"]
	nd.position = Vector3(pp.x, s["h"], pp.y)
	if s.has("home") or s.has("acc"):
		nd.rotation = Vector3(0, atan2(-vel.x, -vel.y), 0)
		if s.has("home"):
			nd.position.y = 0.45 + sin(game.time * 22.0) * 0.04
			nd.rotation.z = sin(game.time * 26.0 + float(nd.get_instance_id() % 7)) * 0.5
	else:
		nd.rotation.y += dt * 14.0
	if s["life"] <= 0.0:
		if s["w"] == "rakieta":
			_impact(s, pp, null, "ground")
		return false
	return true


## Trafienie pocisku. Zwraca true, gdy pocisk leci dalej.
func _impact(s: Dictionary, q: Vector2, o, kind: String) -> bool:
	var by = s["by"]
	var dmg: float = s["dmg"]
	var from: Vector2 = q - (s["vel"] as Vector2) * 0.1
	match s["w"]:
		"rakieta":
			blast(q, 2.3, dmg, by)
			game.fx.fireworks(q)
			return false
		"kiszonka":
			blast(q, 1.4, dmg, by)
			add_zone(q, 1.35, 13.0)
			return false
		"rzut":
			if s.get("boom", false):
				blast(q, 1.7, 45.0, by)
				return false
	(s["hits"] as Array).append(o)
	if kind == "body":
		if o == game.player:
			game.hurt_player(dmg, from, by)
		else:
			o.hurt(dmg, from, by, 0.35)
		match s["w"]:
			"pierogi":
				o.slow = 2.6
			"beton":
				o.foam += 0.9
				if o != game.player and o.foam >= 2.4 and o.stone <= 0.0:
					o.stone = 5.0
					o.ch.mat.set_shader_parameter("tint", Color(0.62, 0.62, 0.6))
					o.speak("…", 1.0)
			"golebie":
				o.stun = maxf(o.stun, 0.5)
				game.fx.smoke_puff(q, 0.12, 0.4, 0.6, Color(0.9, 0.92, 0.95, 0.6), 0.4)
			"rzut":
				o.stun = maxf(o.stun, 0.5)
	elif kind == "car":
		o.damage(dmg * (0.4 if s["w"] != "beton" else 0.0), by)
		if s["w"] == "beton":
			o.foam = minf(2.0, o.foam + 0.4)
	elif kind == "prop":
		game.hurt_prop(o, dmg)
	if s["w"] == "beton":
		game.fx.smoke_puff(q, 0.1, 0.3, 0.8, Color(0.85, 0.85, 0.82, 0.7), 0.1)
	elif s["w"] == "pierogi":
		game.fx.smoke_puff(q, 0.08, 0.22, 0.4, Color(0.95, 0.9, 0.7, 0.7), 0.15)
	game.sfx.at("splat" if s["w"] in ["pierogi", "beton"] else "hit", q, 0.5)
	return s.get("pierce", false) and kind != "wall"


func _tick_drone(d: Dictionary, dt: float) -> bool:
	d["t"] -= dt
	d["hit"] -= dt
	var best = null
	var bd := 9.0
	for a in game.actors:
		if a.state == "ko" or a.fac == "ped" or a == d["by"] or (a.is_law() and game.heat_level() == 0):
			continue
		var x: float = a.pos.distance_to(d["pos"])
		if x < bd:
			bd = x
			best = a
	var dr: Vector2 = d["dir"]
	if best != null:
		dr = dr.slerp((best.pos - d["pos"]).normalized(), minf(1.0, dt * (4.0 + 6.0 / maxf(bd, 0.4)))) if dr.dot((best.pos - d["pos"]).normalized()) > -0.98 else dr.rotated(0.5)
	else:
		dr = dr.rotated(sin(game.time * 1.7) * dt * 2.0)
	d["dir"] = dr.normalized()
	var np: Vector2 = d["pos"] + d["dir"] * 3.7 * dt
	if world.is_solid_at(np):
		d["dir"] = (d["dir"] as Vector2).rotated(game.rng.randf_range(1.2, 2.4))
	else:
		d["pos"] = np
	if d["hit"] <= 0.0:
		for a in game.actors:
			if a.state != "ko" and a.pos.distance_to(d["pos"]) < 0.32 and a.fac != "ped":
				a.hurt(15.0, d["pos"], d["by"], 0.8)
				d["hit"] = 0.35
				game.fx.spark_burst(d["pos"], 5, 3.0, 0.1)
				game.sfx.at("hit", d["pos"], 0.6)
				break
	var p: Vector2 = d["pos"]
	var nd: Node3D = d["node"]
	nd.position = Vector3(p.x, 0, p.y)
	nd.rotation.y = atan2(-d["dir"].x, -d["dir"].y)
	return d["t"] > 0.0
