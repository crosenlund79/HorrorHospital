class_name Basement
extends Node3D
## Operation 005: the hospital basement (floor -1), for atmosphere and exploration only.
## Much darker than the ward: damp concrete, exposed pipes, a boiler room, storage,
## laundry and an electrical room, the locked mortuary at the corridor's west end.
##
## Light: one weak, failing bulb at the lobby's far end, a cold trace of night through the
## boiler room's light-well, the lift's lamp while its doors are open, and Claire's
## lighter. While the player is down here the camera's automatic exposure may not lift
## the dark as far as it does upstairs, and the ambient fill drops.
##
## Sound: a damp, low bed (the ward's room tone and drones, darker), drips, and now and
## then the pipes knock or groan somewhere (the first time Claire says something).

const GROUP := &"basement"
## World height of the basement floor.
const FLOOR_Y := -14.4
## Camera exposure limits down here (the ward uses the pipeline's defaults).
const AE_MAX_SENSITIVITY := 900.0
const AMBIENT_ENERGY := 0.012
const DARK_IDLE_SECONDS := 7.0
const DRIP_SPOTS := [Vector3(-5.6, 2.6, -1.4), Vector3(-11.8, 2.5, 2.4), Vector3(-6.3, 2.6, -6.4),
	Vector3(-3.6, 2.4, 4.8), Vector3(5.2, 2.6, 0.4), Vector3(-1.7, 2.6, -1.0)]
const KNOCK_SPOTS := [Vector3(-13.0, 2.6, -1.9), Vector3(-1.0, 2.7, -0.4), Vector3(-6.0, 2.2, 0.4),
	Vector3(2.0, 2.7, -2.0), Vector3(-9.5, 2.6, -1.2)]
## The boiler room's light-well (local) for drafts on the flame.
const WELL := Vector3(-3.6, 2.3, 6.6)

var active := false
var _bulb: OmniLight3D
var _bulb_glass: MeshInstance3D
var _moon: SpotLight3D
var _rng := RandomNumberGenerator.new()
var _drips: Array[SpatialEmitter] = []
var _next_drip := 2.0
var _next_knock := 25.0
var _knocks := 0
var _dark_t := 0.0
var _hinted := false
var _arrived_once := false
var _flick := 1.0
var _flick_t := 0.0
var _saved_ae := -1.0
var _saved_ambient := -1.0


static func of(tree: SceneTree) -> Basement:
	return tree.get_first_node_in_group(GROUP) as Basement if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	_build_lights()
	visibility_changed.connect(_on_visibility)
	var e := Elevator.of(get_tree()) if is_inside_tree() else null
	if e == null:
		_connect_elevator.call_deferred()
	else:
		e.arrived.connect(_on_arrived)


func _connect_elevator() -> void:
	var e := Elevator.of(get_tree())
	if e and not e.arrived.is_connected(_on_arrived):
		e.arrived.connect(_on_arrived)


func _build_lights() -> void:
	# a single failing bulb on a flex at the lobby's east end
	_bulb = OmniLight3D.new()
	_bulb.name = "LobbyBulb"
	_bulb.position = Vector3(7.6, 2.35, -2.1)
	_bulb.light_color = Color(1.0, 0.7, 0.42)
	_bulb.light_energy = 0.16
	_bulb.omni_range = 5.5
	_bulb.omni_attenuation = 1.5
	_bulb.shadow_enabled = true
	add_child(_bulb)
	_bulb_glass = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.03
	sph.height = 0.075
	_bulb_glass.mesh = sph
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.18, 0.15)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.66, 0.36)
	gm.emission_energy_multiplier = 2.0
	_bulb_glass.material_override = gm
	_bulb_glass.position = _bulb.position + Vector3(0, 0.03, 0)
	_bulb_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulb_glass)
	var cord := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.004
	cyl.bottom_radius = 0.004
	cyl.height = 0.5
	cord.mesh = cyl
	cord.position = _bulb.position + Vector3(0, 0.31, 0)
	add_child(cord)
	# night through the light-well: faint and cold, never a view
	_moon = SpotLight3D.new()
	_moon.name = "LightWellGlow"
	_moon.position = Vector3(-3.6, 4.4, 7.25)
	_moon.rotation = Vector3(deg_to_rad(-62.0), 0.0, 0.0)
	_moon.light_color = Color(0.55, 0.64, 0.82)
	_moon.light_energy = 0.55
	_moon.spot_range = 9.0
	_moon.spot_angle = 24.0
	_moon.spot_attenuation = 1.2
	_moon.shadow_enabled = true
	_moon.light_volumetric_fog_energy = 2.5
	add_child(_moon)


