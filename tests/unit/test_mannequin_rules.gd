extends GutTest
## Entity rules: settle limits, destination choice (never close to the player, never in
## view, not just visited), motion interpolation and pose maths.


func _anchor(n: String, pos: Vector3, visible := false) -> Dictionary:
	return {"name": n, "position": pos, "visible": visible}


func test_settle_only_for_small_remainders() -> void:
	var b := MannequinBrain.new(1)
	b.settle_chance = 1.0
	assert_true(b.should_settle(0.3, Vector2(20.0, 0.05)))
	assert_false(b.should_settle(0.8, Vector2(20.0, 0.05)), "most of the movement left")
	assert_false(b.should_settle(0.3, Vector2(80.0, 0.05)), "too large a rotation left")
	assert_false(b.should_settle(0.3, Vector2(10.0, 0.5)), "too far to travel")
	b.settle_chance = 0.0
	assert_false(b.should_settle(0.3, Vector2(20.0, 0.05)), "chance respected")


func test_settle_duration_is_brief() -> void:
	var b := MannequinBrain.new(2)
	for i in range(50):
		var d := b.settle_duration(b.rng.randf(), b.rng.randf_range(0.1, 3.0))
		assert_between(d, MannequinBrain.SETTLE_DURATION.x, MannequinBrain.SETTLE_DURATION.y)


func test_choose_anchor_excludes_visible_near_current_and_recent() -> void:
	var b := MannequinBrain.new(3)
	var player := Vector3.ZERO
	var c := [
		_anchor("current", Vector3(5, 0, 0)),
		_anchor("near", Vector3(1, 0, 0)),
		_anchor("seen", Vector3(6, 0, 0), true),
		_anchor("recent", Vector3(7, 0, 0)),
		_anchor("ok", Vector3(-6, 0, 3)),
	]
	b.remember("recent")
	for i in range(200):
		var k := b.choose_anchor(c, "current", player)
		assert_eq(c[k]["name"], "ok")


func test_choose_anchor_none_acceptable() -> void:
	var b := MannequinBrain.new(4)
	assert_eq(b.choose_anchor([_anchor("a", Vector3(0.5, 0, 0))], "", Vector3.ZERO), -1)


func test_choice_is_varied_not_pursuing() -> void:
	var b := MannequinBrain.new(5)
	b.elapsed = MannequinBrain.ESCALATION_TIME  # maximum bias
	var c := [_anchor("close", Vector3(2.5, 0, 0)), _anchor("mid", Vector3(6, 0, 0)), _anchor("far", Vector3(12, 0, 0))]
	var counts := {"close": 0, "mid": 0, "far": 0}
	for i in range(3000):
		counts[c[b.choose_anchor(c, "", Vector3.ZERO)]["name"]] += 1
	assert_gt(counts["close"], counts["far"], "mild bias towards the player's surroundings")
	assert_gt(counts["far"], 300, "distant places are still chosen often")


func test_recent_memory_is_bounded() -> void:
	var b := MannequinBrain.new(6)
	for n in ["a", "b", "c", "d", "e"]:
		b.remember(n)
	assert_eq(b.recent.size(), MannequinBrain.RECENT_MEMORY)
	assert_false(b.recent.has("a"))


func test_motion_interpolates_and_reports_remainder() -> void:
	var a := {"Head": Vector3(0, 0, 0)}
	var z := {"Head": Vector3(0, 30, 0)}
	var m := MannequinMotion.make(a, z, Vector3.ZERO, Vector3(0, 0, 0.5), 0.0, PI / 2, 1.0, MannequinMotion.Ease.LINEAR)
	assert_false(m.advance(0.5))
	assert_almost_eq((m.pose_now()["Head"] as Vector3).y, 15.0, 0.01)
	assert_almost_eq(m.pos_now().z, 0.25, 0.001)
	assert_almost_eq(m.remaining(), 0.5, 0.001)
	var ext := m.remaining_extent()
	assert_almost_eq(ext.x, 45.0, 0.1, "yaw left dominates")
	assert_almost_eq(ext.y, 0.25, 0.001)
	assert_true(m.advance(0.6))
	assert_eq(m.remaining_extent(), Vector2.ZERO)


func test_snap_ease_is_monotonic_and_ends_exactly() -> void:
	var m := MannequinMotion.make({}, {}, Vector3.ZERO, Vector3.ZERO, 0, 0, 1.0, MannequinMotion.Ease.SNAP)
	var prev := -1.0
	for i in range(11):
		var e := m.eased(i / 10.0)
		assert_gte(e, prev)
		prev = e
	assert_almost_eq(m.eased(1.0), 1.0, 1e-6)


func test_pose_blend_and_delta() -> void:
	var a := MannequinPoses.get_pose("stand")
	var s := MannequinPoses.get_pose("sit")
	var mid := MannequinPoses.blend(a, s, 0.5)
	assert_almost_eq(MannequinPoses.drop(mid), MannequinPoses.drop(s) * 0.5, 1e-5)
	assert_almost_eq(MannequinPoses.max_angle_delta(a, a), 0.0, 1e-6)
	assert_gt(MannequinPoses.max_angle_delta(a, s), 80.0)


func test_leg_angle_places_foot_ahead() -> void:
	var off := 0.2
	var ang := MannequinPoses.leg_angle_for_offset(off)
	assert_lt(ang, 0.0, "forward swing is a negative pitch")
	# rotating the straight leg (pointing down) by that pitch puts the sole `off` ahead (+Z)
	var foot := Basis(Vector3.RIGHT, deg_to_rad(ang)) * Vector3(0, -MannequinPoses.LEG_LENGTH, 0)
	assert_almost_eq(foot.z, off, 0.001)
