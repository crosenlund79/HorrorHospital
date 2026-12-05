extends GutTest
## Operation 003 basic functional checks: the player's body (feet on the floor, hands
## that reach and touch), the Carnival Window encounter running end to end, the Burn Ward
## glow's conditions, the end of the prologue at the corridor's end door, and the cabin.
## Subjective quality (look, sound, timing) is for playtesting, not for these tests.

var _main: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)


func after_all() -> void:
	if is_instance_valid(_main):
		if _main.has_node("ResonanceRuntime"):
			_main.get_node("ResonanceRuntime").call("prepare_for_shutdown")
		_main.queue_free()
	await wait_process_frames(3)


func test_body_stands_on_the_floor_under_the_camera() -> void:
	var player: FirstPersonPlayer = _main.get_node("Player")
	var body: PlayerBody = player.get_node("Body")
	await wait_seconds(0.3)
	for f in ["foot_l", "foot_r"]:
		var p := body.bone_position(f)
		assert_almost_eq(p.y, player.global_position.y + 0.09, 0.05, "%s on the floor" % f)
	var head := body.bone_position("head")
	assert_lt(Vector2(head.x - player.camera.global_position.x, head.z - player.camera.global_position.z).length(), 0.25,
			"the head is under the eyes")
	assert_eq(player.camera.cull_mask & PlayerBody.HEAD_LAYER, 0, "first person does not draw the head")


func test_two_bone_ik_reaches_a_target_in_range() -> void:
	var body: PlayerBody = _main.get_node("Player/Body")
	var sk := body.skeleton
	var a: int = body.bone["upperarm_r"]
	var b: int = body.bone["lowerarm_r"]
	var c: int = body.bone["hand_r"]
	var shoulder := sk.get_bone_global_pose(a).origin
	var target := shoulder + Vector3(-0.15, -0.25, 0.35)
	HandReach.two_bone(sk, a, b, c, target, shoulder + Vector3(-0.3, -0.5, 0), sk.get_bone_global_pose(c).basis)
	assert_almost_eq(sk.get_bone_global_pose(c).origin.distance_to(target), 0.0, 0.01)


func test_reaching_a_door_handle_touches_it_and_opens_it() -> void:
	var player: FirstPersonPlayer = _main.get_node("Player")
	var body: PlayerBody = player.get_node("Body")
	var door: Door = _main.get_node("Room/Doors/RoomA")
	if door.is_open():
		door.close(0.05)
		await wait_seconds(0.3)
	var grip := door.get_grip(player, Vector3.ZERO)
	var away: Vector3 = player.global_position - grip.point
	away.y = 0.0
	player.global_position = Vector3(grip.point.x, 0.0, grip.point.z) + away.normalized() * 0.8
	await wait_seconds(0.3)
	var touched := [false]
	assert_true(body.hands.reach(door, grip.point, func(): touched[0] = true; door.interact(player)))
	var t := 0.0
	while not touched[0] and t < 4.0:
		await wait_process_frames(1)
		t += get_process_delta_time()
	await wait_process_frames(2)
	assert_true(touched[0], "the hand reached the handle")
	# the wrist sits a hand's length behind the handle (fingers around it)
	assert_lt(body.bone_position("hand_" + body.hands.side).distance_to(grip.point), 0.15, "the hand is at the handle")
	await wait_seconds(2.0)
	assert_true(door.is_open(), "and the door opened on contact")


func test_carnival_window_runs_and_cleans_up() -> void:
	var enc: CarnivalWindowEncounter = _main.get_node("Encounters/Carnival")
	var player: FirstPersonPlayer = _main.get_node("Player")
	player.global_position = Vector3(-5.9, 0.0, -5.0)
	assert_true(enc.start())
	await wait_seconds(1.0)
	assert_not_null(_main.get_node_or_null("CarnivalLights"), "the far lights are up")
	assert_gt(float(enc.get("_level")), 0.0)
	player.global_position = Vector3(-5.9, 0.0, -6.2)
	await wait_seconds(7.0)
	assert_eq(float(enc.get("_level")), 0.0, "at the window the lights went out")
	assert_eq(enc.runs, 1)


func test_burn_ward_glow_waits_for_the_corridor_and_an_open_door() -> void:
	var glow: BurnWardGlow = _main.get_node("Encounters/BurnWardGlow")
	var player: FirstPersonPlayer = _main.get_node("Player")
	player.global_position = Vector3(-6.0, 0.0, -4.0)
	assert_false(glow._ready_to_glow(), "not from the ward")
	player.global_position = Vector3(4.5, 0.0, 0.0)
	var door: Door = _main.get_node("Room/Doors/RoomB")
	door.open(-1.0, 0.05)
	await wait_seconds(0.2)
	assert_eq(glow._ready_to_glow(), not AudioDirector.of(get_tree()).is_encounter_active())


func test_exit_door_ends_the_prologue() -> void:
	var door: LockedDoor = _main.get_node("Room/Doors/ExitDoor")
	var end: PrologueEnd = _main.get_node("PrologueEnd")
	assert_true(door.opens, "the corridor's end door opens")
	end.next_scene = ""   # keep the test runner's scene
	var master := AudioServer.get_bus_index("Master")
	var vol := AudioServer.get_bus_volume_db(master)
	door.interact(_main.get_node("Player"))
	await wait_seconds(1.5)
	assert_true(end._done)
	assert_gt(end._black.modulate.a, 0.05, "fading to black")
	end.process_mode = Node.PROCESS_MODE_DISABLED
	end.get_child(0).visible = false
	AudioServer.set_bus_volume_db(master, vol)


func test_cabin_scene_has_its_props_and_runs() -> void:
	var cabin: Node = load("res://src/cabin/cabin.tscn").instantiate()
	add_child(cabin)
	await wait_seconds(1.0)
	var room: CabinRoom = cabin.get_node("Room")
	assert_not_null(room.typewriter)
	assert_not_null(room.typebar, "the striking type bar")
	assert_not_null(room.glass)
	assert_eq(room.ice.size(), 2)
	assert_eq(room.panes.size(), 4, "rain-glass panes")
	var cin: CabinCinematic = cabin.get_node("Cinematic")
	assert_true(cin.camera.current)
	assert_eq(cin.camera.cull_mask & PlayerBody.HEAD_LAYER, 0)
	# hands, once sitting up, rest clear of the typewriter
	cin.set("_lift", 1.0)
	await wait_seconds(0.3)
	var body: CabinBody = cabin.get_node("Body")
	var tw := CabinRoom._bounds(room.typewriter).grow(0.02)
	for h in ["hand_l", "hand_r"]:
		var p := body.skeleton.global_transform * body.skeleton.get_bone_global_pose(body.bone[h]).origin
		assert_false(tw.has_point(p), "%s does not touch the typewriter" % h)
	if cabin.has_node("ResonanceRuntime"):
		cabin.get_node("ResonanceRuntime").call("prepare_for_shutdown")
	cabin.queue_free()
	await wait_process_frames(3)
