extends SceneTree
## R002 essential functional checks of the six first memories (not part of the game or its
## export).   godot --headless --path . -s tools/r002_check.gd
## Each memory is entered from the real hub, completed through its own interactions (the
## developer phases only stand in for walking, balancing and swimming), its result processed
## (outcome, items, access, information, the recognition answer and the origin), and Claire
## returned to the hallway with Steam Audio in order. Also: the origin reveal itself, the
## F10 developer tools gated by Cheat Mode, a failure raising stress, M001's scripted fall
## not counting as a failure, and the lighter refusing to burn in the Sound Room.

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
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func in_hallway() -> bool:
	return game.hallway != null and is_instance_valid(game.hallway) and game.module == null and not game.is_busy()


func in_memory(id: int) -> bool:
	return game.module != null and game.module.context.memory_id == id and not game.is_busy()


func usable(prompt_start: String) -> MemoryInteractable:
	if game.module == null:
		return null
	for n in game.module.find_children("*", "MemoryInteractable", true, false):
		if (n as MemoryInteractable).prompt.begins_with(prompt_start):
			return n
	return null


func use(prompt_start: String) -> bool:
	var u := usable(prompt_start)
	if u == null:
		print("       (no usable '%s')" % prompt_start)
		return false
	u.interact(game._player)
	return true


func through_exit() -> void:
	var p: MemoryPortal = game.module.get("_exit")
	game._player.global_position = p.global_position + p.global_basis.z * 0.1
	await wait(0.3)


func enter(id: int, limit := 20.0) -> bool:
	game.enter_memory(id)
	await until(in_memory.bind(id), limit)
	ok(in_memory(id), "entered #%d %s" % [id, game.registry.get_definition(id).internal_name])
	return in_memory(id)


func acoustics_ok(where: String) -> void:
	var a := game.acoustics
	var env: Node = game.module if game.module else game.hallway
	var stray := 0
	var inside := 0
	for n in root.find_children("*", "", true, false):
		if SteamAudioLifecycle.is_geometry(n):
			if env and env.is_ancestor_of(n):
				inside += 1
			else:
				stray += 1
	ok(a.active() and not a.suspended and a.pending() == 0 and a.registered(env) == inside and stray == 0,
		"Steam Audio %s: active, %d geometry nodes for this environment only (stray %d)" % [where, inside, stray])


func passed_with(id: int, origin: String, answer: String) -> void:
	await until(in_hallway, 30.0)
	ok(in_hallway(), "#%d: back in the hallway" % id)
	ok(game.state.outcomes.get(id) == "pass", "#%d passed (%s)" % [id, game.state.outcomes.get(id)])
	var o: Dictionary = game.state.origins.get(id, {})
	ok(o.get("origin", "") == origin and o.get("answer", "") == answer,
		"#%d origin revealed '%s', answered '%s' (%s)" % [id, origin, answer, o])
	acoustics_ok("after #%d" % id)


