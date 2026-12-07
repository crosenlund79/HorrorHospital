extends Node3D
## Operation 012: a small hand gripping the playroom's door frame from inside the dark
## room, at a child's height. It is put there while Claire is not looking (and is coming up
## the corridor); when she sees it, it stays a moment, then is snatched back into the dark,
## small feet running away inside. Once per session (the developer tools can repeat it).

signal shown

@export var enabled := true
@export var min_time_in_wing := 110.0
## Where Claire must be (corridor, x range) for it to be put there.
@export var approach_x := Vector2(-18.2, -12.0)

var done := false
var active := false
var _ctx: EventContext
var _wing_time := 0.0
var _rng := RandomNumberGenerator.new()
var _home: Vector3


func _ready() -> void:
	_rng.randomize()
	_ctx = EventContext.new(self)
	_home = position
	visible = false


func _grip_point() -> Vector3:
	return global_position + Vector3(0.02, 0.04, 0.05)


func _process(delta: float) -> void:
	if done or active or not enabled:
		return
	var p := ChildrensWing.player(get_tree())
	if p == null:
		return
	if ChildrensWing.contains(p.global_position):
		_wing_time += delta
	if _wing_time < min_time_in_wing or ChildrensWing.busy(get_tree()):
		return
	var at := p.global_position
	if absf(at.z) < 1.0 and at.x > approach_x.x and at.x < approach_x.y \
			and not _ctx.is_seen(PackedVector3Array([_grip_point()]), 12.0):
		appear()


func appear() -> void:
	if active:
		return
	active = true
	done = true
	position = _home
	visible = true
	# waits to be seen (Claire may never look: then it is quietly gone again)
	var t := 0.0
	while not _ctx.is_seen(PackedVector3Array([_grip_point()]), -4.0):
		await _ctx.wait(0.1)
		t += 0.1
		var p := ChildrensWing.player(get_tree())
		if t > 14.0 or p == null or p.global_position.distance_to(global_position) < 1.6:
			visible = false
			active = false
			if t > 14.0:
				done = false          # it may try again later
				_wing_time = min_time_in_wing - 60.0
			return
	shown.emit()
	await _ctx.wait(_rng.randf_range(0.7, 1.15))
	var tw := create_tween()
	tw.tween_property(self, "position", _home + Vector3(0.0, 0.0, -0.22), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	visible = false
	position = _home
	_ctx.travel("enc_run_child_step", PackedVector3Array([Vector3(-20.6, 0, -1.8), Vector3(-21.5, 0, -3.0),
			Vector3(-22.9, 0, -4.7), Vector3(-23.4, 0, -5.9)]), 3.0, 0.26, {"gain_db": -4.0})
	_ctx.sound("amb_child_laughter", Vector3(-23.3, 0.9, -5.9), {"delay": 1.6, "gain_db": -9.0})
	Sanity.apply(get_tree(), -2.0)
	var m := Monologue.of(get_tree())
	if m:
		m.cue("cw:hand")
	active = false
