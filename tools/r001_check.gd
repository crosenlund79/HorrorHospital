extends SceneTree
## R001 basic functional checks of the Hall of Memories (not part of the game or its export).
##   godot --headless --path . -s tools/r001_check.gd
## Drives the real hub scene: Cheat Mode metadata without loading memory scenes, knocking
## and access, threaded loading, entering and leaving memories, result processing (once),
## item rewards, access grants, a Wrong Turn clue, pass and fail, ascent (staircase, ladder),
## descent through a Wrong Turn room, persistence across transitions, reshuffling, losing.

var game: MemoryGame
var failures := 0
var checks := 0


func _initialize() -> void:
	_run()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(cond: Callable, limit := 20.0) -> bool:
	var t := 0.0
	while t < limit:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0
	return cond.call()


func scene_loaded(id: int) -> bool:
	var def := game.registry.get_definition(id)
	return ResourceLoader.has_cached(def.scene_path)


func in_hallway() -> bool:
	return game.hallway != null and is_instance_valid(game.hallway) and game.module == null and not game.is_busy()


func in_memory(id: int) -> bool:
	return game.module != null and game.module.context.memory_id == id and not game.is_busy()


func knock(id: int) -> void:
	var d := game.hallway.door_of(id)
	d.interact(game._player)
	await until(func(): return not d.busy, 8.0)


func usable(prompt_start: String) -> MemoryInteractable:
	for n in game.module.find_children("*", "MemoryInteractable", true, false):
		if (n as MemoryInteractable).prompt.begins_with(prompt_start):
			return n
	return null


func walk_into_exit() -> void:
	var portals := game.module.find_children("Portal", "MemoryPortal", true, false)
	var p: MemoryPortal = portals[portals.size() - 1]
	game._player.global_position = p.global_position + p.global_basis.z * 0.1
	await wait(0.2)


