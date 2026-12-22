extends Node
## Dzwiek: krotkie efekty, petle (silnik, syrena, bron ciagla), radio. Wszystkie pliki sa syntezowane w tools/make_audio.py.

var game
var _snd := {}
var _pool: Array[AudioStreamPlayer] = []
var _pi := 0
var _eng: AudioStreamPlayer
var _sir: AudioStreamPlayer
var _loop: AudioStreamPlayer
var _loop_id := ""
var _loop_t := 0.0
var _rad: AudioStreamPlayer
var _rain: AudioStreamPlayer
var radio := 1
var _mute := false
const RADIO := ["Cisza", "Radio Rampa", "Fale Orzyca", "Głos Zalewu"]


func setup(g) -> void:
	game = g
	_mute = DisplayServer.get_name() == "headless"
	for f in ["shot", "boom", "crash", "horn", "hit", "swing", "plop", "zap", "coo", "shout", "rocket", "engine_start", "camera", "whoosh", "thud", "ko", "coin", "pick",
			"cash", "click", "deny", "alert", "notify", "win", "fail", "down", "door", "spray", "bus", "splat"]:
		_snd[f] = load("res://audio/%s.wav" % f)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_eng = _mk("engine", -80.0)
	_sir = _mk("siren", -80.0)
	_rain = _mk("rain", -80.0)
	_loop = AudioStreamPlayer.new()
	add_child(_loop)
	_rad = AudioStreamPlayer.new()
	add_child(_rad)


func _looped(f: String) -> AudioStream:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % f)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _mk(f: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _looped(f)
	p.volume_db = db
	add_child(p)
	return p


func play(id: String, vol := 0.8, pitch := 1.0) -> void:
	if _mute or not _snd.has(id):
		return
	var p := _pool[_pi]
	_pi = (_pi + 1) % _pool.size()
	p.stream = _snd[id]
	p.volume_db = linear_to_db(clampf(vol, 0.01, 1.0)) - 4.0
	p.pitch_scale = pitch
	p.play()


func at(id: String, pos: Vector2, vol := 0.8) -> void:
	var d: float = pos.distance_to(game.cam_pos)
	if d > 24.0:
		return
	play(id, vol * (1.0 - d / 26.0), randf_range(0.93, 1.07))


## Petla podtrzymywana wywolaniami co klatke.
func loop(id: String) -> void:
	_loop_t = 0.15
	if _mute:
		return
	if _loop_id != id or not _loop.playing:
		_loop_id = id
		_loop.stream = _looped(id)
		_loop.volume_db = -9.0
		_loop.play()


func engine(on: bool) -> void:
	if _mute:
		return
	if on:
		_eng.volume_db = -16.0
		_eng.play()
		_start_radio()
	else:
		_eng.stop()
		_rad.stop()


func engine_rpm(k: float, thr: float) -> void:
	_eng.pitch_scale = clampf(0.65 + k * 1.25 + thr * 0.12, 0.5, 2.2)
	_eng.volume_db = lerpf(-20.0, -13.0, thr)


func _start_radio() -> void:
	if _mute or radio == 0:
		_rad.stop()
		return
	var s: AudioStreamOggVorbis = load("res://audio/radio%d.ogg" % radio)
	s.loop = true
	_rad.stream = s
	_rad.volume_db = -14.0
	_rad.play()


func next_radio() -> void:
	if game.pcar == null:
		return
	radio = (radio + 1) % RADIO.size()
	game.hud.message("Radio: " + RADIO[radio])
	_start_radio()


func tick(dt: float) -> void:
	_loop_t -= dt
	if _loop_t <= 0.0 and _loop.playing:
		_loop.stop()
	if _mute:
		return
	var best := 1e9
	for v in game.vehicles:
		if v.siren and v.mode != "wreck":
			best = minf(best, v.pos.distance_to(game.cam_pos))
	if best < 40.0:
		if not _sir.playing:
			_sir.play()
		_sir.volume_db = lerpf(-14.0, -36.0, best / 40.0)
	elif _sir.playing:
		_sir.stop()
	if game.rain > 0.05:
		if not _rain.playing:
			_rain.play()
		_rain.volume_db = lerpf(-40.0, -20.0, game.rain)
	elif _rain.playing:
		_rain.stop()
