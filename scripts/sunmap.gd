extends Node
## Mapa slonca: widok miasta od strony slonca, zapisany jako glebia. Shadery porownuja z nia swoja odleglosc od slonca (sun_vis
## w shaders/common.gdshaderinc), wiec wszystko rzuca cien na wszystko: budynek na auto, auto na jezdnie, komin na dach.
##
## Rzucaja cien obiekty z shaderem object, building, crowd i tree. Kazdy dostaje blizniaka na warstwie LAYER z materialem sun_cast,
## widzianego tylko przez kamere slonca (blizniaki dodaja sie same, sygnalem node_added).
##
## level: 2 pelna jakosc, 1 mniejsza mapa bez zacienienia zakamarkow (telefony), 0 wylaczone: proste plamy i wielokaty cienia.
## mode: -1 automat (zaczyna wysoko i schodzi nizej, gdy brakuje klatek), 0..2 poziom wybrany w menu pauzy; zapis w CFG.

const CAST: Shader = preload("res://shaders/sun_cast.gdshader")
const LAYER := 2                    # maska warstwy blizniakow
const RANGE := 90.0                 # zakres glebi w kaflach
const HMAX := 4.6                   # do tej wysokosci dachy tez lapia cien (kafle)
const SIZES := [Vector2i(2, 2), Vector2i(1280, 960), Vector2i(2560, 1920)]
const NOON := Vector3(-0.5, 0.78, -0.4)   # jak w wypieczonych teksturach: slonce z polnocnego zachodu

const CFG := "user://grafika.cfg"

var level := 2
var mode := -1
var best := 2                       # od tego poziomu zaczyna automat
var vp: SubViewport
var cam: Camera3D
var dir := NOON.normalized()
var headless := false
var _solid: ShaderMaterial
var _crowd: ShaderMaterial
var _tree: ShaderMaterial
var _size := 0.0
var _on := false


func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	RenderingServer.global_shader_parameter_set("g_sun_range", RANGE)
	RenderingServer.global_shader_parameter_set("g_sun_dir", dir)
	RenderingServer.global_shader_parameter_set("g_sun_on", 0.0)
	if headless:
		return
	_solid = ShaderMaterial.new()
	_solid.shader = CAST
	_crowd = _solid.duplicate()
	_crowd.set_shader_parameter("mode", 2)
	_tree = _solid.duplicate()
	_tree.set_shader_parameter("mode", 3)
	_tree.set_shader_parameter("crowns", preload("res://textures/crowns.webp"))
	vp = SubViewport.new()
	vp.size = SIZES[maxi(level, 1)]
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_debanding = false
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.cull_mask = LAYER
	cam.near = 0.5
	cam.far = RANGE
	var env := Environment.new()                    # czarne tlo = nic nie zaslania slonca
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	cam.environment = env
	vp.add_child(cam)
	cam.current = true
	RenderingServer.global_shader_parameter_set("g_sun_tex", vp.get_texture())
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is MeshInstance3D or n is MultiMeshInstance3D:
			_twin.call_deferred(n))


func load_mode(phone: bool) -> void:
	best = 1 if phone else 2
	var f := ConfigFile.new()
	mode = clampi(int(f.get_value("grafika", "tryb", -1)), -1, 2) if f.load(CFG) == OK else -1
	set_level(best if mode < 0 else mode)


## Menu pauzy: automat -> pelna -> lekka -> prosta.
func cycle() -> void:
	mode = {-1: 2, 2: 1, 1: 0, 0: -1}[mode]
	set_level(best if mode < 0 else mode)
	var f := ConfigFile.new()
	f.set_value("grafika", "tryb", mode)
	f.save(CFG)


func mode_name() -> String:
	return {-1: "automatyczna", 2: "pełna", 1: "lekka", 0: "prosta"}[mode]


func set_level(l: int) -> void:
	l = clampi(l, 0, 2)
	if l == level:
		return
	level = l
	if vp != null and l > 0:
		vp.size = SIZES[l]
		_size = 0.0


