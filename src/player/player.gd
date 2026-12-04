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


func _ready() -> void:
	_yaw = rotation.y
	rotation.y = 0.0
	head.rotation.y = _yaw
	_pitch = mount.rotation.x
	var names := PackedStringArray()
	for i in range(1, 26):
		names.append("footstep_%02d" % i)
	footsteps.set_sounds(names)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and look_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - m.relative.y * mouse_sensitivity, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
		head.rotation.y = _yaw
		mount.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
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