func _run() -> void:
	print("R002 functional checks")
	GameSettings.new_game = false
	CheatMode.set_enabled(false)
	OriginReveal.auto_answer = "yes"
	game = (load("res://src/hall/hall_game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	await until(in_hallway, 10.0)
	await until(func(): return game.acoustics.registered(game.hallway) > 0, 10.0)
	ok(game.registry.size() == 18, "18 memories registered (got %d)" % game.registry.size())
	for id in [4716, 4718, 5213, 5224, 6012, 6017]:
		var d := game.registry.get_definition(id)
		ok(d != null and d.origin_name() != "" and d.reveal_text != "" and ResourceLoader.exists(d.scene_path),
			"#%d registered with an origin and a reveal (%s)" % [id, d.internal_name if d else "?"])
		ok(game.state.elevations.any(func(e): return e.door_memories.has(id)), "#%d has a door on an elevation" % id)

	# ---- developer tools only with Cheat Mode
	var f10 := InputEventKey.new()
	f10.physical_keycode = KEY_F10
	f10.pressed = true
	game.dev._input(f10)
	ok(not game.dev.is_open(), "F10 does nothing while Cheat Mode is off")
	CheatMode.set_enabled(true)
	game.dev._input(f10)
	ok(game.dev.is_open(), "F10 opens the developer tools with Cheat Mode on")
	CheatMode.set_enabled(false)
	await wait(0.2)
	ok(not game.dev.is_open(), "the developer tools close when Cheat Mode is turned off")
	game._player.movement_enabled = true
	game._player.look_enabled = true

	# ---- the reveal itself (UI driven: an answer, the object, continue)
	OriginReveal.auto_answer = ""
	game.dev_test_reveal("fictional", "manuscript")
	var holder := [null]
	await until(func():
		for n in root.find_children("*", "CanvasLayer", true, false):
			if n is OriginReveal:
				holder[0] = n
		return holder[0] != null and not (holder[0] as Node).find_children("*", "Button", true, false).is_empty(), 8.0)
	var rv: OriginReveal = holder[0]
	ok(rv != null, "the origin reveal appears")
	if rv:
		var buttons := rv.find_children("*", "Button", true, false)
		ok(buttons.size() == 3, "the recognition question offers three answers")
		(buttons[2] as Button).pressed.emit()
		await until(func(): return rv._can_continue, 20.0)
		ok(rv._can_continue and rv._answer == "unsure", "the object and the origin were shown after the answer")
		rv._continued = true
		await until(func(): return not is_instance_valid(holder[0]) or not (holder[0] as Node).is_inside_tree(), 6.0)
		ok(not game.is_busy(), "the test reveal closed and recorded nothing (%s)" % [game.state.origins])
	OriginReveal.auto_answer = "yes"

	# ---- M001 #4716 The Balancing Act
	var d1 := game.hallway.door_of(4716)
	d1.interact(game._player)
	await until(func(): return not d1.busy, 8.0)
	if await enter(4716):
		var m = game.module
		ok(game._player.get_node("Head/Mount/Camera3D").far > 1000.0, "M001: the camera sees down to the forest")
		game.dev_phase("Reveal the drop")
		await wait(3.0)
		ok(m.revealed, "M001: the floor fell away a third of the way across")
		game.dev_phase("Scripted fall (not a failure)")
		await wait(12.0)
		ok(in_memory(4716) and not m.is_finished(), "M001: the scripted fall cut to black and put her back, not a failure")
		game.dev_phase("Reach the far platform")
		await wait(1.0)
		ok(use("Take the pen"), "M001: the pen on the far platform")
		OriginReveal.auto_answer = "no"
		await passed_with(4716, "personal", "no")
		ok(game.state.items.has("fountain_pen"), "M001: item fountain_pen")
		ok(game._player.get_node("Head/Mount/Camera3D").far < 200.0, "M001: the camera's range restored")
		var signs := game.hallway.find_children("*", "Label3D", true, false).filter(func(l): return l.text == "PERSONAL")
		ok(not signs.is_empty(), "the hallway's blank sign now reads PERSONAL")
		OriginReveal.auto_answer = "yes"

	# ---- M002 #4718 The Spider Room (needs the pen)
	var door := game.hallway.door_of(4718)
	door.interact(game._player)
	await until(func(): return not door.busy, 8.0)
	ok(not door.locked, "#4718 opens with the fountain pen")
	if await enter(4718):
		var m = game.module
		game.dev_phase("Stage 1: drains and walls")
		await wait(2.0)
		game.dev_phase("Stage 2: under the furniture")
		await wait(2.0)
		ok(m.stage >= 2, "M002: the infestation escalates (stage %d)" % m.stage)
		game.dev_phase("Reach in")
		await until(func(): return m.has_tin, 25.0)
		ok(m.has_tin, "M002: reached into the nest for the tin")
		await wait(2.0)
		ok(game._player.movement_enabled, "M002: Claire's controls back after reaching in")
		await through_exit()
		await passed_with(4718, "personal", "yes")
		ok(game.state.items.has("red_tin"), "M002: item red_tin")

	# ---- M003 #5213 The Fitting Room
	if await enter(5213):
		var m = game.module
		ok(use("Read the order book"), "M003: the order book")
		await wait(1.0)
		for k in 3:
			game.dev_phase("Turn the next correct figure")
			await wait(2.5)
		ok(m.turned >= 3, "M003: three clue figures turned (%d)" % m.turned)
		await until(func(): return m.solved, 10.0)
		ok(m.solved, "M003: solved - correct turns held")
		await through_exit()
		await passed_with(5213, "fictional", "yes")
		ok(game.state.granted.has(5224), "M003: access granted to #5224")

	# ---- M004 #5224 The Burn Room (unlocked by M003)
	ok(game.state.can_access(5224), "#5224 accessible after M003")
	if await enter(5224):
		var m = game.module
		ok(use("Read the report"), "M004: the report")
		game.dev_phase("Wrong order (refuse)")
		await until(func(): return m._done.is_empty(), 25.0)
		await wait(2.0)
		ok(not m.solved and m._done.is_empty(), "M004: a wrong order is refused and everything goes back")
		ok(use("Light the heater"), "M004: light the heater")
		await wait(1.5)
		ok(use("Take the typed pages"), "M004: take the pages")
		await wait(1.0)
		ok(use("Lay the pages"), "M004: lay them on the heater")
		await wait(1.5)
		ok(use("Close the door"), "M004: close the door")
		await until(func(): return m.solved, 10.0)
		ok(m.solved, "M004: the order matches the report: the room burns")
		await wait(26.0)
		await through_exit()
		await passed_with(5224, "fictional", "yes")
		ok(game.state.recovered.has("the_fire_report"), "M004: information the_fire_report")

	# ---- M005 #6012 The Pump Room: first a failure (breath), then the way through
	var stress0 := game.state.stress
	if await enter(6012):
		game.dev_phase("Run out of breath")
		await until(in_hallway, 20.0)
		ok(game.state.outcomes.get(6012) == "fail" and game.state.stress > stress0, "M005: out of breath fails the memory and raises stress (%.2f -> %.2f), no death" % [stress0, game.state.stress])
	if await enter(6012):
		var m = game.module
		game.dev_phase("Shut the door, start the water")
		await wait(5.0)
		ok(m.door_shut and m._rising, "M005: the door slammed and the water rises")
		ok(use("Open the tool locker"), "M005: the locker")
		await wait(1.0)
		use("Take the wrench")
		await wait(0.5)
		ok(m.has_wrench, "M005: the wrench")
		for k in 6:
			if m.grate_open:
				break
			m._grate_it.interact(game._player)
			await wait(1.4)
		await wait(1.0)
		ok(m.grate_open, "M005: four bolts out, the grate up")
		game._player.global_position = Vector3(7.8, 2.85, -20.6)
		await wait(1.0)
		await through_exit()
		await passed_with(6012, "personal", "yes")
		ok(game.state.granted.has(6017), "M005: access granted to #6017")

	# ---- M006 #6017 The Sound Room
	if await enter(6017):
		var m = game.module
		acoustics_ok("in the maze")
		var lighters := game._player.find_children("*", "Lighter", true, false)
		if not lighters.is_empty():
			(lighters[0] as Lighter).ignite()
			await wait(3.0)
			ok(not (lighters[0] as Lighter).lit, "M006: the lighter will not stay lit")
		game.dev_phase("Children running")
		game.dev_phase("Voices behind the wall")
		await wait(1.0)
		ok(not m._carriers.is_empty(), "M006: a moving source walks the maze")
		ok(m._signals.size() == 3, "M006: three sounds in three dead ends")
		for s in m._signals:
			(s["it"] as MemoryInteractable).interact(game._player)
			await wait(1.0)
		ok(m.silenced == 3, "M006: all three silenced")
		await until(func(): return m.solved, 10.0)
		ok(m.solved, "M006: the far door opened")
		await through_exit()
		await passed_with(6017, "fictional", "yes")

	# ---- developer restart / return
	CheatMode.set_enabled(true)
	if await enter(6017):
		game.dev_restart()
		await until(in_memory.bind(6017), 20.0)
		ok(in_memory(6017) and game.module.silenced == 0, "Restart memory: #6017 again from its entry")
		game.dev_return()
		await until(in_hallway, 20.0)
		ok(in_hallway(), "Return to hallway")
	CheatMode.set_enabled(false)
	print(game.state.dump())
	print("R002 checks: %d passed, %d failed" % [checks - failures, failures])
	await game._shutdown_audio()
	quit(1 if failures > 0 else 0)
