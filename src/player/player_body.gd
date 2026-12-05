class_name PlayerBody
extends Node3D
## The player's own body (MPFB model, assets/models/player_body/player_body.glb), driven
## procedurally from the first-person controller:
## - feet are planted on the floor and step (two-bone IK) as the body walks or turns, and
##   each footfall sounds where that foot lands;
## - the torso, neck and head follow the view (twist and bend), arms hang and swing;
## - hands reach for things through [HandReach] (two-bone IK with finger grips).
## The head, hair and eyes render on [constant HEAD_LAYER]: the first-person camera skips
## that layer (no clipping through the face) while mirrors and shadows still show it.
## All poses are computed from the rest skeleton every frame; nothing is baked.

signal foot_planted(left: bool, at: Vector3)

const MODEL := preload("res://assets/models/player_body/player_body.glb")
const SKIN_SHADER := preload("res://src/player/player_skin.gdshader")
const HEAD_LAYER := 1 << 10
const BODY_LAYER := 1
const HEAD_MESHES := ["Head", "ponytail01", "high-poly", "eyebrow010", "eyelashes02"]
## Model forward is +Z; the eyes are this far in front of the skeleton's root axis.
const EYE_FORWARD := 0.126
## Lift of the model so the boot soles meet the floor.
const SOLE_LIFT := 0.019

@export var player_path: NodePath = ^".."
## How far the body sits behind the camera so that the eyes are where the camera is.
@export var eye_forward := EYE_FORWARD
@export var step_height := 0.075
@export var step_time := 0.36
@export var foot_spacing := 0.105
## How far the body moves back (m) when looking straight down.
@export var down_shift := 0.19

var player: FirstPersonPlayer
var model: Node3D
var skeleton: Skeleton3D
var hands: HandReach
var bone := {}               # name -> index
var rest_local := {}         # index -> Quaternion
var rest_global := {}        # index -> Transform3D (skeleton space)
## extra local rotations accumulated during one pose pass: index -> Quaternion
var _extra := {}
var body_yaw := 0.0
## Lowered pelvis (m) and forward lean (rad) requested by reaching, blended in.
var crouch := 0.0
var lean := 0.0

var _feet := [_Foot.new(true), _Foot.new(false)]
var _last_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _next_foot := 0
var _rng := RandomNumberGenerator.new()
var _rustle_cd := 0.0
var _turn_rate := 0.0


class _Foot:
	var left := true
	var planted := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 1.0             # 0..1 while stepping, 1 = planted
	var yaw := 0.0
	var from_yaw := 0.0
	var to_yaw := 0.0

	func _init(is_left: bool) -> void:
		left = is_left

	func stepping() -> bool:
		return t < 1.0


func _ready() -> void:
	_rng.randomize()
	player = get_node_or_null(player_path) as FirstPersonPlayer
	model = MODEL.instantiate()
	model.name = "Model"
	model.rotation.y = PI
	model.position.y = SOLE_LIFT
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in skeleton.get_bone_count():
		bone[skeleton.get_bone_name(i)] = i
		rest_local[i] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		rest_global[i] = skeleton.get_bone_global_rest(i)
	setup_materials(model)
	hands = HandReach.new()
	hands.name = "HandReach"
	hands.body = self
	add_child(hands)
	var breathing := PlayerBreathing.new()
	breathing.name = "Breathing"
	breathing.body = self
	add_child(breathing)
	if player:
		body_yaw = player.get_yaw()
		player.external_footsteps = true
		# (the player's @onready camera is not set yet: children are ready first)
		var cam := player.get_node_or_null("Head/Mount/Camera3D") as Camera3D
		if cam:
			cam.cull_mask &= ~HEAD_LAYER
		global_position = player.global_position
	_last_pos = global_position
	for f in _feet:
		f.planted = _home(f, Vector3.ZERO)
		f.yaw = body_yaw
	# pose after the player has moved this frame
	process_priority = 10


