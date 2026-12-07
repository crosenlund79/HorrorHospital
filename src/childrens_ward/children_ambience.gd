extends Node3D
## Operation 012: the children who are not there. While Claire is in the wing, now and then
## (long silences first: the wing is quiet most of the time) one small thing is heard: a
## child laughing somewhere far off with no place to it, small feet running between rooms,
## a giggle behind a closed door, a few notes of a music box, a door easing shut. Sounds
## come from where the player is not looking and not standing.

signal event_played(kind: String)

@export var enabled := true
@export var first_delay := Vector2(40.0, 90.0)
@export var gap := Vector2(60.0, 180.0)

## Far, ambiguous places: inside rooms, behind walls, above the ceiling.
const LAUGH_SPOTS := [
	Vector3(-23.2, 1.0, -5.8), Vector3(-22.8, 0.9, 3.9), Vector3(-15.6, 1.0, -5.9), Vector3(-18.3, 0.9, -5.6),
	Vector3(-20.4, 1.0, 3.9), Vector3(-10.0, 1.0, 3.8), Vector3(-16.0, 4.2, -2.0), Vector3(-26.5, 1.2, -3.0),
	Vector3(-13.8, 1.0, 3.9), Vector3(-12.0, 0.9, -6.2),
]
## Running paths: between rooms, through the corridor.
const RUNS := [
	[Vector3(-22.6, 0.0, 3.0), Vector3(-22.6, 0.0, 1.5), Vector3(-21.6, 0.0, 0.1), Vector3(-20.8, 0.0, -1.4), Vector3(-21.6, 0.0, -3.0)],
	[Vector3(-20.6, 0.0, -3.4), Vector3(-20.75, 0.0, -1.3), Vector3(-19.7, 0.0, 0.2), Vector3(-19.6, 0.0, 1.6), Vector3(-19.9, 0.0, 3.2)],
	[Vector3(-13.9, 0.0, 3.1), Vector3(-13.9, 0.0, 1.4), Vector3(-13.1, 0.0, 0.0), Vector3(-12.7, 0.0, -1.5), Vector3(-12.7, 0.0, -3.8), Vector3(-15.3, 0.0, -3.9)],
	[Vector3(-9.6, 0.0, -3.9), Vector3(-12.7, 0.0, -3.9), Vector3(-15.6, 0.0, -4.0)],
	[Vector3(-16.9, 0.0, 2.6), Vector3(-16.8, 0.0, 1.4), Vector3(-17.8, 0.0, 0.1), Vector3(-18.8, 0.0, -1.4), Vector3(-18.3, 0.0, -3.4)],
	[Vector3(-11.0, 4.4, -3.0), Vector3(-14.0, 4.4, -2.4), Vector3(-18.0, 4.4, -1.0)],   # above the ceiling
]
## Behind doors: (door node name, a point just inside the room).
const BEHIND := [["CWStore", Vector3(-22.6, 0.9, 1.9)], ["CWSide2", Vector3(-16.8, 0.9, 1.9)],
		["CWPlay", Vector3(-20.75, 0.9, -1.9)], ["CWSide3", Vector3(-19.7, 0.9, 1.9)], ["CWBath", Vector3(-10.45, 0.9, 1.9)]]
const MUSIC_BOX_SPOTS := [Vector3(-23.5, 0.5, -2.6), Vector3(-21.75, 0.5, 3.4), Vector3(-14.79, 0.7, 2.6)]
const CREEP_DOORS := ["CWSide1", "CWSide3", "CWPlay", "CWBath", "CWObs"]

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _ctx: EventContext
var _last := ""


func _ready() -> void:
	_rng.randomize()
	_ctx = EventContext.new(self)
	_t = _rng.randf_range(first_delay.x, first_delay.y)


func _process(delta: float) -> void:
	if not enabled or not ChildrensWing.player_inside(get_tree()):
		return
	_t -= delta
	if _t > 0.0:
		return
	if ChildrensWing.busy(get_tree()):
		_t = 8.0
		return
	_t = _rng.randf_range(gap.x, gap.y)
	play_random()


## Plays one event now (also from the developer tools): kind "" picks one.
func play_random(kind := "") -> void:
	var kinds := {"laugh": 4.0, "run": 3.0, "behind_door": 2.0, "music_box": 1.2, "door_creep": 1.0, "whisper": 0.8}
	if kind == "":
		kinds.erase(_last)
		var total := 0.0
		for k in kinds:
			total += kinds[k]
		var r := _rng.randf() * total
		for k in kinds:
			r -= kinds[k]
			if r <= 0.0:
				kind = k
				break
	_last = kind
	match kind:
		"laugh":
			_ctx.sound("amb_child_laughter", _far_spot(LAUGH_SPOTS), {"gain_db": _rng.randf_range(-4.0, 1.0)})
		"whisper":
			_ctx.sound("amb_whisper", _far_spot(LAUGH_SPOTS, 5.0), {"gain_db": -2.0})
		"run":
			var path: Array = RUNS[_rng.randi() % RUNS.size()]
			if _rng.randf() < 0.5:
				path = path.duplicate()
				path.reverse()
			_ctx.travel("enc_run_child_step", PackedVector3Array(path), _rng.randf_range(2.6, 3.4), 0.27,
					{"gain_db": -3.0, "interval_jitter": 0.04})
			if _rng.randf() < 0.3:
				_ctx.sound("amb_child_laughter", path[path.size() - 1] + Vector3(0, 0.9, 0), {"delay": path.size() * 0.7, "gain_db": -6.0})
		"behind_door":
			var choice: Array = BEHIND[_rng.randi() % BEHIND.size()]
			for b in BEHIND:
				var d := _ctx.door(b[0])
				if d and not d.is_open():
					choice = b
					break
			_ctx.sound("amb_child_laughter" if _rng.randf() < 0.6 else "amb_whisper", choice[1], {"gain_db": -5.0})
		"music_box":
			_ctx.sound("cw_music_box", _far_spot(MUSIC_BOX_SPOTS, 4.0), {"gain_db": -2.0})
		"door_creep":
			var names := CREEP_DOORS.duplicate()
			names.shuffle()
			for n in names:
				var d := _ctx.door(n)
				if d == null or not d.is_open():
					continue
				var hinge := (d as Node3D).global_position + Vector3(0, 1.1, 0)
				if _ctx.is_seen(PackedVector3Array([hinge]), 8.0) or hinge.distance_to(_ctx.eye()) < 3.0:
					continue
				_ctx.sound("door_creak_slow", hinge, {"gain_db": -4.0})
				d.open(_rng.randf_range(4.0, 18.0), 5.5, "")
				break
	event_played.emit(kind)


## A spot at least [param min_d] metres from the player and out of sight (the farthest
## unseen one when all are near).
func _far_spot(spots: Array, min_d := 7.0) -> Vector3:
	var eye := _ctx.eye()
	var pool := spots.duplicate()
	pool.shuffle()
	var best: Vector3 = pool[0]
	var best_d := -1.0
	for s in pool:
		var d := (s as Vector3).distance_to(eye)
		if d >= min_d and not _ctx.is_seen(PackedVector3Array([s])):
			return s
		if d > best_d:
			best_d = d
			best = s
	return best
