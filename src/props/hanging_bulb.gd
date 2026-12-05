class_name HangingBulb
extends Node3D
## A bare bulb on a cloth flex with its own pull-cord switch (assets/models/hanging_bulb.glb,
## origin at the ceiling). Lit only while switched on AND the ward has power; the switch
## state survives power cuts. Pulling the cord sets the bulb swinging a little.

signal switched(on: bool)

const MODEL := preload("res://assets/models/hanging_bulb.glb")
const GROUP := &"bulbs"
const BULB_CENTRE := Vector3(0.0, -0.79, 0.0)
const WARM := Color(1.0, 0.71, 0.42)

@export var switched_on := false
@export var energy := 1.6
@export var light_range := 7.5

var light: OmniLight3D
var _swing: Node3D
var _bulb_mat: StandardMaterial3D
var _flicker := 0.0
var _flicker_t := 0.0
var _swing_amp := 0.0
var _swing_t := 0.0
var _swing_axis := Vector3.RIGHT
var _hum: SpatialEmitter
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	_swing = Node3D.new()
	_swing.name = "Swing"
	add_child(_swing)
	var model := MODEL.instantiate()
	_swing.add_child(model)
	var bulb := model.find_child("Bulb", true, false) as MeshInstance3D
	if bulb:
		var base := bulb.get_active_material(0) as StandardMaterial3D
		_bulb_mat = (base.duplicate() if base else StandardMaterial3D.new()) as StandardMaterial3D
		_bulb_mat.emission_enabled = true
		_bulb_mat.emission = WARM
		bulb.material_override = _bulb_mat
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light = OmniLight3D.new()
	light.name = "Light"
	light.position = BULB_CENTRE
	light.light_color = WARM
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.light_size = 0.04
	light.shadow_enabled = true
	light.shadow_blur = 1.2
	light.light_volumetric_fog_energy = 0.6
	light.light_cull_mask = 0xFFFFF & ~HospitalRoom.GLASS_LAYER
	_swing.add_child(light)
	Interactor.make_zone(_swing, Vector3(0.16, 0.8, 0.16), Vector3(0.03, -1.0, 0.0))
	var grid := PowerGrid.of(get_tree())
	if grid:
		grid.power_changed.connect(func(_p): _refresh())
	_refresh()


## The pull cord, pinched where the view ray met it and pulled down (see [HandReach]).
func get_grip(by: Node, hit: Vector3) -> Dictionary:
	var cord_top := _swing.global_transform * Vector3(0.03, -0.62, 0.0)
	var cord_end := _swing.global_transform * Vector3(0.03, -1.38, 0.0)
	var t := clampf((hit.y - cord_end.y) / maxf(cord_top.y - cord_end.y, 0.01), 0.0, 1.0)
	var point := cord_end.lerp(cord_top, t * 0.6)
	# never higher up the cord than a raised hand gets (the cord's end at the least)
	if by is Node3D:
		var top := (by as Node3D).global_position.y + 1.72
		if point.y > top:
			point = cord_end.lerp(cord_top, clampf((top - cord_end.y) / maxf(cord_top.y - cord_end.y, 0.01), 0.0, 1.0))
	return {"point": point, "kind": "pinch", "motion": Vector3(0, -0.07, 0)}


func is_lit() -> bool:
	var grid := PowerGrid.of(get_tree())
	return switched_on and (grid == null or grid.powered)


func interact(_by: Node) -> void:
	set_switched(not switched_on)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("pullcord_click", global_transform * Vector3(0.04, -0.7, 0.0))
	swing(0.05)


func set_switched(on: bool) -> void:
	switched_on = on
	_refresh()
	switched.emit(on)


## Scripted flicker for [param seconds] (only visible while lit).
func flicker(seconds := 1.5) -> void:
	_flicker = maxf(_flicker, seconds)
	if is_lit():
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_at("light_flicker", global_transform * BULB_CENTRE)


## Sets the bulb swinging on its flex (radians of amplitude).
func swing(amplitude: float) -> void:
	_swing_amp = maxf(_swing_amp, amplitude)
	_swing_axis = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()


func _refresh() -> void:
	var lit := is_lit()
	light.visible = lit
	light.light_energy = energy
	if _bulb_mat:
		_bulb_mat.emission_energy_multiplier = 6.0 if lit else 0.0
	var ad := AudioDirector.of(get_tree())
	if lit and _hum == null and ad:
		_hum = ad.loop_at("bulb_hum", light, {"fade_in": 0.4})
	elif not lit and _hum != null:
		ad.release(_hum, 0.2)
		_hum = null
	set_process(lit or _swing_amp > 0.0)


func _process(delta: float) -> void:
	if _swing_amp > 0.0005:
		_swing_t += delta
		_swing_amp *= exp(-delta * 0.35)
		# pendulum of ~0.8 m: ~0.56 Hz
		_swing.rotation = _swing_axis * _swing_amp * sin(_swing_t * TAU * 0.56)
	else:
		_swing_amp = 0.0
		_swing.rotation = Vector3.ZERO
	if not light.visible:
		if _swing_amp == 0.0:
			set_process(false)
		return
	if _flicker > 0.0:
		_flicker -= delta
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			_flicker_t = _rng.randf_range(0.03, 0.14)
			var k := 0.0 if _rng.randf() < 0.35 else _rng.randf_range(0.2, 1.0)
			light.light_energy = energy * k
			if _bulb_mat:
				_bulb_mat.emission_energy_multiplier = 6.0 * k
	elif light.light_energy != energy:
		light.light_energy = energy
		if _bulb_mat:
			_bulb_mat.emission_energy_multiplier = 6.0
