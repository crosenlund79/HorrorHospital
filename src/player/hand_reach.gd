class_name HandReach
extends Node
## Reusable reaching for the player's hands: two-bone IK (upper arm, forearm, wrist),
## object-specific hand placement and finger grips, a little lean and crouch for low
## things, a step closer when something is out of reach, and the touch itself.
##
## Objects describe how they are held with an optional method
##     get_grip(by: Node, hit: Vector3) -> Dictionary
## Keys (all optional):
##   point   Vector3  world point the palm/fingers meet (default: where the view ray hit)
##   normal  Vector3  surface normal pointing back at the player (default: towards the eyes)
##   kind    String   "press", "handle", "grab", "pinch", "lever" (finger pose and hand
##                    orientation; default "press")
##   motion  Vector3  world offset the hand moves while holding (pull a cord, throw a lever)
##   carry   Node3D   moved with the hand while it holds (lifting a doll)
##   hand    String   "l" or "r" (default: the side the point is on)
## The action ([param on_contact]) runs when the hand arrives, so a door opens when it is
## pushed, not when the key is pressed. Without a body everything happens at once.

signal contact(target: Node)

## Finger curls (radians) per joint [01, 02, 03].
const RELAXED := {
	"index": [0.18, 0.28, 0.16], "middle": [0.24, 0.32, 0.18], "ring": [0.3, 0.34, 0.2],
	"pinky": [0.36, 0.36, 0.22], "thumb": [0.08, 0.16, 0.12],
}
const POSES := {
	"press": {"index": [0.04, 0.06, 0.04], "middle": [0.05, 0.06, 0.04], "ring": [0.07, 0.07, 0.05],
		"pinky": [0.1, 0.08, 0.05], "thumb": [0.02, 0.06, 0.04]},
	"handle": {"index": [1.05, 1.15, 0.75], "middle": [1.1, 1.2, 0.8], "ring": [1.15, 1.2, 0.8],
		"pinky": [1.2, 1.2, 0.8], "thumb": [0.35, 0.55, 0.45]},
	"grab": {"index": [0.75, 0.85, 0.55], "middle": [0.8, 0.9, 0.6], "ring": [0.85, 0.9, 0.6],
		"pinky": [0.9, 0.9, 0.6], "thumb": [0.3, 0.45, 0.35]},
	"pinch": {"index": [0.6, 0.75, 0.45], "middle": [1.0, 1.15, 0.8], "ring": [1.1, 1.2, 0.85],
		"pinky": [1.15, 1.2, 0.85], "thumb": [0.45, 0.45, 0.35]},
	"lever": {"index": [0.95, 1.05, 0.7], "middle": [1.0, 1.1, 0.75], "ring": [1.05, 1.1, 0.75],
		"pinky": [1.1, 1.1, 0.75], "thumb": [0.3, 0.5, 0.4]},
}
const REACH_SLACK := 0.95     # reach to this fraction of the arm's length, then stop walking
const REACH_TIME := 0.42
const RETURN_TIME := 0.5
const HOLD_TIME := 0.28
const MOTION_TIME := 0.3
const APPROACH_TIMEOUT := 1.4

var body: PlayerBody
var busy := false
var weight := 0.0
var side := "r"
var grip := {}
var _phase := ""
var _t := 0.0
var _target: Node
var _on_contact: Callable
var _point := Vector3.ZERO
var _motion_k := 0.0
var _carry_from := Vector3.ZERO
var _start_hand := Vector3.ZERO
var _curl_axes := {}          # bone index -> local axis
var _hand_frames := {}        # side -> [finger dir, palm dir] in skeleton rest space
var _approach_limit := APPROACH_TIMEOUT
var _arm := {}                # side -> shoulder-to-wrist length (m)


## Finger pose for a side: the grip while reaching that hand, otherwise relaxed.
func finger_pose(s: String) -> Dictionary:
	if not busy or s != side or weight <= 0.001:
		return RELAXED
	var target: Dictionary = POSES.get(grip.get("kind", "press"), POSES["press"])
	var k := clampf(weight * 1.4 - 0.2, 0.0, 1.0)
	var out := {}
	for f in RELAXED:
		var a: Array = RELAXED[f]
		var b: Array = target[f]
		out[f] = [lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k)]
	return out


## Local curl axis of a finger bone: about the line across the knuckles, so the finger
## folds towards the palm.
func curl_axis(i: int, s: String) -> Vector3:
	if _curl_axes.has(i):
		return _curl_axes[i]
	var frame: Array = _hand_frame(s)
	var palm: Vector3 = frame[1]
	var sk := body.skeleton
	var g: Transform3D = body.rest_global[i]
	var child := -1
	for c in sk.get_bone_children(i):
		child = c
	var dir: Vector3
	if child >= 0:
		dir = (body.rest_global[child].origin - g.origin).normalized()
	else:
		dir = (g.origin - body.rest_global[sk.get_bone_parent(i)].origin).normalized()
	var axis := dir.cross(palm).normalized()
	var local := (g.basis.inverse() * axis).normalized()
	_curl_axes[i] = local
	return local