func _run() -> void:
	print("R001 functional checks")
	CheatMode.set_enabled(false)
	var packed: PackedScene = load("res://src/hall/hall_game.tscn")
	game = packed.instantiate()
	root.add_child(game)
	current_scene = game
	await until(in_hallway, 10.0)
	ok(in_hallway(), "hub starts in the elevation 1 hallway")
	ok(game.registry.size() == 12, "12 memories registered (got %d)" % game.registry.size())
	ok(game.state.elevations.size() == 3, "3 elevations")
	ok(game.world.get_child_count() == 1, "one environment under World")
	var loaded_any := false
	for id in game.registry.ids():
		loaded_any = loaded_any or scene_loaded(id)
	ok(not loaded_any, "no memory scene loaded at start")
	# Cheat Mode: metadata only
	ok(game.hallway.cheat_prompt(4714) == "", "no privileged info with Cheat Mode off")
	CheatMode.set_enabled(true)
	await wait(0.1)
	var cp := game.hallway.cheat_prompt(4714)
	ok(cp.contains("Wrong Turn") and cp.contains("Loose Boards"), "Cheat Mode prompt shows name and type")
	ok(game.hallway.map.data.get("cheat", false), "Cheat Mode map shows metadata")
	loaded_any = false
	for id in game.registry.ids():
		loaded_any = loaded_any or scene_loaded(id)
	ok(not loaded_any, "Cheat Mode revealed info without loading any memory scene")
	ok(not game.state.can_access(4713) and game.state.unlocked.is_empty(), "Cheat Mode changed no access")
	CheatMode.set_enabled(false)
	await wait(0.1)
	ok(game.hallway.door_of(4711).interaction_prompt() == "Knock", "prompt back to plain 'Knock' when Cheat Mode is off")
	ok(not game.hallway.map.data.get("cheat", true), "map back to the mystery")

	# 4713 needs the brass key: knocking does not open it
	await knock(4713)
	ok(game.hallway.door_of(4713).locked, "#4713 stays locked without the brass key")
	ok(not scene_loaded(4713), "#4713's scene not loaded on a denied knock")

	# 4712: knock -> click -> background load -> enter -> right bell -> pass, brass key
	await knock(4712)
	ok(not game.hallway.door_of(4712).locked, "#4712 clicked open after the knock")
	ok(game._requested.has(game.registry.get_definition(4712).scene_path) or scene_loaded(4712), "#4712 loading started on the knock")
	game.enter_memory(4712)
	await until(in_memory.bind(4712), 10.0)
	ok(in_memory(4712), "entered #4712")
	ok(game.hallway == null and game.world.get_child_count() == 1, "hallway unloaded, one environment active")
	usable("Ring the bell (IV)").interact(game._player)
	await until(in_hallway, 12.0)
	ok(game.state.items.has("brass_key"), "item reward: brass key")
	ok(game.state.outcomes.get(4712) == "pass", "#4712 passed")
	var by_door := game._player.global_position.distance_to(game.hallway.outside_transform(4712).origin) < 0.5
	ok(by_door, "Claire placed outside #4712's door")
	ok(not game.state.can_access(4712), "a passed memory stays shut")

	# a failed memory: the nine o'clock clock entered directly (developer path), wrong bell
	var stress0 := game.state.stress
	game.enter_memory(6001)
	await until(in_memory.bind(6001), 10.0)
	usable("Ring the bell (VI)").interact(game._player)
	await until(in_hallway, 12.0)
	ok(game.state.outcomes.get(6001) == "fail", "#6001 failed")
	ok(game.state.stress > stress0 + 0.2, "a failed memory raised stress (%.2f -> %.2f)" % [stress0, game.state.stress])

	# 4713 with the key: read the page -> clue reveals the Wrong Turn room
	await knock(4713)
	ok(not game.hallway.door_of(4713).locked, "#4713 opens with the brass key")
	game.enter_memory(4713)
	await until(in_memory.bind(4713), 10.0)
	usable("Try the cabinet").interact(game._player)
	await wait(1.8)
	var page := usable("Read the page")
	ok(page != null, "the cabinet opened")
	if page:
		page.interact(game._player)
	await walk_into_exit()
	await until(in_hallway, 12.0)
	ok(game.state.clues.has("wrong_turn:1:4714"), "clue identifies the Wrong Turn room #4714")

	# 4711 (a whole hospital floor behind one door): gather the fragments, leave -> grants #4715
	await knock(4711)
	game.enter_memory(4711)
	await until(in_memory.bind(4711), 30.0)
	ok(in_memory(4711), "entered the multi-room memory #4711 (the old ward)")
	for u in game.module.find_children("*", "MemoryInteractable", true, false):
		(u as MemoryInteractable).interact(game._player)
	await wait(0.3)
	await walk_into_exit()
	await until(in_hallway, 15.0)
	ok(game.state.granted.has(4715), "#4711 granted access to #4715")

	# double application guard
	var r := MemoryResult.new()
	r.memory_id = 4712
	r.outcome = MemoryResult.Outcome.FAIL
	r.visit = 1
	var before := game.state.stress
	game.state.apply_result(r)
	ok(is_equal_approx(before, game.state.stress), "an already processed result is not applied again")

	# Wrong Turn on the lowest elevation: safe return to the same hallway
	await knock(4714)
	game.enter_memory(4714)
	await until(in_memory.bind(4714), 10.0)
	game._player.global_position = Vector3(0, 0.05, -0.4)
	await until(in_hallway, 12.0)
	ok(game.state.elevation == 1 and game.state.outcomes.get(4714) == "fail", "Wrong Turn on elevation 1: back in the same hallway")

	# Goal room: staircase (walked: Claire is put on the stairs and walks up)
	await knock(4715)
	game.enter_memory(4715)
	await until(in_memory.bind(4715), 10.0)
	game._player.global_position = Vector3(0, 2.4, -2.2)
	game._player.set_yaw(0.0)
	Input.action_press("move_forward")
	await until(func(): return game.state.elevation == 2 and in_hallway(), 15.0)
	Input.action_release("move_forward")
	ok(game.state.elevation == 2, "ascended to elevation 2 by the staircase")
	ok(game.hallway.doors.size() == 4, "elevation 2 hallway built (4 doors)")
	ok(game.state.items.has("brass_key") and game.state.clues.size() == 1, "items and clues persist across elevations")

	# elevation 2: 5203 forced pass (developer action) -> grants 5211; ladder
	await knock(5203)
	game.enter_memory(5203)
	await until(in_memory.bind(5203), 10.0)
	game.dev_force(5203, MemoryResult.Outcome.PASS)
	await until(in_hallway, 12.0)
	ok(game.state.granted.has(5211), "#5203 (forced pass) granted #5211")
	await knock(5211)
	game.enter_memory(5211)
	await until(in_memory.bind(5211), 10.0)
	usable("Climb the ladder").interact(game._player)
	await until(func(): return game.state.elevation == 3 and in_hallway(), 20.0)
	ok(game.state.elevation == 3, "ascended to elevation 3 by the ladder")

	# elevation 3: Wrong Turn -> fall back to elevation 2
	await knock(6004)
	game.enter_memory(6004)
	await until(in_memory.bind(6004), 10.0)
	game._player.global_position = Vector3(0, 0.05, -0.4)
	await until(func(): return game.state.elevation == 2 and in_hallway(), 15.0)
	ok(game.state.elevation == 2, "Wrong Turn on elevation 3 dropped Claire to elevation 2")
	ok(game.state.passed.has(4712) and game.state.items.has("brass_key"), "progression kept after the fall")

	# reshuffle policy on revisiting
	var e1: PackedInt32Array = game.state.doors(1).duplicate()
	game.state.reshuffle = MemoryGameState.Reshuffle.SHUFFLE_ALL
	game.dev_set_elevation(1)
	await until(func(): return game.state.elevation == 1 and in_hallway(), 10.0)
	var e1b: PackedInt32Array = game.state.doors(1)
	var same_set := Array(e1).duplicate()
	same_set.sort()
	var b2 := Array(e1b).duplicate()
	b2.sort()
	ok(same_set == b2, "shuffled doors keep the same memories (%s -> %s)" % [e1, e1b])
	ok(game.hallway.door_of(4711) != null, "hallway rebuilt with the shuffled assignment")

	# losing state
	game.dev_set_stress(0.95)
	game.enter_memory(6001)
	await until(in_memory.bind(6001), 10.0)
	game.dev_force(6001, MemoryResult.Outcome.FAIL)
	await wait(2.0)
	ok(game.state.lost, "maximum stress gives the provisional losing state")

	print("R001 checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures > 0 else 0)
