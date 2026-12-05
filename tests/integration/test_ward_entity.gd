extends GutTest
## Contracts between the ward (geometry, collision, route graph, mirrors), the player's
## camera and the mannequin: walls block sight, doorways do not, the mannequin never
## moves while watched, and it does move when nobody looks.

var _main: Node
var _player: Node3D
var _m: Mannequin
var _nav: MannequinNav


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	_player = _main.get_node("Player")
	_m = _main.get_node("MannequinFemale")
	_m.brain.stay_chance = 0.0      # moves as soon as its rest is over
	Mannequin.reset_stagger()
	_nav = _main.get_node("Room/MannequinNav")
	await wait_physics_frames(4)


func after_all() -> void:
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func _look(from: Vector3, at: Vector3) -> void:
	# place the player so that its camera (1.6 m above the feet) looks at `at`
	_player.global_position = from - Vector3(0, 1.6, 0)
	var dir := at - from
	var yaw := atan2(-dir.x, -dir.z)
	_player.set("_yaw", yaw)
	_player.get_node("Head").rotation.y = yaw
	_player.get_node("Head/Mount").rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())


func _space() -> PhysicsDirectSpaceState3D:
	return _main.get_node("Room").get_world_3d().direct_space_state


func test_route_graph_is_connected_and_every_anchor_reachable() -> void:
	assert_true(_nav.is_connected_graph())
	assert_gte(_nav.anchors.size(), 12)
	for a in _nav.anchors:
		assert_true(_nav.waypoints.has(a["via"]), "%s via %s" % [a["name"], a["via"]])
		assert_true(MannequinPoses.has_pose(a["pose"]), a["name"])
		assert_false(_nav.path_to_anchor("C0", a).is_empty(), a["name"])


func test_route_legs_are_not_blocked_by_walls() -> void:
	var space := _space()
	var exclude: Array[RID] = [(_player as CollisionObject3D).get_rid()]
	for m in _main.get_tree().get_nodes_in_group(Mannequin.GROUP):
		exclude.append(m.body.get_rid())
	for c in _nav.get_children():
		if not c.has_meta("links"):
			continue
		for other in (c.get_meta("links") as PackedStringArray):
			var a: Vector3 = _nav.waypoints[String(c.name)] + Vector3(0, 0.5, 0)
			var b: Vector3 = _nav.waypoints[other] + Vector3(0, 0.5, 0)
			assert_true(Visibility.line_clear(space, a, b, exclude), "%s -> %s" % [c.name, other])
	for a in _nav.anchors:
		var p: Vector3 = a["approach"] + Vector3(0, 1.0, 0)
		var w: Vector3 = _nav.waypoints[a["via"]] + Vector3(0, 1.0, 0)
		assert_true(Visibility.line_clear(space, w, p, exclude), "%s from %s" % [a["name"], a["via"]])


func test_walls_block_sight_and_doorways_do_not() -> void:
	var space := _space()
	var ex: Array[RID] = []
	# room A interior to the corridor through the wall, and through the open doorway
	assert_false(Visibility.line_clear(space, Vector3(2.6, 1.6, -2.25), Vector3(2.6, 1.2, 0.5), ex), "wall")
	assert_true(Visibility.line_clear(space, Vector3(1.15, 1.6, -2.4), Vector3(1.15, 1.2, 0.5), ex), "doorway")


func test_frozen_while_watched_and_moves_when_unwatched() -> void:
	var idx := _nav.anchor_index("CorridorMid")
	_m._place_at_anchor(_nav.anchors[idx])
	_m.queue.clear()
	_m.current = null
	_m.state = Mannequin.State.RESTING
	_m.brain.settle_chance = 0.0
	_m.brain.primed_settle_chance = 0.0
	_m._apply()
	# watch it from the corridor
	_look(Vector3(-1.0, 1.6, 0.0), _m.global_position + Vector3(0, 1.0, 0))
	await wait_physics_frames(3)
	assert_true(_m.seen_direct, "seen from the corridor")
	_m.dwell = 0.0
	var before := _m.global_transform
	var pose_before := _m.rig.joints["Head"].transform as Transform3D
	await wait_seconds(2.0)
	assert_true(_m.seen_direct)
	assert_eq(_m.global_transform, before, "does not move while watched")
	assert_eq(_m.rig.joints["Head"].transform, pose_before, "not a joint moves")
	# look away (behind a wall, in room A facing the window)
	_look(Vector3(2.6, 1.6, -3.0), Vector3(2.6, 1.6, -6.6))
	await wait_physics_frames(3)
	assert_false(_m.seen_direct, "out of sight")
	await wait_seconds(2.5)
	assert_ne(_m.global_transform, before, "relocates once unobserved")


func test_watched_mid_movement_freezes_on_the_spot() -> void:
	_look(Vector3(2.6, 1.6, -3.0), Vector3(2.6, 1.6, -6.6))
	await wait_physics_frames(2)
	_m.brain.settle_chance = 0.0
	# wait until it is mid-step
	var tries := 0
	while (_m.current == null or _m.current.tag != "swing") and tries < 600:
		await wait_physics_frames(1)
		tries += 1
	assert_not_null(_m.current, "it walks")
	var at := _m.global_position + Vector3(0, 1.0, 0)
	_look(at + Vector3(2.0, 0.6, 0.0).rotated(Vector3.UP, 0.3), at)
	await wait_physics_frames(2)
	if not _m.seen_direct:
		pending("could not place the camera with a clear view of the walking figure")
		return
	var frozen := _m.global_transform
	var foot := (_m.rig.joints["Thigh_L"] as Node3D).transform
	await wait_seconds(1.0)
	assert_eq(_m.global_transform, frozen)
	assert_eq((_m.rig.joints["Thigh_L"] as Node3D).transform, foot)
	assert_lt(_m.current.progress, 1.0, "the movement is left unfinished")


func test_mirror_reports_its_plane_and_renders_when_looked_at() -> void:
	var mirror := _main.get_node("Room/Mirrors/RoomAMirror") as PlanarMirror
	var plane := mirror.get_plane()
	assert_almost_eq((plane["normal"] as Vector3).distance_to(Vector3(1, 0, 0)), 0.0, 0.001)
	_look(Vector3(2.3, 1.6, -3.4), mirror.global_position)
	await wait_process_frames(3)
	assert_true(mirror.is_rendering())
	assert_eq(mirror.viewport.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	_look(Vector3(2.3, 1.6, -3.4), Vector3(4.0, 1.6, -3.4))
	await wait_process_frames(3)
	assert_false(mirror.is_rendering(), "idle when out of view")


func test_seen_in_mirror_is_not_direct_observation() -> void:
	# the camera faces room A's mirror; the figure stands behind the camera, visible only
	# as a reflection
	var idx := _nav.anchor_index("RoomASink")
	_m.queue.clear()
	_m.current = null
	_m._place_at_anchor(_nav.anchors[idx])
	_m.global_position = Vector3(2.4, 0, -3.4)
	_m.yaw = -PI / 2
	_m.state = Mannequin.State.RESTING
	_m.dwell = 999.0
	_m._apply()
	_look(Vector3(1.2, 1.6, -3.75), Vector3(0.09, 1.5, -3.75))
	await wait_physics_frames(3)
	assert_false(_m.seen_direct, "figure itself is out of view")
	assert_true(_m.seen_mirror, "its reflection is in view")