func _on_visibility() -> void:
	set_active(is_visible_in_tree())


## Called as the level is shown (the car arrives) or hidden (it leaves).
func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	_apply_exposure(on)
	var ad := AudioDirector.of(get_tree())
	if on:
		_dark_t = 0.0
		_next_knock = _rng.randf_range(20.0, 45.0)
		if ad:
			for i in 3:
				var spot: Vector3 = DRIP_SPOTS[_rng.randi_range(0, DRIP_SPOTS.size() - 1)]
				var e := ad.loop_at("drip", to_global(spot), {"volume_db": -36.0, "fade_in": 3.0})
				if e:
					_drips.append(e)
	else:
		if ad:
			for e in _drips:
				ad.release(e, 1.5)
		_drips.clear()


func _apply_exposure(dark: bool) -> void:
	var fp := get_tree().get_first_node_in_group(&"footage_pipeline")
	if fp == null:
		for n in get_tree().root.find_children("*", "FootagePipeline", true, false):
			fp = n
			break
	if fp and fp.has_method("set_exposure_limit"):
		fp.call("set_exposure_limit", AE_MAX_SENSITIVITY if dark else -1.0)
	var we := _world_environment()
	if we and we.environment:
		if dark:
			_saved_ambient = we.environment.ambient_light_energy
			we.environment.ambient_light_energy = AMBIENT_ENERGY
		elif _saved_ambient >= 0.0:
			we.environment.ambient_light_energy = _saved_ambient


func _world_environment() -> WorldEnvironment:
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		return n as WorldEnvironment
	return null


func _on_arrived(f: int) -> void:
	if f != -1:
		return
	var mono := Monologue.of(get_tree())
	if mono and not _arrived_once:
		mono.cue("arrive:basement")
	_arrived_once = true


func _process(delta: float) -> void:
	if not active:
		return
	# the failing bulb: long steady stretches, then it stutters or browns out
	_flick_t -= delta
	if _flick_t <= 0.0:
		var r := _rng.randf()
		if r < 0.06:
			_flick = 0.0
			_flick_t = _rng.randf_range(0.05, 0.35)
		elif r < 0.2:
			_flick = _rng.randf_range(0.3, 0.75)
			_flick_t = _rng.randf_range(0.04, 0.12)
		else:
			_flick = lerpf(_flick, 1.0, 0.7)
			_flick_t = _rng.randf_range(0.1, 1.4)
	_bulb.light_energy = move_toward(_bulb.light_energy, 0.16 * _flick, delta * 4.0)
	(_bulb_glass.material_override as StandardMaterial3D).emission_energy_multiplier = 2.0 * _bulb.light_energy / 0.16
	var ad := AudioDirector.of(get_tree())
	var encounter := ad != null and ad.is_encounter_active()
	# pipes: knocks and groans somewhere along the mains
	_next_knock -= delta
	if _next_knock <= 0.0 and not encounter:
		_next_knock = _rng.randf_range(35.0, 90.0)
		var spot: Vector3 = KNOCK_SPOTS[_rng.randi_range(0, KNOCK_SPOTS.size() - 1)]
		if ad:
			ad.play_at("amb_pipe_knocking" if _rng.randf() < 0.65 else "bsm_pipe_groan", to_global(spot))
		_knocks += 1
		if _knocks == 1:
			var mono := Monologue.of(get_tree())
			if mono:
				mono.cue("pipe_knock")
	# odd single drips into puddles
	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = _rng.randf_range(2.5, 9.0)
		if ad:
			var p: Vector3 = DRIP_SPOTS[_rng.randi_range(0, DRIP_SPOTS.size() - 1)] + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
			ad.play_at("bsm_drip_puddle", to_global(Vector3(p.x, 0.05, p.z)), {"volume_db": -34.0})
	# Claire reaches for the lighter if she stands in the dark down here
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var lighter := _lighter()
	if player and lighter:
		var in_car := Elevator.of(get_tree()) != null and Elevator.of(get_tree()).player_inside()
		if not lighter.lit and not in_car and player.global_position.y < FLOOR_Y + 2.0:
			_dark_t += delta
			if _dark_t > DARK_IDLE_SECONDS and not _hinted:
				_hinted = true
				var mono := Monologue.of(get_tree())
				if mono:
					mono.cue("dark_idle")
		else:
			_dark_t = 0.0
		var d := to_local(player.global_position).distance_to(WELL)
		lighter.draft = clampf(1.0 - d / 3.5, 0.0, 1.0) * 0.8


func _lighter() -> Lighter:
	for n in get_tree().get_nodes_in_group(&"player"):
		for l in (n as Node).find_children("*", "Lighter", true, false):
			return l as Lighter
	return null
