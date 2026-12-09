class_name PlayerBody
extends Node3D
## The player's own body (MPFB model, assets/models/player_body/player_body.glb), driven
## procedurally from the first-person controller:
## - feet are planted on the floor and step (two-bone IK) as the body walks or turns, and
##   each footfall sounds where that foot lands;
## - the torso, neck and head follow the view (twist and bend), arms hang and swing;
## - fingers rest relaxed (curl axes from [LimbIK]).
## Operation 014: the first-person camera draws none of it (neither [constant HEAD_LAYER]
## nor [constant BODY_LAYER]): the body exists for mirrors and shadows only. Hands seen in
## first person are fixed partial hands ([constant FIXED_HANDS]: the lighter, the camera).
## All poses are computed from the rest skeleton every frame; nothing is baked.

signal foot_planted(left: bool, at: Vector3)

const MODEL := preload("res://assets/models/player_body/player_body.glb")
const SKIN_SHADER := preload("res://src/player/player_skin.gdshader")
const HEAD_LAYER := 1 << 10
## Operation 006: the body has its own visual layer, so the lighter's flame light (a few
## centimetres from the sleeve) can skip it and a softer fill of its own lights it instead.
const BODY_LAYER := 1 << 12
## Operation 014: fixed, posed partial hands (no arm, no IK) for first-person views:
## HandGrip_L, HandRest_L, HandRest_R (+ Cuff_<name>); built by tools/blender/build_fixed_hands.py.
const FIXED_HANDS := preload("res://assets/models/fixed_hands.glb")
const HEAD_MESHES := ["Head", "long01", "ponytail01", "high-poly", "eyebrow010", "eyelashes02"]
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
@export var down_shift := 0.25

var player: FirstPersonPlayer
var model: Node3D
var skeleton: Skeleton3D
var _ik: LimbIK
var bone := {}               # name -> index
var rest_local := {}         # index -> Quaternion
var rest_global := {}        # index -> Transform3D (skeleton space)
## extra local rotations accumulated during one pose pass: index -> Quaternion
var _extra := {}
var body_yaw := 0.0

var _feet := [_Foot.new(true), _Foot.new(false)]
var _last_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _next_foot := 0
var _rng := RandomNumberGenerator.new()
var _rustle_cd := 0.0
var _turn_rate := 0.0
var _was_walking := false
var _turning := false
var _lighter: Lighter
var _camera_item: AntiqueCamera
var _hand_hidden := false


class _Foot:
	var left := true
	var planted := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 1.0             # 0..1 while stepping, 1 = planted
	var yaw := 0.0
	var from_yaw := 0.0
	var to_yaw := 0.0
	## Whether this step sounds when it lands (a walking stride, not a shuffle).
	var audible := false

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
	_ik = LimbIK.new(skeleton, rest_global, bone)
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
			cam.cull_mask &= ~(HEAD_LAYER | BODY_LAYER)
		global_position = player.global_position
	_last_pos = global_position
	for f in _feet:
		f.planted = _home(f, Vector3.ZERO)
		f.yaw = body_yaw
	# pose after the player has moved this frame
	process_priority = 10


## A fixed partial hand ([param which]: "HandGrip_L", "HandRest_L", "HandRest_R") with
## its cuff, as a new node (wrist at the origin, fingers -Z, palm -Y), on [param layer].
static func fixed_hand(which: String, layer: int) -> Node3D:
	var src := FIXED_HANDS.instantiate()
	var out := Node3D.new()
	out.name = which
	for part in [which, "Cuff_" + which]:
		var mi := src.find_child(part, true, false) as MeshInstance3D
		if mi == null:
			continue
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = Transform3D.IDENTITY
		mi.layers = layer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		out.add_child(mi)
	src.free()
	return out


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
		if name.contains("ponytail") or name.contains("long01") or name.contains("eyebrow") or name.contains("eyelash"):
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
	# standing: the feet turn once the head is turned well past the shoulders, and keep
	# turning until the body faces the view again (hysteresis), so a shoulder never
	# swings into a sideways or downward view
	if speed > 0.2 or absf(diff) < deg_to_rad(6.0):
		_turning = false
	elif absf(diff) > deg_to_rad(38.0):
		_turning = true
	var follow := 6.0 if speed > 0.2 else (3.4 if _turning else 0.0)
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
	_arm_to_lighter()
	_arm_to_camera()
	_rustle(delta, speed)


## While the lighter is raised, the body's right arm reaches up to the lighter hand (two-
## bone IK to its wrist) and the body's own right hand folds away, so there is one right
## hand, joined to a sleeve, in the view and in mirrors.
func _arm_to_lighter() -> void:
	if _lighter == null:
		for n in player.find_children("*", "Lighter", true, false):
			_lighter = n as Lighter
		if _lighter == null:
			return
	var k := _lighter.raise_amount()
	var hand: int = bone.get("hand_r", -1)
	if hand < 0:
		return
	var hide := k > 0.6
	if hide != _hand_hidden or hide:
		_hand_hidden = hide
		skeleton.set_bone_pose_scale(hand, Vector3.ONE * (0.02 if hide else 1.0))
	if k <= 0.001:
		return
	var to_skel := skeleton.global_transform.affine_inverse()
	var a: int = bone["upperarm_r"]
	var b: int = bone["lowerarm_r"]
	var natural := skeleton.get_bone_global_pose(hand).origin
	var wrist := to_skel * _lighter.wrist_position()
	var target := natural.lerp(wrist, smoothstep(0.0, 1.0, k))
	# elbow down and out to the right (model +X is the body's left)
	var pole := skeleton.get_bone_global_pose(a).origin + Vector3(-0.35, -0.5, -0.05)
	LimbIK.two_bone(skeleton, a, b, hand, target, pole, skeleton.get_bone_global_pose(hand).basis)