## Skin shader, hair, eyes and cloth materials of the MPFB model; head meshes on
## [constant HEAD_LAYER]. Also used by the cabin's posed body.
static func setup_materials(model: Node3D) -> void:
	var noise := NoiseTexture2D.new()
	noise.width = 512
	noise.height = 512
	noise.seamless = true
	noise.as_normal_map = true
	noise.bump_strength = 6.0
	var fn := FastNoiseLite.new()
	fn.frequency = 0.06
	fn.fractal_octaves = 3
	noise.noise = fn
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var src := m.get_active_material(0) as BaseMaterial3D
		var is_head := HEAD_MESHES.has(String(m.name))
		m.layers = HEAD_LAYER if is_head else BODY_LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if src == null:
			continue
		if src.resource_name == "player_skin":
			var sm := ShaderMaterial.new()
			sm.shader = SKIN_SHADER
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("pore_noise", noise)
			m.material_override = sm
			continue
		var mat := src.duplicate() as BaseMaterial3D
		var name := String(src.resource_name)
		if name.contains("ponytail") or name.contains("eyebrow") or name.contains("eyelash"):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
			mat.alpha_hash_scale = 1.0
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.62
		elif name.contains("high-poly"):
			# the cornea is the texture's transparent part: cut it away to see the iris
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
			mat.roughness = 0.12
			mat.metallic_specular = 0.6
		else:
			# cloth and leather: matte, a little fuzzy at grazing angles
			mat.roughness = 0.93 if not name.contains("boots") else 0.55
			mat.metallic_specular = 0.25
			mat.rim_enabled = not name.contains("boots")
			mat.rim = 0.25
			mat.rim_tint = 0.6
		m.material_override = mat


func _process(delta: float) -> void:
	if player == null or skeleton == null:
		return
	delta = maxf(delta, 0.0001)
	var cam_yaw := player.get_yaw()
	var pitch := player.get_pitch()
	# body position: under the player, set back so the eyes sit at the camera
	var pos := player.global_position
	_vel = _vel.lerp((pos - _last_pos) / delta, 1.0 - exp(-delta * 10.0))
	_last_pos = pos
	var speed := Vector2(_vel.x, _vel.z).length()
	# the body turns with the view when walking, or when the head is turned too far
	var diff := wrapf(cam_yaw - body_yaw, -PI, PI)
	var follow := 6.0 if speed > 0.2 else (2.5 if absf(diff) > deg_to_rad(55.0) else 0.0)
	if follow > 0.0:
		var prev := body_yaw
		body_yaw = lerp_angle(body_yaw, cam_yaw, 1.0 - exp(-delta * follow))
		_turn_rate = absf(wrapf(body_yaw - prev, -PI, PI)) / delta
	else:
		_turn_rate = 0.0
	diff = wrapf(cam_yaw - body_yaw, -PI, PI)
	# Looking steeply down, the narrow camera view would end up over the collar (the head
	# is not drawn in first person): move the body back so the view passes in front of
	# the collar and falls on the belly, hips, legs and feet.
	var steep := clampf((-pitch - 0.75) / 0.68, 0.0, 1.0)
	var back := Basis(Vector3.UP, body_yaw) * Vector3(0, 0, eye_forward + smoothstep(0.0, 1.0, steep) * down_shift)
	global_position = pos + back
	global_rotation = Vector3(0, body_yaw, 0)

	_extra.clear()
	_pose_torso(diff, pitch)
	_pose_arms(speed)
	_pose_fingers()
	_apply_extra()
	_pose_pelvis(speed)
	_update_feet(delta, speed)
	_solve_legs()
	hands.solve(delta)
	_rustle(delta, speed)


# ---------------------------------------------------------------- torso and arms

func _pose_torso(yaw_diff: float, pitch: float) -> void:
	var down := maxf(-pitch, 0.0)
	var up := maxf(pitch, 0.0)
	var bend := down * 0.05 - up * 0.05 + lean
	var twist := clampf(yaw_diff, -1.3, 1.3)
	for s in ["spine_01", "spine_02", "spine_03"]:
		_rot(s, Vector3.RIGHT, bend + (lean * 0.25 if s == "spine_01" else 0.0))
		_rot(s, Vector3.UP, twist * 0.12)
	_rot("neck_01", Vector3.RIGHT, -pitch * 0.35 - lean * 0.6)
	_rot("neck_01", Vector3.UP, twist * 0.3)
	_rot("head", Vector3.RIGHT, -pitch * 0.4 - lean * 0.6)
	_rot("head", Vector3.UP, twist * 0.34)


