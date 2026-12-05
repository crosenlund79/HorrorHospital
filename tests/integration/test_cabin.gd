extends GutTest
## Operation 003 cabin (End of Prologue): the scene loads on its own, as it does after the
## ward, with its props, the rain-glass panes, the head not drawn and the hands clear of
## the typewriter. Look, sound and timing are for playtesting.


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
