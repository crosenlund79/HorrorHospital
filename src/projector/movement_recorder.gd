class_name MovementRecorder
extends RefCounted
## Operation 006: a light, bounded record of how Claire really moved (no video): at
## [member rate] samples a second, where she stood, which way she looked, how fast she
## walked, whether the lighter was lit and whether she was looking at the watched thing,
## plus the moments she interacted with something. The staff quarters' projector replays it
## ([ProjectorRoom]). Older samples drop off once [member max_seconds] are held.

var rate := 30.0
var max_seconds := 120.0
var times := PackedFloat32Array()
var positions := PackedVector3Array()
var look_yaws := PackedFloat32Array()
var look_pitches := PackedFloat32Array()
var speeds := PackedFloat32Array()
var lit := PackedByteArray()
var seen := PackedByteArray()
## [time, name] of each interaction.
var interactions: Array = []
var elapsed := 0.0
var _acc := 0.0


func clear() -> void:
	times.clear()
	positions.clear()
	look_yaws.clear()
	look_pitches.clear()
	speeds.clear()
	lit.clear()
	seen.clear()
	interactions.clear()
	elapsed = 0.0
	_acc = 1.0


func size() -> int:
	return times.size()


## Advances the clock by [param delta] and, when a sample is due, stores one.
func tick(delta: float, pos: Vector3, look_yaw: float, look_pitch: float, speed: float,
		lighter_lit: bool, watched_seen: bool) -> void:
	elapsed += delta
	_acc += delta * rate
	if _acc < 1.0:
		return
	_acc = fmod(_acc, 1.0)
	times.append(elapsed)
	positions.append(pos)
	look_yaws.append(look_yaw)
	look_pitches.append(look_pitch)
	speeds.append(speed)
	lit.append(1 if lighter_lit else 0)
	seen.append(1 if watched_seen else 0)
	var cap := int(max_seconds * rate)
	if times.size() > cap:
		var cut := times.size() - cap
		times = times.slice(cut)
		positions = positions.slice(cut)
		look_yaws = look_yaws.slice(cut)
		look_pitches = look_pitches.slice(cut)
		speeds = speeds.slice(cut)
		lit = lit.slice(cut)
		seen = seen.slice(cut)
		while not interactions.is_empty() and float(interactions[0][0]) < times[0]:
			interactions.pop_front()


func note_interaction(what: String) -> void:
	interactions.append([elapsed, what])


## Index of the last sample in which the watched thing was seen, or -1.
func last_seen_index() -> int:
	for i in range(seen.size() - 1, -1, -1):
		if seen[i] == 1:
			return i
	return -1


## Where the film starts: at the last moment she looked at the watched thing, or at the
## start of the record if she never did.
func start_index() -> int:
	return maxi(last_seen_index(), 0)
