class_name MannequinRig
extends RefCounted
## Binds the segmented mannequin model (one Node3D per rigid part, origin at its joint
## pivot) and applies poses by rotating those nodes. No skeleton and no skinning: the parts
## stay rigid, which is exactly how a jointed shop dummy moves.
##
## Fingers (Finger<i>_1/2_<S>, Thumb_1/2_<S>) are posed by one curl value per hand: pose
## keys "curl_L" / "curl_R" in degrees (default [constant DEFAULT_CURL]). Pose angles are the
## same for every variant; the pelvis drop scales with the variant's leg length.

const DEFAULT_CURL := 10.0
const FINGER_COUNT := 4

var joints: Dictionary = {}       # name -> Node3D
var fingers: Dictionary = {}      # name -> Node3D
var _rest: Dictionary = {}        # name -> Transform3D
var _pelvis_rest_y := MannequinPoses.PELVIS_HEIGHT
## Leg length of this figure relative to the base (female) figure.
var leg_scale := 1.0
var head_detached := false


## Finds every joint below `model_root`. Returns false if any is missing.
func bind(model_root: Node) -> bool:
	joints.clear()
	fingers.clear()
	_rest.clear()
	for j in MannequinPoses.JOINTS:
		var n := model_root.find_child(j, true, false) as Node3D
		if n == null:
			push_warning("MannequinRig: joint '%s' not found" % j)
			return false
		joints[j] = n
		_rest[j] = n.transform
	for s in ["_L", "_R"]:
		for i in FINGER_COUNT:
			for k in [1, 2]:
				_bind_finger("Finger%d_%d%s" % [i, k, s], model_root)
		_bind_finger("Thumb_1" + s, model_root)
		_bind_finger("Thumb_2" + s, model_root)
	_pelvis_rest_y = (_rest["Pelvis"] as Transform3D).origin.y
	leg_scale = _pelvis_rest_y / MannequinPoses.PELVIS_HEIGHT
	return true


func _bind_finger(n: String, root: Node) -> void:
	var f := root.find_child(n, true, false) as Node3D
	if f:
		fingers[n] = f
		_rest[n] = f.transform


func leg_length() -> float:
	return MannequinPoses.LEG_LENGTH * leg_scale


func apply(pose: Dictionary) -> void:
	for j in joints:
		var n: Node3D = joints[j]
		var rest: Transform3D = _rest[j]
		var e: Vector3 = MannequinPoses.joint_angles(pose, j)
		var b := rest.basis * Basis.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)), EULER_ORDER_YXZ)
		var o := rest.origin
		if j == "Pelvis":
			o.y = _pelvis_rest_y - MannequinPoses.drop(pose) * leg_scale
		n.transform = Transform3D(b, o)
	_apply_fingers(float(pose.get("curl_L", DEFAULT_CURL)), "_L", 1.0)
	_apply_fingers(float(pose.get("curl_R", DEFAULT_CURL)), "_R", -1.0)


## Curls one hand: the palm faces the body, so the fingers bend about the hand's Z axis
## (towards -X on the left hand, +X on the right).
func _apply_fingers(curl: float, s: String, side: float) -> void:
	for i in FINGER_COUNT:
		var spread := 1.0 + 0.12 * i   # little finger curls a touch more
		for k in [1, 2]:
			var n := "Finger%d_%d%s" % [i, k, s]
			if fingers.has(n):
				var ang := deg_to_rad(-side * curl * spread * (1.0 if k == 1 else 1.25))
				fingers[n].transform = Transform3D((_rest[n] as Transform3D).basis * Basis(Vector3.BACK, ang), (_rest[n] as Transform3D).origin)
	for k in [1, 2]:
		var t := "Thumb_%d%s" % [k, s]
		if fingers.has(t):
			var a := deg_to_rad(-side * curl * 0.5)
			fingers[t].transform = Transform3D((_rest[t] as Transform3D).basis * Basis(Vector3.BACK, a), (_rest[t] as Transform3D).origin)


## World-space points covering the figure, used for visibility tests: the head, torso,
## pelvis, every limb segment's far end and mid-points of the long bones.
func sample_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	if joints.is_empty():
		return pts
	var head: Node3D = joints["Head"]
	var hs := leg_scale
	if not head_detached:
		pts.append(head.global_transform * Vector3(0, 0.12 * hs, 0))
		pts.append(head.global_transform * Vector3(0, 0.07 * hs, 0.07 * hs))
	var torso: Node3D = joints["Torso"]
	pts.append(torso.global_transform * Vector3(0, 0.3 * hs, 0.02))
	pts.append(torso.global_transform * Vector3(0, 0.08 * hs, 0.04))
	for side in ["_L", "_R"]:
		var ua: Node3D = joints["UpperArm" + side]
		pts.append(ua.global_position)
		pts.append((joints["Forearm" + side] as Node3D).global_position)
		pts.append((joints["Hand" + side] as Node3D).global_transform * Vector3(0, -0.12 * hs, 0))
		var th: Node3D = joints["Thigh" + side]
		pts.append(th.global_transform * Vector3(0, -0.2 * hs, 0))
		pts.append((joints["Shin" + side] as Node3D).global_position)
		pts.append((joints["Shin" + side] as Node3D).global_transform * Vector3(0, -0.22 * hs, 0))
		pts.append((joints["Foot" + side] as Node3D).global_transform * Vector3(0, -0.04 * hs, 0.08 * hs))
	return pts