func _pose_arms(speed: float) -> void:
	# relaxed arms at the sides; they swing against the legs when walking
	var swing := 0.0
	if _feet.size() == 2:
		var fwd := Basis(Vector3.UP, body_yaw) * Vector3.FORWARD
		var dl := (_foot_pos(_feet[0]) - global_position).dot(fwd)
		var dr := (_foot_pos(_feet[1]) - global_position).dot(fwd)
		swing = clampf((dl - dr) * 1.1, -0.45, 0.45) * clampf(speed / 1.2, 0.0, 1.0)
	for side in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		# rest A-pose (arms ~43 degrees out, elbows bent ~40 degrees forward) to hanging
		_rot("upperarm_" + side, Vector3.BACK, -s * deg_to_rad(37.0))
		_rot("upperarm_" + side, Vector3.RIGHT, s * swing * -0.6 + deg_to_rad(-3.0))
		_rot("lowerarm_" + side, Vector3.RIGHT, deg_to_rad(28.0) + maxf(s * swing, 0.0) * -0.35)
		_rot("hand_" + side, Vector3.UP, s * deg_to_rad(-8.0))


func _pose_fingers() -> void:
	for side in ["l", "r"]:
		var grip: Dictionary = hands.finger_pose(side)
		for finger in ["index", "middle", "ring", "pinky", "thumb"]:
			var curl: Array = grip.get(finger, HandReach.RELAXED[finger])
			for k in 3:
				var n := "%s_0%d_%s" % [finger, k + 1, side]
				if bone.has(n):
					_curl(n, side, float(curl[k]))


func _pose_pelvis(speed: float) -> void:
	var i: int = bone["pelvis"]
	var bob := 0.0
	for f in _feet:
		if f.stepping():
			bob = maxf(bob, sin(f.t * PI) * 0.012 * clampf(speed, 0.0, 1.0))
	var p: Vector3 = (rest_global[i] as Transform3D).origin + Vector3(0, -crouch - 0.012 * clampf(speed, 0.0, 1.0) + bob, -crouch * 0.25)
	# into the parent bone's frame
	var parent := skeleton.get_bone_parent(i)
	if parent >= 0:
		p = (rest_global[parent] as Transform3D).affine_inverse() * p
	skeleton.set_bone_pose_position(i, p)


## Accumulates a rotation of [param bone_name] about a skeleton-space [param axis] (at
## rest; model space: +X left, +Y up, +Z forward).
func _rot(bone_name: String, axis: Vector3, angle: float) -> void:
	if not bone.has(bone_name) or absf(angle) < 0.00001:
		return
	var i: int = bone[bone_name]
	var local_axis: Vector3 = (rest_global[i].basis.inverse() * axis).normalized()
	_extra[i] = (_extra.get(i, Quaternion.IDENTITY) as Quaternion) * Quaternion(local_axis, angle)


func _curl(bone_name: String, side: String, angle: float) -> void:
	var i: int = bone[bone_name]
	var axis: Vector3 = hands.curl_axis(i, side)
	_extra[i] = (_extra.get(i, Quaternion.IDENTITY) as Quaternion) * Quaternion(axis, angle)


func _apply_extra() -> void:
	for i in skeleton.get_bone_count():
		var q: Quaternion = rest_local[i]
		if _extra.has(i):
			q = q * (_extra[i] as Quaternion)
		skeleton.set_bone_pose_rotation(i, q)
		if i != bone.get("pelvis", -1):
			skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)


# ---------------------------------------------------------------- feet and legs

func _home(f: _Foot, lead: Vector3) -> Vector3:
	var side := foot_spacing if f.left else -foot_spacing
	# model space: +X is the body's left; the body node is rotated by body_yaw only
	var p := global_transform * Vector3(-side, 0, 0) + lead
	p.y = player.global_position.y
	return p


