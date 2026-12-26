extends CanvasLayer
## Post-processing: bloom (shaders/bloom.gdshader). Dziala tylko wieczorem i w nocy, w dzien jest wylaczony.
## Na slabszych telefonach mozna calkiem wylaczyc: ENABLED = false.

const ENABLED := true
const BLOOM_STRENGTH := 0.6

var _rect: ColorRect
var _mat: ShaderMaterial
var _ao: MeshInstance3D            # zacienienie zakamarkow (shaders/ao.gdshader), przyklejone do kamery


func _ready() -> void:
	layer = 0                       # pod interfejsem (HUD siedzi w CanvasLayer 1)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/bloom.gdshader")
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


## Zacienienie zakamarkow: tylko pelna jakosc grafiki.
func set_sun(cam: Camera3D, on: bool, night: float) -> void:
	if not on:
		if _ao != null:
			_ao.visible = false
		return
	if _ao == null:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_ao = MeshInstance3D.new()
		_ao.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ao.gdshader")
		m.render_priority = -50                 # po bryłach, przed koronami drzew i dymem
		_ao.material_override = m
		_ao.position = Vector3(0, 0, -20)
		_ao.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
		cam.add_child(_ao)
	_ao.visible = true
	var vp := cam.get_viewport()
	var h := vp.get_visible_rect().size.y * vp.scaling_3d_scale * vp.get_screen_transform().get_scale().y
	_ao.material_override.set_shader_parameter("tile_px", h / (2.0 * cam.position.y * tan(deg_to_rad(cam.fov) * 0.5)))
	_ao.material_override.set_shader_parameter("strength", lerpf(1.0, 0.62, night))


## night: 0 dzien, ~0.5 zmierzch, 1 noc (jak g_night).
func set_night(night: float) -> void:
	var k := smoothstep(0.15, 0.8, night)
	_rect.visible = ENABLED and k > 0.01
	if not _rect.visible:
		return
	_mat.set_shader_parameter("strength", BLOOM_STRENGTH * k)
	# o zmierzchu tlo jest jasniejsze, wiec prog wyzszy; w nocy nizszy
	_mat.set_shader_parameter("threshold", lerpf(0.55, 0.30, smoothstep(0.5, 1.0, night)))