func _twin(n) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or n.layers == LAYER or n.has_meta("sun"):
		return
	var m = n.material_override
	if not (m is ShaderMaterial) or m.shader == null:
		return
	var mat: ShaderMaterial
	match m.shader.resource_path.get_file():
		"building.gdshader": mat = _solid
		"object.gdshader":
			mat = _solid
			if m.get_shader_parameter("phase") != null:       # postac: konczyny ruszaja sie razem z nia
				mat = _solid.duplicate()
				mat.set_shader_parameter("mode", 1)
		"crowd.gdshader": mat = _crowd
		"tree.gdshader":
			if m.get_shader_parameter("shadow") == true:
				return
			mat = _tree
		_: return
	var t: GeometryInstance3D
	if n is MultiMeshInstance3D:
		t = MultiMeshInstance3D.new()
		t.multimesh = n.multimesh
	else:
		t = MeshInstance3D.new()
		t.mesh = n.mesh
	t.material_override = mat
	t.layers = LAYER
	t.custom_aabb = n.custom_aabb
	n.set_meta("sun", mat)
	n.set_meta("sun_node", t)
	n.add_child(t)


## Po podmianie siatki (przebranie, przelakierowanie) blizniak dostaje te sama.
static func remesh(n: MeshInstance3D) -> void:
	if n.has_meta("sun_node"):
		n.get_meta("sun_node").mesh = n.mesh


## Kierunek slonca dla godziny h: w poludnie wysoko, rano i wieczorem nisko, wiec cienie sie wydluzaja.
static func sun_dir(h: float) -> Vector3:
	var k := clampf((h - 12.5) / 6.5, -1.0, 1.0)
	k = snappedf(k, 0.004)
	var az := atan2(NOON.z, NOON.x) + k * 0.42
	var el := lerpf(atan2(NOON.y, Vector2(NOON.x, NOON.z).length()) + 0.06, 0.50, pow(absf(k), 1.8))
	return Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))


## Kamera jazdy PKS patrzy z ukosa: tam bez mapy cieni.
func pause() -> void:
	RenderingServer.global_shader_parameter_set("g_sun_on", 0.0)
	RenderingServer.global_shader_parameter_set("g_sun_dir", NOON.normalized())
	if vp != null and _on:
		_on = false
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## c: srodek kadru, vh: wysokosc kadru w kaflach, asp: proporcje ekranu, h: godzina, night: 0 dzien, 1 noc.
func update(c: Vector2, vh: float, asp: float, h: float, night: float) -> void:
	dir = sun_dir(h)
	RenderingServer.global_shader_parameter_set("g_sun_dir", dir)
	var on := level > 0 and not headless and night < 0.8
	RenderingServer.global_shader_parameter_set("g_sun_on", float(level) if on else 0.0)
	if vp == null:
		return
	if on != _on:
		_on = on
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var r := (Vector3.RIGHT - dir * dir.x).normalized()
	var u := dir.cross(r)
	var a := vh * asp * 0.5 + 0.6
	var b := vh * 0.5 + 0.6
	var ex := a * absf(r.x) + b * absf(r.z) + HMAX * 0.5 * absf(r.y)
	var ey := a * absf(u.x) + b * absf(u.z) + HMAX * 0.5 * absf(u.y)
	var px := Vector2(vp.size)
	var need := 2.0 * maxf(ey, ex * px.y / px.x)
	if need > _size or need < _size * 0.86:             # skokowo, zeby cienie nie migotaly przy plynnym przyblizeniu
		_size = pow(1.07, ceilf(log(need) / log(1.07)))
	var texel := _size / px.y
	var o := Vector3(c.x, HMAX * 0.5, c.y)
	# przyciaganie do siatki pikseli mapy
	var or_ := o.dot(r)
	var ou := o.dot(u)
	o += r * (roundf(or_ / texel) * texel - or_) + u * (roundf(ou / texel) * texel - ou)
	cam.size = _size
	cam.global_transform = Transform3D(Basis(r, u, dir), o + dir * (RANGE * 0.5))
	var w := _size * px.x / px.y
	RenderingServer.global_shader_parameter_set("g_sun_o", o)
	RenderingServer.global_shader_parameter_set("g_sun_u", r / w)
	RenderingServer.global_shader_parameter_set("g_sun_v", -u / _size)
	RenderingServer.global_shader_parameter_set("g_sun_px", px)
