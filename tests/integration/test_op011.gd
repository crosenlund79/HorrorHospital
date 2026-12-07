extends GutTest
## Operation 011 (content expansion): the locked room, the red candles, the Temptation
## and sanity in the shipped scene. Basic functional checks only; the encounters are
## tuned by playing.

var _main: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.5)


func after_all() -> void:
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func test_every_new_sound_resolves() -> void:
	for s in ["lr_knock_claire", "lr_knock_inside", "lr_scratch_inside", "lr_drag_furniture", "lr_hammer",
			"lr_voice_go_away", "cnd_heavy_impact", "cnd_impact_sub", "cnd_ignite", "tmp_roll_glass",
			"tmp_roll_pen", "tmp_pickup_pills", "tmp_pickup_pen", "tmp_pickup_paper"]:
		assert_ne(AudioDirector.resolve(s), "", s)


func test_locked_room_never_repeats_an_answer_back_to_back() -> void:
	var lr := LockedRoom.of(get_tree())
	assert_not_null(lr)
	lr.reset()
	var last := -1
	for i in 40:
		var r := lr.choose(i)
		assert_true(r >= 0 and r < LockedRoom.Response.size())
		if r != LockedRoom.Response.SILENCE:
			assert_ne(r, last, "repeat at %d" % i)
		last = r
		lr.history.append(r)
		lr.sequences += 1
	lr.reset()


func test_locked_room_answers_a_knock_with_sound_behind_the_door() -> void:
	var lr := LockedRoom.of(get_tree())
	lr.reset()
	var got := []
	lr.responded.connect(func(k): got.append(k))
	lr.forced = LockedRoom.Response.SCRATCH
	lr.knock_pattern(PackedFloat64Array([0.0, 0.4]))
	await wait_seconds(12.0)
	assert_eq(got, [LockedRoom.Response.SCRATCH])
	lr.reset()


func test_candles_place_in_a_room_and_light() -> void:
	var rc := get_tree().get_first_node_in_group(&"red_candles_encounter") as RedCandles
	assert_not_null(rc)
	rc.force_stage(1)
	assert_eq(rc.stage, 1)
	var c: RedCandle = rc.candles[-1]
	assert_true(c.is_lit())
	assert_ne(RedCandles.room_at(c.global_position), "")
	rc.force_stage(2)
	assert_eq(rc.candles.size(), 2)
	assert_ne(RedCandles.room_at(rc.candles[0].global_position), RedCandles.room_at(rc.candles[1].global_position))


func test_collecting_restores_sanity() -> void:
	var s := Sanity.of(get_tree())
	var t := Temptation.of(get_tree())
	assert_not_null(s)
	assert_not_null(t)
	await wait_physics_frames(3)
	assert_gt(t.items().size(), 0, "objects lie about from the start")
	s.set_value(40.0)
	var c := t.spawn_stationary("pills", true)
	assert_not_null(c)
	c.collect()
	assert_almost_eq(s.value, 40.0 + float(t.cfg["reward_pills"]), 0.2)


func test_a_mover_rolls_along_its_route_and_rests() -> void:
	var t := Temptation.of(get_tree())
	var c := t.spawn_mover(false, true)
	assert_not_null(c, "a pursuit with an open way exists")
	if c == null:
		return
	var start := c.global_position
	var keep: float = t.cfg["wait_distance"]
	t.cfg["wait_distance"] = 1000.0
	c.state = Collectible.State.ROLLING
	c.speed_override = 4.0
	var rested := []
	c.rested.connect(func(_x): rested.append(true))
	await wait_seconds(8.0)
	t.cfg["wait_distance"] = keep
	assert_gt(c.global_position.distance_to(start), 1.0)
	assert_eq(rested.size(), 1, "came to rest at the end of its route")


func test_dev_scares_run_without_errors() -> void:
	var t := Temptation.of(get_tree())
	for v in ["breath", "bulb"]:
		assert_true(t.force_scare(v), v)
		await wait_seconds(0.2)
		while t._scare.running:
			await wait_seconds(0.5)