func _foot_pos(f: _Foot) -> Vector3:
	if not f.stepping():
		return f.planted
	var p: Vector3 = f.from.lerp(f.to, smoothstep(0.0, 1.0, f.t))
	p.y += sin(f.t * PI) * step_height
	return p


func _update_feet(delta: float, speed: float) -> void:
	var lead := Vector3(_vel.x, 0, _vel.z) * (step_time * 0.75)
	for f in _feet:
		if f.stepping():
			f.t = minf(f.t + delta / step_time, 1.0)
			f.yaw = lerp_angle(f.from_yaw, f.to_yaw, smoothstep(0.0, 1.0, f.t))
			if not f.stepping():
				f.planted = f.to
				foot_planted.emit(f.left, f.to)
				if player:
					player.play_footstep(f.to)
	# far off (teleport, scripted move): snap
	for f in _feet:
		if f.planted.distance_to(_home(f, Vector3.ZERO)) > 1.2:
			f.planted = _home(f, Vector3.ZERO)
			f.t = 1.0
			f.yaw = body_yaw
	if _feet[0].stepping() or _feet[1].stepping():
		return
	var moving := speed > 0.15
	var threshold := 0.16 if moving else 0.09
	var yaw_threshold := deg_to_rad(35.0)
	# alternate feet when walking; otherwise the one furthest from home
	var order := [_feet[_next_foot], _feet[1 - _next_foot]]
	if not moving:
		order.sort_custom(func(a, b): return _error(a) > _error(b))
	for f in order:
		var err := _error(f)
		var yaw_err := absf(wrapf(body_yaw - f.yaw, -PI, PI))
		if err > threshold or yaw_err > yaw_threshold:
			f.from = f.planted
			f.to = _home(f, lead)
			f.from_yaw = f.yaw
			f.to_yaw = body_yaw
			f.t = 0.0
			_next_foot = 1 if f.left else 0
			break


func _error(f: _Foot) -> float:
	return Vector2(f.planted.x - _home(f, Vector3.ZERO).x, f.planted.z - _home(f, Vector3.ZERO).z).length()


func _solve_legs() -> void:
	var to_skel := skeleton.global_transform.affine_inverse()
	for f in _feet:
		var side := "l" if f.left else "r"
		var a: int = bone["thigh_" + side]
		var b: int = bone["calf_" + side]
		var c: int = bone["foot_" + side]
		var ankle_h: float = rest_global[c].origin.y
		var target := _foot_pos(f) + Vector3(0, ankle_h + SOLE_LIFT, 0)
		var t := to_skel * target
		# knee points forward (and a touch outward)
		var knee_dir := Vector3(0.08 if f.left else -0.08, 0, 1).normalized()
		var pole := skeleton.get_bone_global_pose(a).origin + knee_dir + Vector3(0, -0.4, 0)
		# foot: rest orientation turned by its own yaw relative to the body
		var rel := wrapf(f.yaw - body_yaw, -PI, PI)
		var tilt := sin(f.t * PI) * 0.25 if f.stepping() else 0.0
		var foot_basis: Basis = Basis(Vector3.UP, rel) * Basis(Vector3.RIGHT, tilt) * rest_global[c].basis
		HandReach.two_bone(skeleton, a, b, c, t, pole, foot_basis, 1.0)


# ---------------------------------------------------------------- sounds of the body

func _rustle(delta: float, speed: float) -> void:
	_rustle_cd -= delta
	if _rustle_cd > 0.0:
		return
	if _turn_rate > 2.2 or (speed > 0.3 and _rng.randf() < delta * 0.08):
		rustle()


## A short clothing rustle from the body (reaching, turning sharply, now and then walking).
func rustle(gain_db := 0.0) -> void:
	if _rustle_cd > 0.0:
		return
	_rustle_cd = _rng.randf_range(1.2, 2.5)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("player_cloth_rustle", global_position + Vector3(0, 1.15, 0), {"gain_db": gain_db})


## World position of a bone (e.g. "hand_r").
func bone_position(bone_name: String) -> Vector3:
	if not bone.has(bone_name):
		return global_position
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone[bone_name]).origin


## Shoulder of a side ("l"/"r") in world space.
func shoulder(side: String) -> Vector3:
	return bone_position("upperarm_" + side)
