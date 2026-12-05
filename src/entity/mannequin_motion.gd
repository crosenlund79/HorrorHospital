class_name MannequinMotion
extends RefCounted
## One rigid movement of the mannequin: from a pose and root placement to another over a
## fixed duration. Gait steps, pivots, sitting down and small limb adjustments are all
## sequences of these. Progress can be paused (observed), finished early (settle) or held
## part-way ("parked": the end of a movement waiting to be caught).

enum Ease { SMOOTH, SNAP, LINEAR }

var from_pose: Dictionary
var to_pose: Dictionary
var from_pos: Vector3
var to_pos: Vector3
var from_yaw: float
var to_yaw: float
var duration: float
var ease_kind: int = Ease.SMOOTH
## Sound cue emitted when the movement completes ("" for none).
var end_cue := ""
## Sound cue emitted when it starts.
var start_cue := ""
var progress := 0.0
var parked := false
var tag := ""


static func make(p_from_pose: Dictionary, p_to_pose: Dictionary, pos_a: Vector3, pos_b: Vector3,
		yaw_a: float, yaw_b: float, p_duration: float, p_ease: int = Ease.SMOOTH) -> MannequinMotion:
	var m := MannequinMotion.new()
	m.from_pose = p_from_pose
	m.to_pose = p_to_pose
	m.from_pos = pos_a
	m.to_pos = pos_b
	m.from_yaw = yaw_a
	m.to_yaw = yaw_b
	m.duration = maxf(p_duration, 0.001)
	m.ease_kind = p_ease
	return m


func eased(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	match ease_kind:
		Ease.SNAP:
			# moves off abruptly and stops dead: a motorised, not muscular, motion
			return 1.0 - pow(1.0 - t, 2.6)
		Ease.LINEAR:
			return t
		_:
			return t * t * (3.0 - 2.0 * t)


## Advances by dt seconds at the given speed factor; returns true when complete.
func advance(dt: float, speed := 1.0) -> bool:
	progress = minf(1.0, progress + dt * speed / duration)
	return progress >= 1.0


func remaining() -> float:
	return 1.0 - progress


func pose_now() -> Dictionary:
	return MannequinPoses.blend(from_pose, to_pose, eased(progress))


func pos_now() -> Vector3:
	return from_pos.lerp(to_pos, eased(progress))


func yaw_now() -> float:
	return lerp_angle(from_yaw, to_yaw, eased(progress))


## Size of what is left of the movement: largest joint angle (degrees) and root distance.
func remaining_extent() -> Vector2:
	var e := eased(progress)
	var ang := MannequinPoses.max_angle_delta(pose_now(), to_pose)
	var dist := pos_now().distance_to(to_pos)
	ang = maxf(ang, rad_to_deg(absf(angle_difference(yaw_now(), to_yaw))))
	if e >= 1.0:
		return Vector2.ZERO
	return Vector2(ang, dist)
