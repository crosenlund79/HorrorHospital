class_name FixtureLamp
extends Node3D
## Operation 007: a fixed electric lamp that is simply on whenever the ward has power (the
## nurses' desk lamp): a motivated warm source. Shows [member model], puts a small glowing
## bulb and a light at the model's "BulbCentre" marker (or [member bulb_offset]), follows the
## fuse box (PowerGrid) and now and then dips. In the [code]light_sources[/code] group, so the
## darkness reminder counts it as light.

const GROUP := &"light_sources"

@export var model: PackedScene
@export var bulb_offset := Vector3(0, 0.4, 0)
@export var color := Color(1.0, 0.8, 0.6)
@export var energy := 0.9
@export var light_range := 4.0
@export var spot := false
@export var spot_angle := 55.0
@export var shadows := true
@export var flicker_chance := 0.02   ## per second
## How far the darkness watcher counts this lamp as light (m).
@export var light_reach := 3.0

var light: Light3D
var _bulb_mat := StandardMaterial3D.new()
var _dip := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	var centre := bulb_offset
	if model:
		var m := model.instantiate() as Node3D
		add_child(m)
		var marker := m.find_child("BulbCentre", true, false) as Node3D
		if marker:
			centre = marker.position
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	bulb.mesh = sm
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bulb_mat.albedo_color = Color(0.9, 0.88, 0.8)
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = color
	bulb.material_override = _bulb_mat
	bulb.position = centre
	add_child(bulb)
	if spot:
		var s := SpotLight3D.new()
		s.spot_range = light_range
		s.spot_angle = spot_angle
		s.spot_attenuation = 1.1
		light = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = light_range
		o.omni_attenuation = 1.3
		light = o
	light.position = centre + Vector3(0, -0.03, 0)
	light.light_color = color
	light.light_size = 0.03
	light.shadow_enabled = shadows
	light.shadow_blur = 1.2
	# performance: its shadow is drawn only nearby; from far away the light fades out
	light.distance_fade_enabled = true
	light.distance_fade_begin = 14.0
	light.distance_fade_shadow = 8.0
	light.distance_fade_length = 3.0
	light.light_volumetric_fog_energy = 0.4
	light.light_cull_mask = 0xFFFFF & ~HospitalRoom.GLASS_LAYER
	add_child(light)
	var grid := PowerGrid.of(get_tree())
	if grid:
		grid.power_changed.connect(func(_p): _refresh())
	_refresh()


func is_lit() -> bool:
	var grid := PowerGrid.of(get_tree())
	return grid == null or grid.powered


func _refresh() -> void:
	var lit := is_lit()
	light.visible = lit
	light.light_energy = energy
	_bulb_mat.emission_energy_multiplier = 4.0 if lit else 0.0
	set_process(lit and flicker_chance > 0.0)


func _process(delta: float) -> void:
	if _dip > 0.0:
		_dip -= delta
		var k := _rng.randf_range(0.35, 0.9)
		light.light_energy = energy * (k if _dip > 0.0 else 1.0)
		_bulb_mat.emission_energy_multiplier = 4.0 * (k if _dip > 0.0 else 1.0)
	elif _rng.randf() < flicker_chance * delta:
		_dip = _rng.randf_range(0.08, 0.35)
