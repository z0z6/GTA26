extends Node
## Dzwiek: krotkie efekty, petle (silnik, syrena, bron ciagla), radio, muzyka sytuacyjna, tlo otoczenia i glosy ludzi.
## Efekty syntezuje tools/make_audio.py, muzyke komponuje i renderuje tools/make_music.py.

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
const RADIO := ["Cisza", "Radio Rampa", "Fale Orzyca", "Głos Zalewu", "Remiza FM", "Radio Beton", "Klub Pod Zegarem"]
const RADIO_F := ["", "rampa", "orzyca", "zalew", "remiza", "beton", "jazz"]
const ONE := ["shot", "boom", "crash", "horn", "hit", "swing", "plop", "zap", "coo", "shout", "rocket", "engine_start", "camera", "whoosh", "thud", "ko", "coin", "pick",
	"cash", "click", "deny", "alert", "notify", "win", "fail", "down", "door", "spray", "bus", "splat", "step_a0", "step_a1", "step_a2", "step_g0", "step_g1", "step_g2", "step_w0", "step_w1", "step_w2",
	"pant", "gulp", "burp", "bottle", "chew", "pour", "stamp", "paper", "queue", "printer", "scan", "till", "doorbell", "slide", "beep", "breath", "radio_on", "whistle", "flash", "ticket", "cone", "barrier",
	"steal", "sniff", "heart", "bell_bike", "heal", "bribe", "glass", "clap", "cheer", "dog", "cat", "rooster", "churchbell", "schoolbell", "train", "moo", "thunder", "hammer", "scooter_on", "splash", "pigeon_fly",
	"voice0", "voice1", "voice2", "voice3", "voice4", "voice5", "vlong0", "vlong1", "vlong2", "vlong3", "vlong4", "vlong5"]
const AMB := {"amb_city": -25.0, "amb_birds": -24.0, "amb_crickets": -25.0, "amb_crowd": -20.0, "amb_wind": -26.0, "jackhammer": -17.0, "fridge": -24.0}
var _mus: Array[AudioStreamPlayer] = []       # dwa odtwarzacze do plynnego przejscia
var _mus_id := ""
var _mus_i := 0
var _amb := {}                                 # nazwa -> odtwarzacz
var _emit_t := 6.0
var _hour := -1
var _step := 0.0
var _voice_cd := 0.0


func setup(g) -> void:
	game = g
	_mute = DisplayServer.get_name() == "headless"
	for f in ONE:
		_snd[f] = load("res://audio/%s.wav" % f)
	for i in 20:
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
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		_mus.append(p)
	for f in AMB:
		_amb[f] = _mk(f, -80.0)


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
		_eng.stream = _looped("escooter" if _light() == 13 else "bike" if _light() == 14 else "engine")
		_eng.volume_db = -16.0
		_eng.play()
		_start_radio()
	else:
		_eng.stop()
		_rad.stop()


## Hulajnoga (13) i rower (14) maja wlasne odglosy.
func _light() -> int:
	return game.pcar.body if game.pcar != null else -1


func engine_rpm(k: float, thr: float) -> void:
	_eng.pitch_scale = clampf(0.65 + k * 1.25 + thr * 0.12, 0.5, 2.2)
	_eng.volume_db = lerpf(-20.0, -13.0, thr)


func _start_radio() -> void:
	if _mute or radio == 0 or _light() in [13, 14]:
		_rad.stop()
		return
	var s: AudioStreamOggVorbis = load("res://audio/m_%s.ogg" % RADIO_F[radio])
	s.loop = true
	_rad.stream = s
	_rad.volume_db = -14.0
	_rad.play()


func next_radio() -> void:
	if game.pcar == null:
		return
	radio = (radio + 1) % RADIO.size()
	play("radio_on", 0.5)
	game.hud.message("Radio: " + RADIO[radio])
	_start_radio()


## Muzyka sytuacyjna z przenikaniem: menu, poscig, urzad, trasa autobusu. Pusty napis ja wycisza.
func music(id: String, db := -13.0) -> void:
	if _mute:
		return
	if id != _mus_id:
		_mus_id = id
		if id != "":
			_mus_i = 1 - _mus_i
			var s: AudioStreamOggVorbis = load("res://audio/m_%s.ogg" % id)
			s.loop = true
			_mus[_mus_i].stream = s
			_mus[_mus_i].volume_db = -40.0
			_mus[_mus_i].play()
	for i in 2:
		var on := i == _mus_i and _mus_id != ""
		var p := _mus[i]
		if p.playing:
			p.volume_db = move_toward(p.volume_db, db if on else -60.0, 0.45 if on else 0.6)
			if p.volume_db <= -59.0:
				p.stop()


