class_name ReplayClaire
extends Node3D
## Operation 006: Claire as the projector's film shows her: a separate copy of the player's
## MPFB body, animated by the uploaded Mixamo walk and idle clips ([MixamoRetarget]) and
## moved, turned and paced by the recording ([MovementRecorder]). Her head follows where
## she looked. It lives only on [constant ProjectorRoom.REPLAY_LAYER] (seen by the film's
## camera alone) and has no collision, no interaction and no triggers.

const MODEL := preload("res://assets/models/player_body/player_body.glb")
const WALK := preload("res://assets/animations/Female_Walking.fbx")
const IDLE := preload("res://assets/animations/Female_Idle.fbx")

var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
## The walk clip's speed on Claire (m/s at 1x).
var walk_clip_speed := 1.35
var _head := -1
var _neck := -1
var _walking := false
var _ok := false


func _ready() -> void:
	model = MODEL.instantiate() as Node3D
	model.name = "Model"
	model.rotation.y = PI
	add_child(model)
	PlayerBody.setup_materials(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head = skeleton.find_bone("head")
	_neck = skeleton.find_bone("neck_01")
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var prefix := String(model.get_path_to(skeleton))
	var lib := AnimationLibrary.new()
	var walk := MixamoRetarget.bake(WALK, skeleton, prefix)
	var idle := MixamoRetarget.bake(IDLE, skeleton, prefix)
	if walk:
		lib.add_animation(&"walk", walk)
		var v := MixamoRetarget.clip_speed(WALK, skeleton)
		if v > 0.1:
			walk_clip_speed = v
	if idle:
		lib.add_animation(&"idle", idle)
	anim.add_animation_library(&"", lib)
	_ok = walk != null and idle != null
	if _ok:
		anim.play(&"idle")
		anim.advance(0.0)


## Puts every mesh on [param layers] (visual layers).
func set_layers(layers: int) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = layers
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One frame of the film: where she is, which way her body faces ([param body_yaw]), how
## fast she walks, and where she looks ([param look_yaw], [param look_pitch], radians).
func show_frame(pos: Vector3, body_yaw: float, speed: float, look_yaw: float, look_pitch: float, delta: float) -> void:
	global_position = pos
	rotation = Vector3(0, body_yaw, 0)
	if not _ok:
		return
	var walking := speed > 0.18
	if walking != _walking:
		_walking = walking
		anim.play(&"walk" if walking else &"idle", 0.35)
	anim.speed_scale = clampf(speed / walk_clip_speed, 0.4, 1.4) if walking else 1.0
	anim.advance(delta)
	# the head turns and nods towards where she looked
	var turn := clampf(wrapf(look_yaw - body_yaw, -PI, PI), -1.2, 1.2)
	_add_rot(_neck, Vector3.UP, turn * 0.45)
	_add_rot(_head, Vector3.UP, turn * 0.5)
	_add_rot(_neck, Vector3.RIGHT, -look_pitch * 0.4)
	_add_rot(_head, Vector3.RIGHT, -look_pitch * 0.45)


## Restarts the clips (the film loops).
func rewind() -> void:
	_walking = false
	if _ok:
		anim.play(&"idle")
		anim.seek(0.0, true)


func _add_rot(bone: int, model_axis: Vector3, angle: float) -> void:
	if bone < 0 or absf(angle) < 0.0001:
		return
	var g := skeleton.get_bone_global_pose(bone)
	var axis := (g.basis.inverse() * model_axis).normalized()
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion(axis, angle))
