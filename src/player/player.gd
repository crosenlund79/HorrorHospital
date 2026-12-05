class_name FirstPersonPlayer
extends CharacterBody3D
## First-person walker: WASD + mouse look, footsteps by distance travelled.
## The camera sits on $Head/Mount; the perception layer may offset the Camera3D itself.

@export var walk_speed := 1.25
@export var acceleration := 6.0
@export var deceleration := 9.0
@export var mouse_sensitivity := 0.0022
@export var max_pitch_degrees := 82.0
@export var stride_length := 0.68
@export var footstep_side_offset := 0.11

@onready var head: Node3D = $Head
@onready var mount: Node3D = $Head/Mount
@onready var camera: Camera3D = $Head/Mount/Camera3D
@onready var footsteps: SpatialEmitter = $Footsteps

var _yaw := 0.0
var _pitch := 0.0
var _stride_accum := 0.0
var _left_foot := false
var look_enabled := true
var movement_enabled := true
## 0..1: woozy camera sway (scripted vision events).
var sway_amount := 0.0
var _lock_point := Vector3.INF
var _lock_strength := 0.0
var _lock_tween: Tween
var _sway_t := 0.0
var _sway_noise := FastNoiseLite.new()
## When true, footsteps are played by the body ([PlayerBody]) as each foot lands.
var external_footsteps := false
## Scripted offset of the view (yaw, pitch in radians) on top of the look, e.g. a shake
## of the head; it does not change where the player is looking.
var look_offset := Vector2.ZERO


func _ready() -> void:
	add_to_group(&"player")
	_sway_noise.frequency = 0.35
	_sway_noise.seed = randi()
	_yaw = rotation.y
	rotation.y = 0.0
	head.rotation.y = _yaw
	_pitch = mount.rotation.x
	footsteps.set_sounds(PackedStringArray(["footstep"]))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and look_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - m.relative.y * mouse_sensitivity, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
		_apply_view()


## Turns the view towards [param point] and holds it there, ignoring the mouse, until
## [method release_look]. [param blend_in] seconds to reach full strength.
func lock_look_at(point: Vector3, blend_in := 1.2) -> void:
	_lock_point = point
	look_enabled = false
	if _lock_tween:
		_lock_tween.kill()
	_lock_tween = create_tween()
	_lock_tween.tween_property(self, "_lock_strength", 1.0, maxf(blend_in, 0.01))


func release_look(blend_out := 1.0) -> void:
	if _lock_tween:
		_lock_tween.kill()
	_lock_tween = create_tween()
	_lock_tween.tween_property(self, "_lock_strength", 0.0, maxf(blend_out, 0.01))
	_lock_tween.tween_callback(func():
		_lock_point = Vector3.INF
		look_enabled = true)


## Camera yaw (radians, 0 = looking along -Z).
func get_yaw() -> float:
	return _yaw


## Camera pitch (radians, negative = looking down).
func get_pitch() -> float:
	return _pitch


## A footstep at [param at] (world position of the landing foot).
func play_footstep(at: Vector3) -> void:
	footsteps.global_position = at + Vector3(0.0, 0.03, 0.0)
	footsteps.play()


## Sets the view pitch (radians, negative = down), e.g. for a scripted start.
func set_pitch(value: float) -> void:
	_pitch = clampf(value, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_apply_view()


func is_look_locked() -> bool:
	return _lock_point != Vector3.INF


func _process(delta: float) -> void:
	if _lock_point != Vector3.INF and _lock_strength > 0.0:
		var eye := mount.global_position
		var d := _lock_point - eye
		var ty := atan2(-d.x, -d.z)
		var tp := atan2(d.y, Vector2(d.x, d.z).length())
		var k := 1.0 - exp(-delta * 5.0 * _lock_strength)
		_yaw = lerp_angle(_yaw, ty, k)
		_pitch = lerpf(_pitch, clampf(tp, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees)), k)
	if sway_amount > 0.001:
		_sway_t += delta
	_apply_view()


func _apply_view() -> void:
	var sy := 0.0
	var sp := 0.0
	var sr := 0.0
	if sway_amount > 0.001:
		sy = _sway_noise.get_noise_2d(_sway_t * 10.0, 3.0) * deg_to_rad(4.0) * sway_amount
		sp = _sway_noise.get_noise_2d(_sway_t * 10.0, 41.0) * deg_to_rad(3.0) * sway_amount
		sr = (_sway_noise.get_noise_2d(_sway_t * 7.0, 97.0) * 7.0 + sin(_sway_t * 1.7) * 2.0) * deg_to_rad(1.0) * sway_amount
	head.rotation.y = _yaw + sy + look_offset.x
	mount.rotation = Vector3(_pitch + sp + look_offset.y, 0.0, sr)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if movement_enabled else Vector2.ZERO
	var dir := (head.global_basis * Vector3(input.x, 0.0, input.y))
	dir.y = 0.0
	dir = dir.normalized() * minf(input.length(), 1.0)
	var target := dir * walk_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if target.length() > horizontal.length() else deceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= 9.81 * delta
	else:
		velocity.y = -0.1
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_advance_footsteps(moved, horizontal.length())


func _advance_footsteps(moved: float, speed: float) -> void:
	if external_footsteps:
		return
	if speed < 0.15:
		# settle: a final step when stopping mid-stride
		if _stride_accum > stride_length * 0.45:
			_step()
		_stride_accum = 0.0
		return
	_stride_accum += moved
	if _stride_accum >= stride_length:
		_stride_accum -= stride_length
		_step()


func _step() -> void:
	_left_foot = not _left_foot
	var side := -footstep_side_offset if _left_foot else footstep_side_offset
	footsteps.position = Basis(Vector3.UP, _yaw) * Vector3(side, 0.0, -0.05) + Vector3(0.0, 0.03, 0.0)
	footsteps.play()