## Operation 006: the left hand holds the antique camera while it is out; once it is raised
## to the eye the arm lets go of the IK (the finder fills the view by then).
func _arm_to_camera() -> void:
	if _camera_item == null:
		for n in player.find_children("*", "AntiqueCamera", true, false):
			_camera_item = n as AntiqueCamera
		if _camera_item == null:
			return
	var k := _camera_item.raise_amount() * (1.0 - smoothstep(0.45, 0.8, _camera_item.view_amount()))
	if k <= 0.001:
		return
	var a: int = bone.get("upperarm_l", -1)
	var b: int = bone.get("lowerarm_l", -1)
	var hand: int = bone.get("hand_l", -1)
	if a < 0 or b < 0 or hand < 0:
		return
	var to_skel := skeleton.global_transform.affine_inverse()
	var natural := skeleton.get_bone_global_pose(hand).origin
	var target := natural.lerp(to_skel * _camera_item.grip_position(), smoothstep(0.0, 1.0, k))
	# elbow down and out to the left (model +X is the body's left)
	var pole := skeleton.get_bone_global_pose(a).origin + Vector3(0.35, -0.5, -0.05)
	LimbIK.two_bone(skeleton, a, b, hand, target, pole, skeleton.get_bone_global_pose(hand).basis)


# ---------------------------------------------------------------- torso and arms

func _pose_torso(yaw_diff: float, pitch: float) -> void:
	var down := maxf(-pitch, 0.0)
	var up := maxf(pitch, 0.0)
	var bend := down * 0.05 - up * 0.05
	var twist := clampf(yaw_diff, -1.3, 1.3)
	for s in ["spine_01", "spine_02", "spine_03"]:
		_rot(s, Vector3.RIGHT, bend)
		_rot(s, Vector3.UP, twist * 0.12)
	_rot("neck_01", Vector3.RIGHT, -pitch * 0.35)
	_rot("neck_01", Vector3.UP, twist * 0.3)
	_rot("head", Vector3.RIGHT, -pitch * 0.4)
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
		for finger in ["index", "middle", "ring", "pinky", "thumb"]:
			var curl: Array = LimbIK.RELAXED[finger]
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
	var p: Vector3 = (rest_global[i] as Transform3D).origin + Vector3(0, -0.012 * clampf(speed, 0.0, 1.0) + bob, 0)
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
	var axis: Vector3 = _ik.curl_axis(i, side)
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
	# Footsteps follow the player's real movement (A2): the stepping decision uses the
	# controller's actual speed, not the smoothed body velocity, so no steps start after
	# she has stopped; a step in flight when she stops lands at once and softly; feet
	# shuffling back under the body when standing make no sound.
	# Feet stay on the floor the player stands on, also when that floor moves (A3: in the
	# elevator the planted feet used to stay behind at the old height, stretching the legs).
	var floor_y := player.global_position.y if player else global_position.y
	for f in _feet:
		f.planted.y = floor_y
		f.from.y = floor_y
		f.to.y = floor_y
	var real := player.ground_speed() if player else speed
	var walking := real > 0.3 or (player != null and player.wants_to_move() and real > 0.12)
	if _was_walking and not walking:
		_on_stopped()
	_was_walking = walking
	var lead := Vector3(_vel.x, 0, _vel.z) * (step_time * 0.75) if walking else Vector3.ZERO
	for f in _feet:
		if f.stepping():
			var rate := 1.0 if walking or not f.audible else 3.0
			f.t = minf(f.t + delta * rate / step_time, 1.0)
			f.yaw = lerp_angle(f.from_yaw, f.to_yaw, smoothstep(0.0, 1.0, f.t))
			if not f.stepping():
				f.planted = f.to
				foot_planted.emit(f.left, f.to)
				if player and f.audible:
					player.play_footstep(f.to, 0.0 if walking else -9.0)
				f.audible = false
	# far off (teleport, scripted move): snap
	for f in _feet:
		if f.planted.distance_to(_home(f, Vector3.ZERO)) > 1.2:
			f.planted = _home(f, Vector3.ZERO)
			f.t = 1.0
			f.yaw = body_yaw
	if _feet[0].stepping() or _feet[1].stepping():
		return
	var moving := walking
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
			f.audible = moving
			_next_foot = 1 if f.left else 0
			break


## Movement has stopped: the tail of a step still ringing is faded out quickly, so no
## footstep lingers after the player stands still.
func _on_stopped() -> void:
	if player and player.footsteps:
		player.footsteps.fade_out_current(0.09)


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
		LimbIK.two_bone(skeleton, a, b, c, t, pole, foot_basis)


# ---------------------------------------------------------------- sounds of the body

func _rustle(delta: float, speed: float) -> void:
	_rustle_cd -= delta
	if _rustle_cd > 0.0:
		return
	if _turn_rate > 2.2 or (speed > 0.3 and _rng.randf() < delta * 0.08):
		rustle()


## A short clothing rustle from the body (turning sharply, now and then walking).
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
