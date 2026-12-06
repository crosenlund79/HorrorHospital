class_name MannequinPoses
extends RefCounted
## Pose data for the articulated mannequin.
##
## A pose is a Dictionary: joint name -> Vector3 euler rotation in degrees (local, applied
## on top of the joint's rest orientation), plus the optional key "pelvis_drop" (metres the
## pelvis is lowered, e.g. when seated). Joints that are missing are at rest (zero).
## Model conventions (tools/blender/build_mannequin.py): the figure faces +Z and its left
## side is +X. A negative X rotation swings a limb forward; a positive Z rotation moves a
## left limb outward (a right limb uses negative Z).

const JOINTS: PackedStringArray = [
	"Pelvis", "Torso", "Neck", "Head",
	"UpperArm_L", "Forearm_L", "Hand_L", "UpperArm_R", "Forearm_R", "Hand_R",
	"Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R",
]
const DROP := "pelvis_drop"

## Leg length from hip pivot to sole with a locked knee (metres).
const LEG_LENGTH := 0.86
## Height of the hip pivots above the pelvis pivot at rest is -0.05 m; pelvis pivot 0.98 m.
const PELVIS_HEIGHT := 0.98

## Base poses. Stiff and slightly wrong: a shop dummy, not a person at ease.
const LIBRARY := {
	"stand": {
		"UpperArm_L": Vector3(0, 0, 4), "UpperArm_R": Vector3(0, 0, -4),
		"Forearm_L": Vector3(-6, 0, 0), "Forearm_R": Vector3(-6, 0, 0),
	},
	"stand_head_down": {
		"Neck": Vector3(14, 0, 0), "Head": Vector3(12, 0, 3),
		"UpperArm_L": Vector3(0, 0, 3), "UpperArm_R": Vector3(0, 0, -3),
	},
	"stand_head_tilt": {
		"Neck": Vector3(0, 0, -10), "Head": Vector3(4, 8, -19),
		"UpperArm_L": Vector3(2, 0, 4), "UpperArm_R": Vector3(-3, 0, -5),
		"Forearm_R": Vector3(-14, 0, 0),
	},
	"stand_reach": {
		"UpperArm_L": Vector3(-58, 0, 6), "Forearm_L": Vector3(-8, 0, 0), "Hand_L": Vector3(8, 0, 0),
		"UpperArm_R": Vector3(0, 0, -4), "Head": Vector3(-4, 0, 0),
	},
	"stand_arms_out": {
		"UpperArm_L": Vector3(-8, 0, 22), "UpperArm_R": Vector3(-8, 0, -22),
		"Forearm_L": Vector3(-24, 0, 0), "Forearm_R": Vector3(-24, 0, 0),
		"Neck": Vector3(-6, 0, 0),
	},
	# Operation 002, the cane encounter: frozen mid-escape at the exit doors.
	"escape_pound": {
		DROP: 0.02, "Torso": Vector3(8, 0, 0), "Neck": Vector3(6, 0, 0), "Head": Vector3(10, 0, 0),
		"UpperArm_L": Vector3(-150, 0, 10), "Forearm_L": Vector3(-35, 0, 0),
		"UpperArm_R": Vector3(-132, 0, -8), "Forearm_R": Vector3(-52, 0, 0),
		"Hand_L": Vector3(-10, 0, 0), "Hand_R": Vector3(-14, 0, 0),
		"curl_L": 92.0, "curl_R": 88.0,
		"Thigh_L": Vector3(-12, 0, 2), "Foot_L": Vector3(8, 0, 0),
		"Thigh_R": Vector3(7, 0, -2), "Foot_R": Vector3(-5, 0, 0),
	},
	"escape_pull": {
		DROP: 0.05, "Torso": Vector3(-11, 6, 0), "Neck": Vector3(-4, 0, 0), "Head": Vector3(-8, -10, 0),
		"UpperArm_L": Vector3(-68, 0, -4), "Forearm_L": Vector3(-14, 0, 0),
		"UpperArm_R": Vector3(-76, 0, 6), "Forearm_R": Vector3(-8, 0, 0),
		"curl_L": 82.0, "curl_R": 85.0,
		"Thigh_L": Vector3(-22, 0, 3), "Shin_L": Vector3(14, 0, 0), "Foot_L": Vector3(6, 0, 0),
		"Thigh_R": Vector3(16, 0, -3), "Foot_R": Vector3(-14, 0, 0),
	},
	"child_reach": {
		"Torso": Vector3(4, 12, 0), "Neck": Vector3(-6, 8, 0), "Head": Vector3(-20, 18, 0),
		"UpperArm_L": Vector3(-128, 0, -14), "Forearm_L": Vector3(-12, 0, 0), "curl_L": 28.0,
		"UpperArm_R": Vector3(-30, 0, -6), "Forearm_R": Vector3(-42, 0, 0), "curl_R": 60.0,
		"Thigh_L": Vector3(-10, 0, 0), "Foot_L": Vector3(6, 0, 0), "Thigh_R": Vector3(5, 0, 0),
	},
	# Operation 006: the nurses' station's fixture, slumped on the floor against a wall like
	# a dropped shop dummy: one leg out, one knee up and fallen sideways, head lolled.
	"crumpled": {
		DROP: 0.84, "Pelvis": Vector3(-6, 0, 4), "Torso": Vector3(24, -8, 13), "Neck": Vector3(26, 10, -6),
		"Head": Vector3(22, -24, 27),
		"Thigh_L": Vector3(-84, 0, 6), "Shin_L": Vector3(6, 0, 0), "Foot_L": Vector3(-14, 0, 8),
		"Thigh_R": Vector3(-108, 0, -34), "Shin_R": Vector3(112, 0, 0), "Foot_R": Vector3(-8, 0, -6),
		"UpperArm_L": Vector3(6, 0, 16), "Forearm_L": Vector3(-8, 0, 0), "Hand_L": Vector3(12, 0, 0),
		"UpperArm_R": Vector3(-34, 0, -12), "Forearm_R": Vector3(-74, 0, 0), "Hand_R": Vector3(-10, 0, 0),
		"curl_L": 24.0, "curl_R": 46.0,
	},
	"sit": {
		DROP: 0.24,
		"Thigh_L": Vector3(-88, 0, 3), "Thigh_R": Vector3(-88, 0, -3),
		"Shin_L": Vector3(84, 0, 0), "Shin_R": Vector3(86, 0, 0),
		"Foot_L": Vector3(4, 0, 0), "Foot_R": Vector3(2, 0, 0),
		"Torso": Vector3(3, 0, 0), "Neck": Vector3(6, 0, 0),
		"UpperArm_L": Vector3(-16, 0, 6), "UpperArm_R": Vector3(-14, 0, -6),
		"Forearm_L": Vector3(-38, 0, 0), "Forearm_R": Vector3(-40, 0, 0),
	},
}


