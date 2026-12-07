class_name FootagePipeline
extends CanvasLayer
## Found-footage perception layer, independent of any environment content.
##
## Works on whatever Camera3D is current in the viewport. When enabled it:
## - gives the camera its own physically-based exposure with automatic adaptation,
## - adds handheld behaviour (rotational inertia following the camera's parent,
##   gentle breathing drift and walk sway) as an offset on the camera node only,
## - renders the lens/sensor model (footage_post.gdshader) over the frame.
## When disabled the camera is restored exactly (clean rendering).
## Requirements on content: the camera's parent is the "intended" view (a mount).

signal enabled_changed(enabled: bool)

const POST_SHADER := preload("res://src/perception/footage_post.gdshader")
## Operation 009: the reduced pass (one lens sample, no sharpening or chromatic aberration,
## no mipmapped screen copy); same look in outline, a fraction of the cost.
const POST_SHADER_LITE := preload("res://src/perception/footage_post_lite.gdshader")

@export var enabled := true:
	set = set_enabled

@export_group("Exposure")
@export var ae_min_sensitivity := 50.0
@export var ae_max_sensitivity := 6400.0
@export var ae_speed := 0.45
@export var ae_scale := 0.32
@export var exposure_multiplier := 1.0

@export_group("Handheld")
## Rotational inertia: natural frequency (Hz) and damping of the follow spring.
@export var follow_frequency := 3.2
@export var follow_damping := 0.82
## Breathing/drift amplitude in degrees.
@export var drift_degrees := 0.22
@export var drift_hz := 0.22
## Fine hand tremor amplitude in degrees.
@export var tremor_degrees := 0.04
## Walking sway: vertical bob (m) and roll (deg) per stride at walking speed.
@export var walk_bob_m := 0.010
@export var walk_roll_degrees := 0.35
@export var stride_length_m := 0.68

var _rect: ColorRect
var _material: ShaderMaterial
var _attrs: CameraAttributesPractical
var _camera: Camera3D
var _noise := FastNoiseLite.new()
var _t := 0.0
var _q := Quaternion.IDENTITY
var _w := Vector3.ZERO
var _last_mount_pos := Vector3.ZERO
var _walk_phase := 0.0
var _walk_amount := 0.0
var _frame := 0


func _ready() -> void:
	layer = 100
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	_material = ShaderMaterial.new()
	_material.shader = POST_SHADER
	_rect = ColorRect.new()
	_rect.name = "FootagePost"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	_attrs = CameraAttributesPractical.new()
	_attrs.auto_exposure_enabled = true
	_attrs.auto_exposure_min_sensitivity = ae_min_sensitivity
	_attrs.auto_exposure_max_sensitivity = ae_max_sensitivity
	_attrs.auto_exposure_speed = ae_speed
	_attrs.auto_exposure_scale = ae_scale
	_attrs.exposure_multiplier = exposure_multiplier
	_apply()


func set_enabled(value: bool) -> void:
	if enabled == value and is_node_ready():
		return
	enabled = value
	if is_node_ready():
		_apply()
	enabled_changed.emit(enabled)


func toggle() -> void:
	set_enabled(not enabled)


## Operation 009: 0 = reduced lens/sensor pass, 1 = full.
func set_effects_quality(level: int) -> void:
	if _material:
		_material.shader = POST_SHADER if level >= 1 else POST_SHADER_LITE


## Caps how far the automatic exposure may brighten a dark scene (Operation 005: the
## basement stays dark). A negative value restores [member ae_max_sensitivity].
func set_exposure_limit(max_sensitivity: float) -> void:
	if _attrs:
		_attrs.auto_exposure_max_sensitivity = ae_max_sensitivity if max_sensitivity < 0.0 else minf(max_sensitivity, ae_max_sensitivity)


func get_target_camera() -> Camera3D:
	return _camera


