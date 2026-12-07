extends Node3D
## Operation 012: a child's ball rolls slowly out of the dark side room (no. 3) across the
## corridor while Claire is looking down the corridor towards it: a soft drop inside the room
## first, then the roll, losing speed, a tap against the far wall, a last wobble. Once per
## session (the developer tools can repeat it). Later, unseen, it is back in the room.

signal rolled

@export var enabled := true
## The roll: from the resting place in the room, out of the door, over the corridor.
@export var path := PackedVector3Array([Vector3(-19.45, 0, 3.25), Vector3(-19.45, 0, 1.3),
		Vector3(-19.36, 0, 0.0), Vector3(-19.32, 0, -0.98)])
@export var speed := 0.55
## Seconds Claire must have spent in the wing first.
@export var min_time_in_wing := 50.0

const RADIUS := 0.09
const DOORWAY := Vector3(-19.6, 0.35, 1.25)

var done := false
var rolling := false
var _ctx: EventContext
var _wing_time := 0.0
var _away_time := 0.0
@onready var model: Node3D = $Spin


func _ready() -> void:
	_ctx = EventContext.new(self)
	global_position = path[0]


func _process(delta: float) -> void:
	var p := ChildrensWing.player(get_tree())
	if p == null or rolling:
		return
	if ChildrensWing.contains(p.global_position):
		_wing_time += delta
	if done:
		_reset_when_away(delta)
		return
	if enabled and _wing_time >= min_time_in_wing and _watching(p) and not ChildrensWing.busy(get_tree()):
		roll()


## Claire in the corridor east of the door, 3-9 m away, looking west at the doorway.
func _watching(p: FirstPersonPlayer) -> bool:
	var at := p.global_position
	if absf(at.z) > 1.0 or at.x < DOORWAY.x + 3.0 or at.x > DOORWAY.x + 9.0:
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var fwd := -cam.global_basis.z
	var to := (DOORWAY - cam.global_position).normalized()
	return fwd.dot(to) > 0.94 and _ctx.is_seen(PackedVector3Array([DOORWAY + Vector3(0.1, 0, -0.3)]))


func roll() -> void:
	if rolling:
		return
	rolling = true
	done = true
	global_position = path[0]
	visible = true
	_ctx.sound("cw_ball_bounce", path[0] + Vector3(0, 0.3, 0), {"gain_db": -6.0})
	await _ctx.wait(1.1)
	var loop := _ctx.loop("cw_ball_roll", self, {"gain_db": -4.0, "fade_in": 0.3})
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	var travelled := 0.0
	var seg := 1
	var pos := path[0]
	while seg < path.size():
		var frac := travelled / total
		var v := speed * lerpf(1.0, 0.35, frac * frac)
		var dt := get_process_delta_time()
		await get_tree().process_frame
		var step := v * maxf(dt, 0.001)
		var to := path[seg] - pos
		if to.length() <= step:
			pos = path[seg]
			seg += 1
			step = to.length()
		else:
			pos += to.normalized() * step
		travelled += step
		var dir := to.normalized()
		model.rotate(Vector3.UP.cross(dir).normalized(), step / RADIUS)
		global_position = pos
	_ctx.release(loop, 0.25)
	_ctx.sound("cw_ball_tap", global_position + Vector3(0, 0.1, 0), {"gain_db": -5.0})
	var back := global_position
	var t := create_tween()
	t.tween_property(self, "global_position", back + Vector3(0, 0, 0.07), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "global_position", back + Vector3(0, 0, 0.05), 0.6).set_trans(Tween.TRANS_SINE)
	await t.finished
	rolling = false
	rolled.emit()
	var m := Monologue.of(get_tree())
	if m:
		m.cue("cw:ball")


## Once Claire has been away (out of sight, far) for a while, the ball is back in its room.
func _reset_when_away(delta: float) -> void:
	if global_position.distance_to(path[0]) < 0.05:
		return
	var eye := _ctx.eye()
	if eye.distance_to(global_position) > 9.0 and not _ctx.is_seen(PackedVector3Array([global_position + Vector3(0, 0.1, 0)])):
		_away_time += delta
		if _away_time > 40.0:
			global_position = path[0]
			_away_time = 0.0
	else:
		_away_time = 0.0
