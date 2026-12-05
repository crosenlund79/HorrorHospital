class_name CabinBody
extends Node3D
## The writer's own body in the cabin cinematic (the MPFB model of the player): seated at
## the desk, bent over it. [member lift] blends from slumped over the desk (0, head down)
## to sitting up, still leaning on the desk (1). The hands rest where [member hand_l] and
## [member hand_r] say (world positions, palms down; two-bone IK), never on the typewriter.
## The head is on [constant PlayerBody.HEAD_LAYER], which the cinematic camera does not draw.

@export var lift := 0.0
var hand_l := Vector3.ZERO
var hand_r := Vector3.ZERO

var model: Node3D
var skeleton: Skeleton3D
var bone := {}
var rest_local := {}
var rest_global := {}


func _ready() -> void:
	model = PlayerBody.MODEL.instantiate()
	model.rotation.y = PI
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in skeleton.get_bone_count():
		bone[skeleton.get_bone_name(i)] = i
		rest_local[i] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		rest_global[i] = skeleton.get_bone_global_rest(i)
	PlayerBody.setup_materials(model)


func _process(_delta: float) -> void:
	if skeleton == null:
		return
	var extra := {}
	var down := 1.0 - lift
	# seated: thighs forward, shins down, feet flat
	for s in ["l", "r"]:
		_rot(extra, "thigh_" + s, Vector3.RIGHT, deg_to_rad(-88.0))
		_rot(extra, "thigh_" + s, Vector3.UP, deg_to_rad(6.0 if s == "l" else -6.0))
		_rot(extra, "calf_" + s, Vector3.RIGHT, deg_to_rad(84.0))
	# bent over the desk: most of it in the lower back, the rest in the chest and neck
	var bend := lerpf(deg_to_rad(64.0), deg_to_rad(28.0), lift)
	_rot(extra, "spine_01", Vector3.RIGHT, bend * 0.45)
	_rot(extra, "spine_02", Vector3.RIGHT, bend * 0.3)
	_rot(extra, "spine_03", Vector3.RIGHT, bend * 0.25)
	# the head lies on its left cheek when slumped
	_rot(extra, "neck_01", Vector3.RIGHT, deg_to_rad(10.0) * down + deg_to_rad(18.0) * lift)
	_rot(extra, "neck_01", Vector3.BACK, deg_to_rad(-50.0) * down)
	_rot(extra, "head", Vector3.BACK, deg_to_rad(-30.0) * down)
	for i in skeleton.get_bone_count():
		var q: Quaternion = rest_local[i]
		if extra.has(i):
			q = q * (extra[i] as Quaternion)
		skeleton.set_bone_pose_rotation(i, q)
		skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)
	# seated pelvis (lowered onto the chair, a little back)
	var pi_: int = bone["pelvis"]
	var p: Vector3 = (rest_global[pi_] as Transform3D).origin + Vector3(0, -0.4, -0.06)
	var parent := skeleton.get_bone_parent(pi_)
	if parent >= 0:
		p = (rest_global[parent] as Transform3D).affine_inverse() * p
	skeleton.set_bone_pose_position(pi_, p)
	_arm("l", hand_l)
	_arm("r", hand_r)


func _rot(extra: Dictionary, bone_name: String, axis: Vector3, angle: float) -> void:
	if not bone.has(bone_name):
		return
	var i: int = bone[bone_name]
	var local_axis: Vector3 = (rest_global[i].basis.inverse() * axis).normalized()
	extra[i] = (extra.get(i, Quaternion.IDENTITY) as Quaternion) * Quaternion(local_axis, angle)


## Forearm on the desk, hand flat at [param target] (world), elbow out and down.
func _arm(side: String, target: Vector3) -> void:
	if target == Vector3.ZERO:
		return
	var a: int = bone["upperarm_" + side]
	var b: int = bone["lowerarm_" + side]
	var c: int = bone["hand_" + side]
	var to_skel := skeleton.global_transform.affine_inverse()
	var t := to_skel * target
	var s := 1.0 if side == "l" else -1.0
	var shoulder := skeleton.get_bone_global_pose(a).origin
	var pole := shoulder + Vector3(s * 0.5, -0.45, -0.1)
	# palm down, fingers pointing along the forearm (from the elbow to the hand)
	var rest_c: Transform3D = rest_global[c]
	var rest_dir: Vector3 = (rest_c.origin - (rest_global[b] as Transform3D).origin).normalized()
	var flat := Vector3(t.x - shoulder.x, 0.0, t.z - shoulder.z).normalized()
	var dir := (flat + Vector3(0, -0.12, 0)).normalized()
	var q := Quaternion(rest_dir, dir)
	# the rest palm faces down and slightly inward; roll it flat
	var hb := Basis(q) * rest_c.basis
	hb = Basis(dir, deg_to_rad(60.0) if side == "l" else deg_to_rad(15.0)) * hb
	HandReach.two_bone(skeleton, a, b, c, t + Vector3(0, 0.03, 0), pole, hb, 1.0)
	# fingers relaxed, slightly curled on the wood
	for f in ["index", "middle", "ring", "pinky"]:
		for k in 3:
			var n := "%s_0%d_%s" % [f, k + 1, side]
			if bone.has(n):
				var i: int = bone[n]
				var g := skeleton.get_bone_global_pose(i)
				var axis := g.basis.x.normalized()
				g.basis = Basis(axis, -s * deg_to_rad(12.0 + k * 6.0)) * g.basis
				skeleton.set_bone_global_pose(i, g)