func _apply() -> void:
	_rect.visible = enabled
	_bind_camera(get_viewport().get_camera_3d())
	if _camera == null:
		return
	if enabled:
		_camera.attributes = _attrs
		var mount := _camera.get_parent() as Node3D
		_q = mount.global_basis.get_rotation_quaternion() if mount else Quaternion.IDENTITY
		_w = Vector3.ZERO
	else:
		_camera.attributes = null
		_camera.transform = Transform3D.IDENTITY


func _bind_camera(cam: Camera3D) -> void:
	if cam == _camera:
		return
	if _camera != null and is_instance_valid(_camera):
		_camera.attributes = null
		_camera.transform = Transform3D.IDENTITY
	_camera = cam
	if _camera and _camera.get_parent() is Node3D:
		_last_mount_pos = (_camera.get_parent() as Node3D).global_position
		_q = (_camera.get_parent() as Node3D).global_basis.get_rotation_quaternion()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != _camera:
		_bind_camera(cam)
		_apply()
	if not enabled or _camera == null:
		return
	_t += delta
	_frame += 1
	_material.set_shader_parameter("frame_seed", float(_frame % 4096))
	_update_handheld(maxf(delta, 1e-4))


func _update_handheld(dt: float) -> void:
	var mount := _camera.get_parent() as Node3D
	if mount == null:
		return
	var target := mount.global_basis.get_rotation_quaternion()
	# critically/under-damped spring on rotation error -> inertia without wobble; long
	# frames (loading hitches) are split into small steps so the spring stays stable
	var k := pow(TAU * follow_frequency, 2.0)
	var c := 2.0 * sqrt(k) * follow_damping
	var steps := clampi(ceili(dt / (1.0 / 120.0)), 1, 60)
	var h := dt / steps
	for _i in steps:
		var err_q := target * _q.inverse()
		if err_q.w < 0.0:
			err_q = -err_q
		var angle := err_q.get_angle()
		var err := Vector3.ZERO
		if angle > 1e-6:
			err = err_q.get_axis() * angle
		_w += (err * k - _w * c) * h
		if _w.length() > 1e-7:
			_q = (Quaternion(_w.normalized(), _w.length() * h) * _q).normalized()
		# keep the lag bounded (very fast flicks)
		if angle > deg_to_rad(12.0):
			_q = _q.slerp(target, 0.5)

	# walk detection from mount motion
	var pos := mount.global_position
	var v := (pos - _last_mount_pos) / dt
	_last_mount_pos = pos
	var hspeed := Vector2(v.x, v.z).length()
	_walk_amount = lerpf(_walk_amount, clampf(hspeed / 1.2, 0.0, 1.0), 1.0 - exp(-dt * 4.0))
	_walk_phase += hspeed * dt / stride_length_m * PI

	var d := deg_to_rad(drift_degrees)
	var tr := deg_to_rad(tremor_degrees)
	var s := _t * drift_hz
	var pitch := _noise.get_noise_2d(s, 0.0) * d + _noise.get_noise_2d(_t * 7.0, 50.0) * tr
	var yaw := _noise.get_noise_2d(s, 100.0) * d * 0.8 + _noise.get_noise_2d(_t * 7.0, 150.0) * tr
	var roll := _noise.get_noise_2d(s * 0.7, 200.0) * d * 0.6
	roll += sin(_walk_phase) * deg_to_rad(walk_roll_degrees) * _walk_amount
	pitch += sin(_walk_phase * 2.0) * deg_to_rad(walk_roll_degrees * 0.4) * _walk_amount
	var bob := Vector3(0.0, -absf(sin(_walk_phase)) * walk_bob_m * _walk_amount, 0.0)

	var hand := Basis.from_euler(Vector3(pitch, yaw, roll))
	var world_basis := Basis(_q) * hand
	var local_basis := mount.global_basis.orthonormalized().inverse() * world_basis
	_camera.transform = Transform3D(local_basis.orthonormalized(), bob)
