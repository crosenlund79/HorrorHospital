class_name Storm
extends Node3D
## Occasional lightning seen through the window, followed by thunder whose delay,
## loudness and character follow the strike distance.
## Outside the window stays a featureless night: the flash brightens a distant
## unlit backdrop (sky glow) and an exterior light that throws the window into the room.

signal strike_started(distance_km: float)

@export var lightning_light_path: NodePath
@export var sky_flash_path: NodePath
@export var thunder_emitter_path: NodePath
@export var first_delay_range := Vector2(6.0, 12.0)
@export var interval_range := Vector2(18.0, 45.0)
@export var distance_km_range := Vector2(0.5, 6.0)
@export var light_max_energy := 1.6
@export var sky_max_energy := 0.55
## Outward direction of the window (local space); strikes are placed around it.
@export var outward := Vector3(0, 0, -1)
@export var thunder_radius_m := 28.0
## Base level of thunder before distance-dependent loudness (sources are 28 m away).
@export var thunder_gain_db := 10.0
## 1.0 = physical speed of sound; < 1 shortens long waits.
@export var delay_scale := 0.6

var _rng := RandomNumberGenerator.new()
var _light: Light3D
var _sky: GeometryInstance3D
var _sky_mat: StandardMaterial3D
var _thunder: SpatialEmitter
var _timer: Timer
var _pulses: Array = []   # [start_time, duration, level]
var _clock := 0.0
var _strength := 0.0


func _ready() -> void:
	_rng.randomize()
	_light = get_node_or_null(lightning_light_path)
	_sky = get_node_or_null(sky_flash_path)
	_thunder = get_node_or_null(thunder_emitter_path)
	if _sky:
		_sky_mat = (_sky as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	_set_flash(0.0)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer)
	_timer.start(_rng.randf_range(first_delay_range.x, first_delay_range.y))


func strike(distance_km := -1.0) -> void:
	if distance_km < 0.0:
		# bias toward distant strikes
		var u := pow(_rng.randf(), 0.7)
		distance_km = lerpf(distance_km_range.x, distance_km_range.y, u)
	_strength = clampf(1.4 / (distance_km + 0.4), 0.15, 1.0)
	var az := deg_to_rad(_rng.randf_range(-65.0, 65.0))
	var el := deg_to_rad(_rng.randf_range(18.0, 45.0))
	var dir := (Basis(Vector3.UP, az) * outward.normalized())
	dir = (dir * cos(el) + Vector3.UP * sin(el)).normalized()
	if _light:
		# light travels from the strike direction into the room
		_light.look_at_from_position(_light.global_position, _light.global_position - global_basis * dir, Vector3.UP)
	_pulses.clear()
	var t := 0.0
	var n := _rng.randi_range(2, 4)
	for i in range(n):
		var dur := _rng.randf_range(0.04, 0.14) if i < n - 1 else _rng.randf_range(0.12, 0.35)
		var lvl := _rng.randf_range(0.45, 1.0) if i != 0 else _rng.randf_range(0.3, 0.7)
		_pulses.append([t, dur, lvl])
		t += dur + _rng.randf_range(0.03, 0.18)
	_clock = 0.0
	strike_started.emit(distance_km)
	if _thunder:
		var name := "thunder_b" if distance_km < 1.3 else ("thunder_a" if distance_km < 3.2 else "thunder_c")
		_thunder.set_sounds(PackedStringArray([name]))
		_thunder.position = dir * thunder_radius_m
		_thunder.volume_db = thunder_gain_db + clampf(-8.0 * log(distance_km) / log(10.0), -8.0, 3.0)
		var delay := distance_km * 1000.0 / 343.0 * delay_scale
		get_tree().create_timer(maxf(delay, 0.25)).timeout.connect(_thunder.play)
		if distance_km < 1.3:
			# a close strike: a low tremor through the building as the thunder arrives
			get_tree().create_timer(maxf(delay, 0.25) + 0.15).timeout.connect(func(): Rumble.pulse(0.0, 0.22, 0.9))


func _on_timer() -> void:
	strike()
	_timer.start(_rng.randf_range(interval_range.x, interval_range.y))


func _process(delta: float) -> void:
	if _pulses.is_empty():
		return
	_clock += delta
	var level := 0.0
	var done := true
	for p in _pulses:
		var start: float = p[0]
		var dur: float = p[1]
		if _clock < start + dur + 0.25:
			done = false
		if _clock >= start:
			var x := (_clock - start) / dur
			# fast attack, exponential decay tail
			var env := 1.0 if x <= 1.0 else exp(-(x - 1.0) * 3.0)
			level = maxf(level, env * float(p[2]))
	_set_flash(level * _strength)
	if done:
		_pulses.clear()
		_set_flash(0.0)


func _set_flash(level: float) -> void:
	if _light:
		_light.light_energy = level * light_max_energy
		_light.visible = level > 0.001
	if _sky_mat:
		_sky_mat.emission_energy_multiplier = level * sky_max_energy
