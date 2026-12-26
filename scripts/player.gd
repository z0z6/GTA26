extends Node3D
## Gracz pieszo: ruch z kolizjami, sprint z kondycja, zdrowie, kamizelka i bronie.

const CharacterScript := preload("res://scripts/character.gd")
const Models := preload("res://scripts/models.gd")
const ScaleCfg := preload("res://scripts/scale_cfg.gd")

const WALK := 2.3
const SPRINT := 3.7
const RADIUS := 0.28 * ScaleCfg.PEOPLE

var world
var pos := Vector2.ZERO
var facing := Vector2(0, -1)
var ch
var stamina := 1.0
var stun := 0.0
var speed_now := 0.0
var hp := 100.0
var armor := 0.0
var cd := 0.0
var slow := 0.0
var foam := 0.0
var weapon := "piesci"
var k_walk := 1.0                   # mnozniki postaci, kryształku i rekonwalescencji (ustawia main.gd)
var k_run := 1.0
var k_stam := 1.0
var _foot := 0.0
signal stepped
var ammo := {"piesci": -1, "kamien": -1}          # posiadane bronie i amunicja (-1 = bez limitu)


func setup(w, start: Vector2) -> void:
	world = w
	pos = start
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	ch = CharacterScript.new()
	add_child(ch)
	var d: Dictionary = Models.person("player", rng)
	ch.setup(d["mesh"], d["scale"])
	_sync()


## Wyglad wybranej postaci.
func dress(hero: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var d: Dictionary = Models.person(hero if Models.HEROES.has(hero) else "player", rng)
	ch.mesh_i.mesh = d["mesh"]
	preload("res://scripts/sunmap.gd").remesh(ch.mesh_i)
	ch.base_scale = d["scale"]
	ch.scale = Vector3.ONE * float(d["scale"]) * 1.25 * ScaleCfg.PEOPLE


func _sync() -> void:
	position = Vector3(pos.x, 0.0, pos.y)


func tick(delta: float, dir: Vector2, sprint_held: bool) -> void:
	cd = maxf(0.0, cd - delta)
	slow = maxf(0.0, slow - delta)
	foam = maxf(0.0, foam - delta * 0.5)
	var moving := dir.length() > 0.05
	var sprinting := sprint_held and stamina > 0.02 and moving
	stamina = clampf(stamina + (-0.36 / k_stam if sprinting else 0.20) * delta, 0.0, 1.0)
	var sp: float = (SPRINT * k_run if sprinting else WALK * k_walk) * float(world.speed_at(pos))
	if stun > 0.0:
		stun -= delta
		sp *= 0.15
	if slow > 0.0:
		sp *= 0.5
	sp *= clampf(1.0 - foam * 0.25, 0.25, 1.0)
	speed_now = 0.0
	if moving:
		var d := dir.normalized()
		facing = d
		var mv: Vector2 = d * sp * delta
		var nx := pos + Vector2(mv.x, 0.0)
		if not world.blocked(nx, RADIUS):
			pos = nx
		var ny := pos + Vector2(0.0, mv.y)
		if not world.blocked(ny, RADIUS):
			pos = ny
		speed_now = sp
		_foot += sp * delta
		if _foot > (0.95 if sprinting else 0.72):
			_foot = 0.0
			stepped.emit()
	ch.animate(speed_now, delta)
	ch.face(facing, delta)
	_sync()


func hit_by(from: Vector2, stun_s: float, push: float) -> void:
	stun = maxf(stun, stun_s)
	var d := (pos - from).normalized()
	var np := pos + d * push
	if not world.blocked(np, RADIUS):
		pos = np
	ch.flash()
