class_name MannequinRig
extends RefCounted
## Binds the segmented mannequin model (one Node3D per rigid part, origin at its joint
## pivot) and applies poses by rotating those nodes. No skeleton and no skinning: the parts
## stay rigid, which is exactly how a jointed shop dummy moves.

var joints: Dictionary = {}       # name -> Node3D
var _rest: Dictionary = {}        # name -> Transform3D
var _pelvis_rest_y := MannequinPoses.PELVIS_HEIGHT


## Finds every joint below `model_root`. Returns false if any is missing.
func bind(model_root: Node) -> bool:
	joints.clear()
	_rest.clear()
	for j in MannequinPoses.JOINTS:
		var n := model_root.find_child(j, true, false) as Node3D
		if n == null:
			push_warning("MannequinRig: joint '%s' not found" % j)
			return false
		joints[j] = n
		_rest[j] = n.transform
	_pelvis_rest_y = (_rest["Pelvis"] as Transform3D).origin.y
	return true


func apply(pose: Dictionary) -> void:
	for j in joints:
		var n: Node3D = joints[j]
		var rest: Transform3D = _rest[j]
		var e: Vector3 = MannequinPoses.joint_angles(pose, j)
		var b := rest.basis * Basis.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)), EULER_ORDER_YXZ)
		var o := rest.origin
		if j == "Pelvis":
			o.y = _pelvis_rest_y - MannequinPoses.drop(pose)
		n.transform = Transform3D(b, o)


## World-space points covering the figure, used for visibility tests: the head, torso,
## pelvis, every limb segment's far end and mid-points of the long bones.
func sample_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	if joints.is_empty():
		return pts
	var head: Node3D = joints["Head"]
	pts.append(head.global_transform * Vector3(0, 0.12, 0))
	pts.append(head.global_transform * Vector3(0, 0.07, 0.07))
	var torso: Node3D = joints["Torso"]
	pts.append(torso.global_transform * Vector3(0, 0.3, 0.02))
	pts.append(torso.global_transform * Vector3(0, 0.08, 0.04))
	for side in ["_L", "_R"]:
		var ua: Node3D = joints["UpperArm" + side]
		pts.append(ua.global_position)
		pts.append((joints["Forearm" + side] as Node3D).global_position)
		pts.append((joints["Hand" + side] as Node3D).global_transform * Vector3(0, -0.12, 0))
		var th: Node3D = joints["Thigh" + side]
		pts.append(th.global_transform * Vector3(0, -0.2, 0))
		pts.append((joints["Shin" + side] as Node3D).global_position)
		pts.append((joints["Shin" + side] as Node3D).global_transform * Vector3(0, -0.22, 0))
		pts.append((joints["Foot" + side] as Node3D).global_transform * Vector3(0, -0.04, 0.08))
	return pts
