extends GutTest
## Operation 006 (playtest refinements): the projector's movement record, the replay
## mannequin's stride, the crumpled pose and the monologue's withdrawal of a queued line.


func _record(r: MovementRecorder, seconds: float, seen_from := -1.0, seen_to := -1.0) -> void:
	var t := 0.0
	var dt := 1.0 / 120.0
	while t < seconds:
		var seen := t >= seen_from and t <= seen_to
		r.tick(dt, Vector3(t, 0, 0), 0.0, 0.0, 1.0, false, seen)
		t += dt


func test_recorder_samples_at_its_rate() -> void:
	var r := MovementRecorder.new()
	r.clear()
	_record(r, 2.0)
	assert_almost_eq(r.size(), 60, 2)


func test_replay_starts_at_entry_when_never_seen() -> void:
	var r := MovementRecorder.new()
	r.clear()
	_record(r, 3.0)
	assert_eq(r.last_seen_index(), -1)
	assert_eq(r.start_index(), 0)


func test_replay_starts_at_the_last_observation() -> void:
	var r := MovementRecorder.new()
	r.clear()
	_record(r, 4.0, 1.0, 1.5)
	var i := r.start_index()
	assert_gt(i, 0)
	assert_almost_eq(r.times[i], 1.5, 0.05)
	assert_eq(r.seen[i], 1)
	for k in range(i + 1, r.size()):
		assert_eq(r.seen[k], 0)


func test_recorder_is_bounded() -> void:
	var r := MovementRecorder.new()
	r.max_seconds = 2.0
	r.clear()
	_record(r, 5.0)
	assert_lte(r.size(), int(r.max_seconds * r.rate))
	assert_almost_eq(r.times[r.size() - 1] - r.times[0], 2.0, 0.1)


func test_interactions_are_timestamped() -> void:
	var r := MovementRecorder.new()
	r.clear()
	_record(r, 1.0)
	r.note_interaction("Door")
	assert_eq(r.interactions.size(), 1)
	assert_almost_eq(float(r.interactions[0][0]), 1.0, 0.02)


func test_stride_without_movement_is_the_base_pose() -> void:
	var base := MannequinPoses.get_pose("stand")
	assert_eq(ReplayMannequin.stride(base, 1.3, 0.0), base)
	var walking := ReplayMannequin.stride(base, PI * 0.5, 1.0)
	assert_ne(MannequinPoses.joint_angles(walking, "Thigh_L"), MannequinPoses.joint_angles(base, "Thigh_L"))


func test_crumpled_pose_sits_on_the_floor() -> void:
	assert_true(MannequinPoses.has_pose("crumpled"))
	assert_gt(MannequinPoses.drop(MannequinPoses.get_pose("crumpled")), 0.7)


func test_monologue_withdraws_a_queued_line() -> void:
	var m := Monologue.new()
	m.lines = {"a": {"id": "a", "text": "x", "delay": 30.0}}
	assert_true(m.say("a"))
	m.withdraw("a")
	assert_true(m.say("a"), "queued again after withdrawal")
	m.free()
