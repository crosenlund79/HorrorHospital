extends GutTest
## Operation 002 contracts in the shipped scene: doors and the mannequin route graph,
## the master fuse and pull-cord switches, the three mannequin variants (fingers,
## scripted control, detachable head, ragdoll), the event system and missing audio.

var _main: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)


func after_all() -> void:
	if _main.has_node("ResonanceRuntime"):
		_main.get_node("ResonanceRuntime").call("prepare_for_shutdown")
	_main.queue_free()
	await wait_process_frames(3)


func test_closing_a_door_blocks_its_doorway_for_the_mannequins() -> void:
	var nav: MannequinNav = _main.get_node("Room/MannequinNav")
	var door: Door = _main.get_node("Room/Doors/RoomA")
	assert_true(door.is_open())
	assert_false(nav.is_blocked("DRoomA"))
	door.close(0.05)
	await wait_seconds(0.3)
	assert_false(door.is_open())
	assert_true(nav.is_blocked("DRoomA"))
	assert_true(nav.route("C4", "A1").is_empty(), "no route into a closed room")
	door.open(-1.0, 0.05)
	await wait_seconds(0.3)
	assert_false(nav.is_blocked("DRoomA"))
	assert_false(nav.route("C4", "A1").is_empty())


func test_both_ward_leaves_must_close_to_block() -> void:
	var nav: MannequinNav = _main.get_node("Room/MannequinNav")
	var l: Door = _main.get_node("Room/Doors/WardL")
	var r: Door = _main.get_node("Room/Doors/WardR")
	l.close(0.05)
	await wait_seconds(0.3)
	assert_eq(nav.is_blocked("DWard"), not r.is_open())
	r.close(0.05)
	await wait_seconds(0.3)
	assert_true(nav.is_blocked("DWard"))
	l.open(-1.0, 0.05)
	await wait_seconds(0.3)
	assert_false(nav.is_blocked("DWard"))


func test_fuse_cuts_every_bulb_and_switches_keep_their_state() -> void:
	var grid := PowerGrid.of(get_tree())
	var a: HangingBulb = _main.get_node("Room/Electric/BulbCorridor0")
	var b: HangingBulb = _main.get_node("Room/Electric/BulbCorridor1")
	assert_eq(get_tree().get_nodes_in_group(HangingBulb.GROUP).size(), 10)
	a.interact(null)
	assert_true(a.is_lit())
	assert_false(b.is_lit())
	_main.get_node("Room/Electric/FuseBox").interact(null)
	assert_false(grid.powered)
	assert_false(a.is_lit(), "no power, no light")
	assert_true(a.switched_on, "the switch keeps its state")
	_main.get_node("Room/Electric/FuseBox").interact(null)
	assert_true(a.is_lit(), "comes back on with the power")
	assert_false(b.is_lit())
	a.interact(null)


func test_three_variants_with_fingers_and_sizes() -> void:
	var heights := {}
	for n in ["MannequinMale", "MannequinFemale", "MannequinChild"]:
		var m: Mannequin = _main.get_node(n)
		assert_eq(m.rig.joints.size(), MannequinPoses.JOINTS.size(), n)
		assert_eq(m.rig.fingers.size(), 20, n + ": 4 fingers + thumb, 2 segments, 2 hands")
		heights[m.variant] = m.rig.leg_scale
	assert_gt(heights["male"], heights["female"])
	assert_lt(heights["child"], 0.75)


func test_scripted_pose_head_and_collapse() -> void:
	var m: Mannequin = _main.get_node("MannequinChild")
	m.place_scripted(Vector3(-2.0, 0, 0.0), 0.0, "child_reach")
	assert_true(m.scripted)
	var before: Vector3 = m.global_position
	await wait_seconds(0.5)
	assert_eq(m.global_position, before, "holds still while scripted")
	var h := m.detach_head(Vector3(0, 0.5, 0.5))
	assert_not_null(h)
	assert_false((m.rig.joints["Head"] as Node3D).visible)
	m.collapse(Vector3(0, -3, 0))
	assert_true(m.collapsed)
	await wait_seconds(2.0)
	assert_lt(h.global_position.y, 0.4, "the head fell")
	m.restore()
	assert_false(m.is_broken())
	assert_false(m.scripted)


func test_event_context_runs_steps_together_and_tolerates_missing_audio() -> void:
	var ctx := EventContext.new(_main)
	var t0 := Time.get_ticks_msec()
	await ctx.all([ctx.wait.bind(0.3), ctx.wait.bind(0.3), ctx.wait.bind(0.3)])
	var ms := Time.get_ticks_msec() - t0
	assert_lt(ms, 800, "simultaneous, not sequential")
	assert_null(ctx.sound("no_such_sound_anywhere", Vector3.ZERO))
	assert_null(ctx.layer("no_such_sound_anywhere"))


func test_encounters_run_once() -> void:
	var enc: Encounter = _main.get_node("Encounters/BurnWard")
	enc.duration = 0.1
	assert_true(enc.start())
	assert_false(enc.start(), "already running")
	await wait_seconds(5.0)
	assert_false(enc.running)
	assert_false(enc.start(), "once per session")
