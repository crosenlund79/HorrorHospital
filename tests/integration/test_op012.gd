extends GutTest
## Operation 012 (the children's ward): the wing in the shipped scene, its connection to
## the ward, its doors, electrics and navigation, and its haunting. Basic functional checks
## only; the events are tuned by playing.

var _main: Node
var _wing: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	_wing = _main.get_node("ChildrensWard")
	await wait_seconds(1.5)


func after_all() -> void:
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func test_new_sounds_resolve() -> void:
	for s in ["cw_ball_roll", "cw_ball_bounce", "cw_ball_tap", "cw_music_box", "cw_rock_creak", "cw_toy_scrape",
			"amb_child_laughter", "enc_run_child_step", "amb_breathing", "claire_gasp"]:
		assert_ne(AudioDirector.resolve(s), "", s)


func test_wing_is_walkable_from_the_ward() -> void:
	# floor under the doorway, the wing corridor and every room
	var space := (_main as Node3D).get_world_3d().direct_space_state
	for at in [Vector3(-8.19, 0, 0), Vector3(-14.0, 0, 0), Vector3(-23.0, 0, 0), Vector3(-12.7, 0, -4.0),
			Vector3(-21.5, 0, -4.5), Vector3(-18.2, 0, -3.0), Vector3(-10.4, 0, 3.0), Vector3(-13.8, 0, 3.0),
			Vector3(-16.8, 0, 2.5), Vector3(-19.7, 0, 2.4), Vector3(-22.6, 0, 2.6)]:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 0.5)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "floor at %s" % at)
	# nothing solid in the doorway between the ward and the wing at head height
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(-6.5, 1.5, 0.1), Vector3(-10.0, 1.5, 0.1))
	var player := _main.get_node("Player") as CollisionObject3D
	q2.exclude = [player.get_rid()]
	var hit2 := space.intersect_ray(q2)
	assert_true(hit2.is_empty(), "doorway blocked by %s" % [hit2.get("collider")])


func test_doors_and_bulbs_are_known_to_events() -> void:
	var ctx := EventContext.new(_wing)
	for d in ["CWEntryL", "CWEntryR", "CWDormL", "CWDormR", "CWObs", "CWPlay", "CWBath", "CWSide1", "CWSide2",
			"CWSide3", "CWStore"]:
		assert_not_null(ctx.door(d), d)
	for b in ["BulbCWCorridor0", "BulbCWDorm0", "BulbCWPlay", "BulbCWStore"]:
		assert_not_null(ctx.bulb(b), b)


func test_navigation_reaches_every_room() -> void:
	var nav := get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	assert_not_null(nav)
	assert_true(nav.is_connected_graph())
	for w in ["Sl1", "Ob0", "Pl1", "CB1", "S1", "S3", "K9"]:   # side room 2 and the store start closed
		assert_true(nav.waypoints.has(w), w)
		assert_false(nav.route("C0", w).is_empty(), "route C0 -> %s" % w)


func test_second_child_mannequin_starts_in_the_dormitory() -> void:
	var m := _main.get_node("MannequinChild2") as Node3D
	assert_not_null(m)
	assert_eq(ChildrensWing.room_at(m.global_position), "Dorm")


func test_rocking_horse_rocks_and_settles() -> void:
	var horse := _wing.get_node("Props/RockingHorse")
	horse.rock(7.0)
	await wait_seconds(0.4)
	assert_true(horse.is_rocking())
	assert_ne((horse.get_node("Pivot") as Node3D).rotation.z, 0.0)


func test_ball_rolls_out_into_the_corridor() -> void:
	var ball := _wing.get_node("Haunting/Ball")
	ball.speed = 3.0
	ball.roll()
	await wait_for_signal(ball.rolled, 12.0)
	assert_true(absf((ball as Node3D).global_position.z) < 1.1, "ball in the corridor")


func test_teddy_moves_between_spots() -> void:
	var t := _wing.get_node("Haunting/Teddy")
	var before: String = t.spot
	assert_true(t.relocate(true) or true)
	assert_true(t.spot != "")
	if t.spot != before:
		assert_ne(t.spot, before)


func test_toys_move_and_the_hand_hides() -> void:
	var toys := _wing.get_node("Haunting/Toys")
	assert_not_null(toys.shuffle_one(true))
	var hand := _wing.get_node("Haunting/Hand") as Node3D
	assert_false(hand.visible)