static func has_pose(pose_name: String) -> bool:
	return LIBRARY.has(pose_name)


## A copy of a library pose ("stand" if unknown).
static func get_pose(pose_name: String) -> Dictionary:
	return (LIBRARY.get(pose_name, LIBRARY["stand"]) as Dictionary).duplicate()


static func joint_angles(pose: Dictionary, joint: String) -> Vector3:
	return pose.get(joint, Vector3.ZERO)


static func drop(pose: Dictionary) -> float:
	return float(pose.get(DROP, 0.0))


## Linear blend of two poses (t in 0..1).
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for j in JOINTS:
		var va := joint_angles(a, j)
		var vb := joint_angles(b, j)
		if va != Vector3.ZERO or vb != Vector3.ZERO:
			out[j] = va.lerp(vb, t)
	var d := lerpf(drop(a), drop(b), t)
	if d != 0.0:
		out[DROP] = d
	for k in ["curl_L", "curl_R"]:
		if a.has(k) or b.has(k):
			out[k] = lerpf(float(a.get(k, MannequinRig.DEFAULT_CURL)), float(b.get(k, MannequinRig.DEFAULT_CURL)), t)
	return out


## Pose with `delta` (joint -> degrees) added on top.
static func add(pose: Dictionary, delta: Dictionary) -> Dictionary:
	var out := pose.duplicate()
	for k in delta:
		if k == DROP:
			out[DROP] = drop(out) + float(delta[k])
		elif k is String and String(k).begins_with("curl_"):
			out[k] = float(out.get(k, MannequinRig.DEFAULT_CURL)) + float(delta[k])
		else:
			out[k] = joint_angles(out, k) + (delta[k] as Vector3)
	return out


## Largest joint angle difference between two poses, in degrees.
static func max_angle_delta(a: Dictionary, b: Dictionary) -> float:
	var m := 0.0
	for j in JOINTS:
		var d := joint_angles(a, j) - joint_angles(b, j)
		m = maxf(m, maxf(absf(d.x), maxf(absf(d.y), absf(d.z))))
	return m


## Thigh pitch (degrees, negative = forward) that puts the sole of a straight leg `offset`
## metres ahead of the hip.
static func leg_angle_for_offset(offset: float, leg := LEG_LENGTH) -> float:
	return -rad_to_deg(asin(clampf(offset / leg, -0.9, 0.9)))


## Small random variation of a pose so repeated arrivals never look identical.
static func varied(pose: Dictionary, rng: RandomNumberGenerator, amount_deg: float) -> Dictionary:
	var delta := {
		"Head": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1.6, 1.6), rng.randf_range(-1, 1)) * amount_deg,
		"Neck": Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.6), 0) * amount_deg,
		"UpperArm_L": Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.3, 0.3)) * amount_deg,
		"UpperArm_R": Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.3, 0.3)) * amount_deg,
		"Hand_L": Vector3(0, rng.randf_range(-1.5, 1.5), 0) * amount_deg,
		"Hand_R": Vector3(0, rng.randf_range(-1.5, 1.5), 0) * amount_deg,
	}
	return add(pose, delta)
