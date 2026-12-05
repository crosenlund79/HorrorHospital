class_name LimbIK
extends RefCounted
## Limb helpers for the MPFB skeleton: analytic two-bone IK (legs of the player's body,
## arms of the cabin's seated body) and the finger curl axes of a hand.

## Relaxed finger curls (radians) per joint [01, 02, 03].
const RELAXED := {
	"index": [0.18, 0.28, 0.16], "middle": [0.24, 0.32, 0.18], "ring": [0.3, 0.34, 0.2],
	"pinky": [0.36, 0.36, 0.22], "thumb": [0.08, 0.16, 0.12],
}

var _skeleton: Skeleton3D
var _rest_global: Dictionary
var _bone: Dictionary
var _curl_axes := {}          # bone index -> local axis
var _hand_frames := {}        # side -> [finger dir, palm dir] in skeleton rest space


func _init(skeleton: Skeleton3D, rest_global: Dictionary, bone: Dictionary) -> void:
	_skeleton = skeleton
	_rest_global = rest_global
	_bone = bone


## Local curl axis of a finger bone: about the line across the knuckles, so the finger
## folds towards the palm.
func curl_axis(i: int, s: String) -> Vector3:
	if _curl_axes.has(i):
		return _curl_axes[i]
	var palm: Vector3 = _hand_frame(s)[1]
	var g: Transform3D = _rest_global[i]
	var child := -1
	for c in _skeleton.get_bone_children(i):
		child = c
	var dir: Vector3
	if child >= 0:
		dir = (_rest_global[child].origin - g.origin).normalized()
	else:
		dir = (g.origin - _rest_global[_skeleton.get_bone_parent(i)].origin).normalized()
	var axis := dir.cross(palm).normalized()
	var local := (g.basis.inverse() * axis).normalized()
	_curl_axes[i] = local
	return local


## [finger direction, palm normal] of a hand at rest, in skeleton space. The palm side
## is found from the natural bend of the fingers at rest (they curl towards the palm).
func _hand_frame(s: String) -> Array:
	if _hand_frames.has(s):
		return _hand_frames[s]
	var rg := _rest_global
	var b := _bone
	var hand: Vector3 = rg[b["hand_" + s]].origin
	var fdir: Vector3 = (rg[b["middle_01_" + s]].origin - hand).normalized()
	var curve := Vector3.ZERO
	for f in ["index", "middle", "ring", "pinky"]:
		var p1: Vector3 = rg[b["%s_01_%s" % [f, s]]].origin
		var p2: Vector3 = rg[b["%s_02_%s" % [f, s]]].origin
		var p3: Vector3 = rg[b["%s_03_%s" % [f, s]]].origin
		curve += (p3 - p2).normalized() - (p2 - p1).normalized()
	var across: Vector3 = (rg[b["index_01_" + s]].origin - rg[b["pinky_01_" + s]].origin).normalized()
	var palm := across.cross(fdir).normalized()
	var inward := Vector3(-1 if s == "l" else 1, 0, 0)
	var hint := curve if curve.length() > 0.01 else inward
	if palm.dot(hint) < 0.0:
		palm = -palm
	_hand_frames[s] = [fdir, palm]
	return _hand_frames[s]


## Analytic two-bone IK in skeleton space: bones [param a] (root), [param b] (middle),
## [param c] (end). The end reaches [param target] (clamped to the chain's length) with the
## middle joint bent towards [param pole]; [param end_basis] sets the end's orientation.
static func two_bone(sk: Skeleton3D, a: int, b: int, c: int, target: Vector3, pole: Vector3, end_basis: Basis) -> void:
	var ga := sk.get_bone_global_pose(a)
	var gb := sk.get_bone_global_pose(b)
	var gc := sk.get_bone_global_pose(c)
	var A := ga.origin
	var B := gb.origin
	var C := gc.origin
	var l1 := A.distance_to(B)
	var l2 := B.distance_to(C)
	if l1 < 0.001 or l2 < 0.001:
		return
	var to := target - A
	var d := clampf(to.length(), absf(l1 - l2) + 0.002, l1 + l2 - 0.002)
	var dir := to.normalized() if to.length() > 0.0001 else (C - A).normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var pv := pole - A
	var perp := pv - dir * pv.dot(dir)
	if perp.length() < 0.0001:
		perp = (B - A) - dir * (B - A).dot(dir)
	perp = perp.normalized()
	var B2 := A + dir * cos_a * l1 + perp * sqrt(maxf(1.0 - cos_a * cos_a, 0.0)) * l1
	var T := A + dir * d
	var q1 := Quaternion((B - A).normalized(), (B2 - A).normalized())
	ga.basis = Basis(q1) * ga.basis
	sk.set_bone_global_pose(a, ga)
	gb = sk.get_bone_global_pose(b)
	gc = sk.get_bone_global_pose(c)
	var q2 := Quaternion((gc.origin - gb.origin).normalized(), (T - gb.origin).normalized())
	gb.basis = Basis(q2) * gb.basis
	sk.set_bone_global_pose(b, gb)
	gc = sk.get_bone_global_pose(c)
	gc.basis = end_basis.orthonormalized().scaled(gc.basis.get_scale())
	sk.set_bone_global_pose(c, gc)