## [finger direction, palm normal] of a hand at rest, in skeleton space. The palm side
## is found from the natural bend of the fingers at rest (they curl towards the palm).
func _hand_frame(s: String) -> Array:
	if _hand_frames.has(s):
		return _hand_frames[s]
	var rg: Dictionary = body.rest_global
	var b: Dictionary = body.bone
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


# ---------------------------------------------------------------- reaching

func can_reach() -> bool:
	return body != null and not busy and body.player != null


## Reaches for [param target] (see the class description) and calls [param on_contact]
## when the hand gets there. Returns false (and does nothing) while busy.
func reach(target: Node, hit: Vector3, on_contact: Callable) -> bool:
	if not can_reach():
		return false
	var by: Node = body.player
	grip = target.call("get_grip", by, hit) if target.has_method("get_grip") else {}
	_point = grip.get("point", hit)
	var eye := body.player.camera.global_position
	if not grip.has("normal"):
		var n := eye - _point
		n.y *= 0.3
		grip["normal"] = n.normalized()
	if not grip.has("hand"):
		var local := body.global_transform.affine_inverse() * _point
		grip["hand"] = "l" if local.x < -0.12 else "r"
	side = grip["hand"]
	_target = target
	_on_contact = on_contact
	busy = true
	_t = 0.0
	_motion_k = 0.0
	_start_hand = body.bone_position("hand_" + side)
	body.player.movement_enabled = false
	_phase = "approach" if _distance_from_shoulder() > arm_length(side) * REACH_SLACK else "reach"
	_approach_limit = APPROACH_TIMEOUT + _distance_from_shoulder() / 0.9
	body.rustle(-2.0)
	return true


## Shoulder-to-wrist length of the arm on side [param s] (upper arm plus forearm, at rest).
func arm_length(s: String) -> float:
	if not _arm.has(s):
		var rg: Dictionary = body.rest_global
		var a: Vector3 = rg[body.bone["upperarm_" + s]].origin
		var b: Vector3 = rg[body.bone["lowerarm_" + s]].origin
		var c: Vector3 = rg[body.bone["hand_" + s]].origin
		_arm[s] = a.distance_to(b) + b.distance_to(c)
	return _arm[s]


## Distance from the shoulder to where the wrist must go (a hand's length short of the
## grip point, towards the player). Crouching and leaning lower the shoulder for low things.
func _distance_from_shoulder() -> float:
	var n: Vector3 = (grip.get("normal", Vector3.ZERO) as Vector3)
	var wrist := _point + n * 0.07
	var d := wrist - body.shoulder(side)
	var h := _point.y - body.player.global_position.y
	var drop := 0.45 * clampf((1.05 - h) / 0.8, 0.0, 1.0)
	var vertical := maxf(-d.y - drop, 0.0) if d.y < 0.0 else d.y
	return Vector2(Vector2(d.x, d.z).length(), vertical).length()


func solve(delta: float) -> void:
	if body == null:
		return
	if busy:
		_advance(delta)
	# lean and crouch for low things
	var h := _point.y - body.player.global_position.y
	var low := clampf((1.05 - h) / 0.8, 0.0, 1.0) if busy else 0.0
	body.crouch = lerpf(0.0, 0.3, low) * weight
	body.lean = lerpf(0.0, 0.55, low) * weight
	if weight <= 0.0005:
		return
	var sk := body.skeleton
	var a: int = body.bone["upperarm_" + side]
	var b: int = body.bone["lowerarm_" + side]
	var c: int = body.bone["hand_" + side]
	var to_skel := sk.global_transform.affine_inverse()
	var point: Vector3 = _point + (grip.get("motion", Vector3.ZERO) as Vector3) * _motion_k
	var frame := _target_frame()
	var fdir: Vector3 = frame[0]
	var palm: Vector3 = frame[1]
	var wrist: Vector3 = point - fdir * 0.075 - palm * 0.028
	var current := sk.get_bone_global_pose(c).origin
	var t_skel: Vector3 = to_skel * wrist
	var eff: Vector3 = current.lerp(t_skel, _ease(weight))
	# elbow: down and out to the side
	var shoulder := sk.get_bone_global_pose(a).origin
	var pole := shoulder + Vector3(0.35 if side == "l" else -0.35, -0.5, -0.15)
	var hand_basis := _hand_basis(to_skel.basis * fdir, to_skel.basis * palm).orthonormalized()
	var rest_hand: Basis = sk.get_bone_global_pose(c).basis.orthonormalized()
	two_bone(sk, a, b, c, eff, pole, rest_hand.slerp(hand_basis, _ease(weight)), 1.0)
	if grip.has("carry") and is_instance_valid(grip["carry"]) and _motion_k > 0.0:
		(grip["carry"] as Node3D).global_position = _carry_from + grip.get("carry_offset", Vector3(0, 0.05, 0)) * _motion_k


