class_name BurnWardGlow
extends Node3D
## Burn Ward ambience (Operation 003): now and then, while the player is out in the
## corridor near the open door of the Burn Ward, a living orange glow of flames lights the
## room from inside, silently, and is gone again within seconds. Nothing burns, nothing
## sounds. Independent of the Burn Ward encounter (it waits while that one runs).

## Where the flames would be (world): low, among the beds.
@export var flame_points := PackedVector3Array([Vector3(6.4, 0.55, -4.3), Vector3(5.6, 0.4, -3.1)])
## The corridor stretch the player must be in (x min, z min, x max, z max).
@export var watch_rect := Rect2(1.2, -1.15, 7.0, 2.3)
@export var door_name := "RoomB"
## Seconds between glows (random in this range) and before the first one.
@export var interval := Vector2(70.0, 190.0)
@export var first_delay := Vector2(45.0, 90.0)
@export var energy := 2.6

var _lights: Array[OmniLight3D] = []
var _wait := 0.0
var _rng := RandomNumberGenerator.new()
var _glowing := false
var _t := 0.0
var _env := 0.0


func _ready() -> void:
	_rng.randomize()
	_wait = _rng.randf_range(first_delay.x, first_delay.y)
	for i in flame_points.size():
		var l := OmniLight3D.new()
		l.name = "Flame%d" % i
		l.light_color = Color(1.0, 0.45, 0.12)
		l.omni_range = 5.5
		l.omni_attenuation = 1.1
		l.shadow_enabled = true
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		l.global_position = flame_points[i]
		_lights.append(l)


func _process(delta: float) -> void:
	_t += delta
	if _glowing:
		for i in _lights.size():
			var l := _lights[i]
			# flames: a few incommensurate flickers and a slow sway of the light itself
			var f := 0.72 + 0.14 * sin(_t * 13.0 + i * 2.0) + 0.09 * sin(_t * 23.7 + i) + 0.07 * sin(_t * 5.3 + i * 4.0)
			l.light_energy = energy * _env * f * (1.0 if i == 0 else 0.6)
			l.position.y = flame_points[i].y - global_position.y + 0.05 * sin(_t * 3.1 + i)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if not _ready_to_glow():
		_wait = 2.0
		return
	_glow()


func _ready_to_glow() -> bool:
	var ad := AudioDirector.of(get_tree())
	if ad and ad.is_encounter_active():
		return false
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null or not watch_rect.has_point(Vector2(p.global_position.x, p.global_position.z)):
		return false
	for d in get_tree().get_nodes_in_group(Door.GROUP):
		if d.name == door_name:
			return (d as Door).angle_deg > 25.0
	return false


func _glow() -> void:
	_glowing = true
	for l in _lights:
		l.visible = true
	var hold := _rng.randf_range(1.6, 3.4)
	var tw := create_tween()
	tw.tween_property(self, "_env", 1.0, _rng.randf_range(0.35, 0.7)).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(hold)
	tw.tween_property(self, "_env", 0.0, _rng.randf_range(0.25, 0.45)).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_glowing = false
		for l in _lights:
			l.visible = false
			l.light_energy = 0.0
		_wait = _rng.randf_range(interval.x, interval.y))