func _situation() -> void:
	match game.state:
		"menu":
			music("menu", -12.0)
		"bus":
			music("ride", -11.0)
		_:
			if game.heat_level() >= 3 and game.state == "play":
				music("chase", -12.0)
				if _rad.playing:
					_rad.volume_db = move_toward(_rad.volume_db, -40.0, 0.5)
				return
			elif game.in_queue() or game.state == "shop":
				music("office", -15.0 if game.state != "shop" else -20.0)
			else:
				music("")
			if _rad.playing:
				_rad.volume_db = move_toward(_rad.volume_db, -14.0, 0.4)


## Glos osoby: mamrotanie dobrane do niej (id), wysokosc zalezy od wzrostu.
func voice(id: int, pos: Vector2, long := false, scale := 1.0) -> void:
	if _voice_cd > 0.0:
		return
	_voice_cd = 0.25
	var d: float = pos.distance_to(game.cam_pos)
	if d < 16.0:
		play(("vlong%d" if long else "voice%d") % (absi(id) % 6), 0.42 * (1.0 - d / 18.0), clampf(1.0 + (1.0 - scale) * 1.6 + (id % 7) * 0.02, 0.8, 1.7))


func step(pos: Vector2, vol := 0.35) -> void:
	var u: int = game.world.under_at(pos)
	var k := "w" if game.rain > 0.45 else "a" if u <= 3 or game.world.is_road_at(pos) else "g"
	at("step_%s%d" % [k, randi() % 3], pos, vol)


func _ambience(dt: float) -> void:
	var on: bool = game.state in ["play", "down", "dialog"]
	var h: float = game.clock * 24.0
	var pp: Vector2 = game.player_pos()
	var town: float = clampf(1.0 - pp.distance_to(game.world.center) / 480.0, 0.0, 1.0)
	var u: int = game.world.under_at(pp)
	var wild := 1.0 if u >= 4 else 0.25
	var day := 1.0 if h > 4.5 and h < 20.5 else 0.0
	var near := 0
	for w in game.crowd.people:
		if w.pos.distance_squared_to(pp) < 110.0:
			near += 1
	var want := {"amb_city": 0.35 + 0.65 * town, "amb_birds": day * wild * (1.0 - game.rain), "amb_crickets": (1.0 - day) * wild * (1.0 - game.rain), "amb_crowd": clampf(near / 26.0, 0.0, 1.0),
		"amb_wind": (1.0 - town) * 0.8, "jackhammer": game.roadlife.noise_at(pp), "fridge": 1.0 if game.state == "shop" else 0.0}
	for f in _amb:
		var k: float = want[f] if on or f == "fridge" else 0.0
		var p: AudioStreamPlayer = _amb[f]
		var db: float = AMB[f] + linear_to_db(maxf(k, 0.0005))
		p.volume_db = move_toward(p.volume_db, db, dt * 24.0)
		if k > 0.02 and not p.playing:
			p.play()
		elif p.playing and p.volume_db < -62.0:
			p.stop()
	if not on:
		return
	# pojedyncze odglosy okolicy
	var hr := int(h)
	if hr != _hour:
		if _hour >= 0:
			var c: Vector2 = _near("church", pp, 60.0)
			if c != Vector2.INF and hr >= 6 and hr <= 21:
				play("churchbell", 0.6 * (1.0 - c.distance_to(pp) / 66.0))
			var sc: Vector2 = _near("school", pp, 40.0)
			if sc != Vector2.INF and hr >= 8 and hr <= 15 and game.day % 7 < 5:
				play("schoolbell", 0.5 * (1.0 - sc.distance_to(pp) / 44.0))
		_hour = hr
	_emit_t -= dt
	if _emit_t <= 0.0:
		_emit_t = randf_range(5.0, 14.0)
		var o := []
		if town < 0.5 and game.world.nearest_place(pp)[1] < 120.0:
			o = ["dog", "dog", "cat"]
			if h > 4.0 and h < 8.0:
				o += ["rooster", "rooster"]
			if day > 0.5:
				o += ["moo", "moo"]
		elif town > 0.3:
			o = ["dog", "cat", "bell_bike", "doorbell"] if day > 0.5 else ["dog", "cat", "cat"]
			if _near("rail", pp, 90.0) != Vector2.INF:
				o.append("train")
			if near > 14:
				o += ["voice1", "voice4"]
		if game.rain > 0.6:
			o = ["thunder"]
		if not o.is_empty():
			play(o[randi() % o.size()], randf_range(0.10, 0.28), randf_range(0.9, 1.1))


func _near(kind: String, pp: Vector2, r: float) -> Vector2:
	var best := Vector2.INF
	var bd := r
	for q in game.world.poi.get(kind, []):
		var d: float = q[0].distance_to(pp)
		if d < bd:
			bd = d
			best = q[0]
	return best


func tick(dt: float) -> void:
	_voice_cd -= dt
	_loop_t -= dt
	if _loop_t <= 0.0 and _loop.playing:
		_loop.stop()
	if _mute:
		return
	_situation()
	_ambience(dt)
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