func _advance(delta: float) -> void:
	_t += delta
	match _phase:
		"approach":
			var dir := _point - body.player.global_position
			dir.y = 0.0
			body.player.auto_walk(dir.normalized() * 0.9)
			if _distance_from_shoulder() <= arm_length(side) * (REACH_SLACK - 0.03) or _t > _approach_limit:
				body.player.auto_walk(Vector3.ZERO)
				_phase = "reach"
				_t = 0.0
		"reach":
			weight = clampf(_t / REACH_TIME, 0.0, 1.0)
			if weight >= 1.0:
				_touch()
				_phase = "hold"
				_t = 0.0
		"hold":
			if grip.has("motion") or grip.has("carry"):
				_motion_k = sin(clampf(_t / MOTION_TIME, 0.0, 1.0) * PI * 0.5)
			if _t >= HOLD_TIME + (MOTION_TIME if grip.has("motion") or grip.has("carry") else 0.0):
				_phase = "release"
				_t = 0.0
		"release":
			_motion_k = maxf(_motion_k - delta / 0.2, 0.0) if grip.has("carry") else _motion_k
			weight = 1.0 - clampf(_t / RETURN_TIME, 0.0, 1.0)
			if weight <= 0.0:
				_finish()


func _touch() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("player_hand_contact", _point)
	if grip.has("carry") and is_instance_valid(grip["carry"]):
		_carry_from = (grip["carry"] as Node3D).global_position
	if _on_contact.is_valid():
		_on_contact.call()
	contact.emit(_target)


func _finish() -> void:
	if grip.has("carry") and is_instance_valid(grip["carry"]):
		(grip["carry"] as Node3D).global_position = _carry_from
	busy = false
	weight = 0.0
	_phase = ""
	_motion_k = 0.0
	if body.player:
		body.player.movement_enabled = true


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## World-space [finger direction, palm normal] for the grip kind.
func _target_frame() -> Array:
	var n: Vector3 = (grip.get("normal", Vector3.BACK) as Vector3).normalized()
	var toward := -n
	var flat := Vector3(toward.x, 0, toward.z).normalized()
	if flat.length() < 0.1:
		flat = -body.global_basis.z
	var s := 1.0 if side == "l" else -1.0
	var side_axis := Vector3.UP.cross(flat).normalized()   # points to the body's left
	match grip.get("kind", "press"):
		"handle":
			# over the lever handle from above, fingers wrapping towards the door
			return [(flat * 0.85 + Vector3.DOWN * 0.15).normalized(), (Vector3.DOWN * 0.55 + toward * 0.45).normalized()]
		"grab":
			return [(flat * 0.7 + Vector3.DOWN * 0.3).normalized(), (Vector3.DOWN * 0.8 + side_axis * s * 0.2).normalized()]
		"pinch":
			return [(flat * 0.6 + Vector3.UP * 0.4).normalized(), (-side_axis * s).normalized()]
		"lever":
			return [Vector3.UP, toward]
		_:
			var up := (Vector3.UP - n * n.dot(Vector3.UP)).normalized()
			return [(up * 0.8 + flat * 0.2).normalized(), toward]


## Skeleton-space basis that turns the rest hand so its fingers point along [param f] and
## its palm faces [param p].
func _hand_basis(f: Vector3, p: Vector3) -> Basis:
	var frame: Array = _hand_frame(side)
	var f0: Vector3 = frame[0]
	var p0: Vector3 = frame[1]
	var src := Basis(f0, p0, f0.cross(p0)).orthonormalized()
	p = (p - f * f.dot(p)).normalized()
	var dst := Basis(f.normalized(), p, f.normalized().cross(p)).orthonormalized()
	var rest: Basis = body.rest_global[body.bone["hand_" + side]].basis
	return (dst * src.inverse()) * rest


## Analytic two-bone IK in skeleton space: bones [param a] (root), [param b] (middle),
## [param c] (end). The end reaches [param target] (clamped to the chain's length) with the
## middle joint bent towards [param pole]; [param end_basis] sets the end's orientation.
static func two_bone(sk: Skeleton3D, a: int, b: int, c: int, target: Vector3, pole: Vector3, end_basis: Basis, _w := 1.0) -> void:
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
