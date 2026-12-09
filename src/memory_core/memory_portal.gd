class_name MemoryPortal
extends Node3D
## A shimmering doorway of light (R001): behind an opened memory door, and a memory's way
## back to the hallway. [signal entered] fires once when Claire steps into it while
## [member active]. The surface faces +Z/-Z (local); [member size] is width x height and
## the trigger reaches [member depth] behind and in front of the plane.

signal entered

const SHADER := preload("res://src/memory_core/portal.gdshader")

var size := Vector2(0.9, 2.1)
var depth := 0.35
var active := true
var tint := Color(0.62, 0.78, 1.0)
var _mat: ShaderMaterial
var _light: OmniLight3D
var _intensity := 1.0
var _fired := false
var _hum: SpatialEmitter
var _armed_at := 0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.name = "Surface"
	mi.mesh = quad
	mi.position = Vector3(0, size.y * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint", tint)
	mi.material_override = _mat
	add_child(mi)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, size.y * 0.55, 0.25)
	_light.light_color = tint.lerp(Color.WHITE, 0.3)
	_light.omni_range = 2.6
	_light.shadow_enabled = false
	add_child(_light)
	set_intensity(_intensity)
	_armed_at = Time.get_ticks_msec() + 600


func set_intensity(v: float) -> void:
	_intensity = v
	if _mat:
		_mat.set_shader_parameter("intensity", v)
	if _light:
		_light.light_energy = 0.35 * v
		_light.visible = v > 0.01
	if _hum and is_instance_valid(_hum):
		_hum.set_volume(-30.0 + 18.0 * clampf(v, 0.0, 1.0))


## A low positional shimmer sound (released with the portal).
func start_hum() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad and _hum == null:
		_hum = ad.loop_at("mem_portal_hum", to_global(Vector3(0, 1.2, 0)), {"fade_in": 1.0})


func _exit_tree() -> void:
	if _hum and is_instance_valid(_hum):
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.release(_hum, 0.15)
		else:
			_hum.queue_free()
	_hum = null


func _physics_process(_delta: float) -> void:
	if not active or _fired or Time.get_ticks_msec() < _armed_at:
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	var l := to_local(p.global_position)
	if absf(l.x) < size.x * 0.5 and absf(l.z) < depth and l.y > -0.5 and l.y < size.y:
		_fired = true
		entered.emit()


func rearm() -> void:
	_fired = false
	_armed_at = Time.get_ticks_msec() + 600
