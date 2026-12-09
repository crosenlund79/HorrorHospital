class_name FirstPersonPlayer
extends CharacterBody3D
## First-person walker: WASD + mouse look (or the arrow keys in the keyboard-only test
## mode, [KeyboardMode]), footsteps by distance travelled.
## The camera sits on $Head/Mount; the perception layer may offset the Camera3D itself.

## Each of Claire's footsteps as it sounds (Operation 008: the Other Presence listens for them).
signal footstep(at: Vector3, gain_db: float)

@export var walk_speed := 1.25
@export var acceleration := 6.0
@export var deceleration := 9.0
@export var mouse_sensitivity := 0.0022
@export var max_pitch_degrees := 82.0
@export var stride_length := 0.68
@export var footstep_side_offset := 0.11
## Right-stick look (D2): full deflection turns this fast (rad/s) at sensitivity 1.
@export var stick_yaw_rate := 2.5
@export var stick_pitch_rate := 1.7
## Keyboard-only test mode ([KeyboardMode]): a held arrow key turns this fast (rad/s) at
## sensitivity 1, easing in and out.
@export var key_yaw_rate := 1.5
@export var key_pitch_rate := 1.0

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
## Extra camera roll in radians (R002: balancing on the rope), added to any sway.
var roll_offset := 0.0
## Controller look settings (from [GameSettings], applied by the game scene).
var stick_sensitivity := 1.0
var stick_deadzone := 0.15
var invert_y := false
var _stick_vel := Vector2.ZERO
var key_look_sensitivity := 1.0
var _key_vel := Vector2.ZERO
## Operation 006: scales of look speed and walking speed, set by held items (the camera's
## viewfinder narrows the view and slows the walk).
var look_scale := 1.0
var speed_scale := 1.0
## Operation 013: scripted walking (cutscenes) while [member movement_enabled] is off: a
## world-space direction on the floor, its length 0..1 the share of walking speed. She
## walks with the usual acceleration, body animation and footsteps.
var autopilot := Vector3.ZERO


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
		_yaw -= m.relative.x * mouse_sensitivity * look_scale
		_pitch = clampf(_pitch - m.relative.y * mouse_sensitivity * look_scale, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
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


## A footstep at [param at] (world position of the landing foot), [param gain_db] relative
## to the normal step (a foot settling as she stops is quieter).
func play_footstep(at: Vector3, gain_db := 0.0) -> void:
	footsteps.global_position = at + Vector3(0.0, 0.03, 0.0)
	var base := footsteps.volume_db
	footsteps.volume_db = base + gain_db
	footsteps.play()
	footsteps.volume_db = base
	footstep.emit(at, gain_db)


## Radial deadzone of the movement stick (keys are unaffected: they are 0 or 1).
func move_deadzone() -> float:
	return clampf(stick_deadzone, 0.05, 0.5)


## Horizontal speed the player is really moving at now (m/s).
func ground_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## True while the player is asking to move (stick or keys), regardless of obstacles.
func wants_to_move() -> bool:
	return movement_enabled and Input.get_vector("move_left", "move_right", "move_forward", "move_back", move_deadzone()).length() > 0.05


## Sets the view pitch (radians, negative = down), e.g. for a scripted start.
func set_pitch(value: float) -> void:
	_pitch = clampf(value, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_apply_view()


## Sets the view yaw (radians, 0 = looking along -Z), e.g. for a scripted sequence.
func set_yaw(value: float) -> void:
	_yaw = value
	_apply_view()


func is_look_locked() -> bool:
	return _lock_point != Vector3.INF


## Right stick: a radial deadzone (no drift), the rest rescaled to 0..1 and curved for
## fine aim near the centre, eased so the view starts and stops smoothly; slower while
## the aim rests on something small (a lift button), so it can be picked out.
func _stick_look(delta: float) -> void:
	var raw := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.0)
	var m := raw.length()
	var want := Vector2.ZERO
	if m > stick_deadzone:
		var k := clampf((m - stick_deadzone) / maxf(1.0 - stick_deadzone, 0.01), 0.0, 1.0)
		want = raw / m * pow(k, 1.7)
	var slow := 1.0
	var it := get_node_or_null("Interactor") as Interactor
	if it and it.highlighted() is ElevatorButton:
		slow = 0.5
	want *= stick_sensitivity * slow * look_scale
	_stick_vel = _stick_vel.lerp(want, 1.0 - exp(-delta * 14.0))
	if _stick_vel.length() < 0.0005:
		_stick_vel = Vector2.ZERO
		return
	_yaw -= _stick_vel.x * stick_yaw_rate * delta
	var dy := _stick_vel.y * stick_pitch_rate * delta
	_pitch = clampf(_pitch + (dy if invert_y else -dy), -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))


## Keyboard-only test mode: the arrow keys turn the view smoothly while held (not while a
## panel such as F10's has keyboard focus).
func _key_look(delta: float) -> void:
	var want := Vector2.ZERO
	if KeyboardMode.active and get_viewport().gui_get_focus_owner() == null:
		want = Input.get_vector(&"kb_look_left", &"kb_look_right", &"kb_look_up", &"kb_look_down")
		var it := get_node_or_null("Interactor") as Interactor
		var slow := 0.5 if it and it.highlighted() is ElevatorButton else 1.0
		want *= key_look_sensitivity * slow * look_scale
	_key_vel = _key_vel.lerp(want, 1.0 - exp(-delta * 8.0))
	if want == Vector2.ZERO and _key_vel.length() < 0.02:
		_key_vel = Vector2.ZERO
		return
	_yaw -= _key_vel.x * key_yaw_rate * delta
	_pitch = clampf(_pitch - _key_vel.y * key_pitch_rate * delta, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))


func _process(delta: float) -> void:
	if look_enabled and _lock_point == Vector3.INF and not get_tree().paused:
		_stick_look(delta)
		_key_look(delta)
	else:
		_key_vel = Vector2.ZERO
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
	mount.rotation = Vector3(_pitch + sp + look_offset.y, 0.0, sr + roll_offset)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back", move_deadzone()) if movement_enabled else Vector2.ZERO
	var dir := (head.global_basis * Vector3(input.x, 0.0, input.y))
	dir.y = 0.0
	dir = dir.normalized() * minf(input.length(), 1.0)
	if not movement_enabled and autopilot != Vector3.ZERO:
		dir = Vector3(autopilot.x, 0.0, autopilot.z).limit_length(1.0)
	var target := dir * walk_speed * speed_scale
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
	footstep.emit(footsteps.global_position, 0.0)
