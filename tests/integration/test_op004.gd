extends GutTest
## Operation 004 basic functional checks: the interaction highlight, the inner monologue
## (once only, subtitles without recordings, waiting out encounters), the opening sequence
## (Operation 013: control taken and given back), settings persistence, the pause menu and the main menu.
## Subjective quality (look, voice, timing) is for playtesting, not for these tests.

var _main: Node
var _settings_backup := ""


func before_all() -> void:
	if FileAccess.file_exists(GameSettings.PATH):
		_settings_backup = FileAccess.get_file_as_string(GameSettings.PATH)
	GameSettings.new_game = true          # this instance plays the opening
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(0.5)


func after_all() -> void:
	if is_instance_valid(_main):
		_main.get_tree().paused = false
		await _main.shutdown_audio()
		_main.queue_free()
	await wait_process_frames(3)
	if _settings_backup != "":
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_string(_settings_backup)
	elif FileAccess.file_exists(GameSettings.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))


func test_a_the_opening_takes_control_then_gives_it_back() -> void:
	# Operation 013: the opening starts in Claire's cabin bathroom and ends in the corridor
	var player: FirstPersonPlayer = _main.get_node("Player")
	var opening: OpeningSequence = _main.get_node("OpeningSequence")
	var mono: Monologue = _main.get_node("Monologue")
	assert_true(opening.running, "a new game starts with the opening")
	assert_false(GameSettings.new_game, "the flag is used up")
	assert_false(player.movement_enabled, "no walking during the opening")
	assert_false(player.look_enabled)
	var bath := _main.get_node_or_null("CabinBathroom") as CabinBathroom
	assert_not_null(bath, "her bathroom stands over the hospital's")
	assert_false((_main.get_node("Room/Mirrors/BathroomMirror") as Node3D).visible, "the hospital's bathroom is hidden")
	assert_lt(player.head.position.y, 1.3, "she starts seated")
	var t := 0.0
	while opening.running and t < 150.0:
		await wait_seconds(0.5)
		t += 0.5
	assert_false(opening.running, "the opening ends")
	assert_true(mono.spoken.has("obs_mirror") and mono.spoken.has("opening_not_cabin"), "both opening lines were said")
	assert_true(player.movement_enabled and player.look_enabled, "full control is back")
	assert_almost_eq(player.look_offset.length(), 0.0, 0.001)
	assert_almost_eq(player.head.position.y, 1.54, 0.01, "standing")
	var at := player.global_position
	assert_true(absf(at.z) < 1.1 and at.x > 0.0 and at.x < 2.2, "she stands in the corridor outside the bathroom: %s" % at)
	assert_false(is_instance_valid(bath), "her bathroom is gone")
	assert_true((_main.get_node("Room/Mirrors/BathroomMirror") as Node3D).visible, "the hospital's bathroom is back")
	assert_false((_main.get_node("Room/Doors/Bath") as Door).is_open(), "the door has swung to behind her")


func test_b_the_monologue_speaks_a_line_once_with_a_subtitle() -> void:
	var mono: Monologue = _main.get_node("Monologue")
	mono.min_gap = 0.0
	assert_true(mono.say("locked_door"))
	var t := 0.0
	while mono.speaking != "locked_door" and t < 3.0:
		await wait_seconds(0.1)
		t += 0.1
	assert_eq(mono.speaking, "locked_door")
	assert_eq(mono.subtitles.label.text, "Locked. Of course it is.", "the subtitle shows without a recording")
	assert_false(mono.say("locked_door"), "never twice")
	while mono.is_speaking() and t < 10.0:
		await wait_seconds(0.2)
		t += 0.2
	assert_false(mono.is_speaking(), "it ends after its estimated duration")
	assert_false(mono.say("no_such_line"))


func test_c_the_monologue_waits_out_an_encounter() -> void:
	var mono: Monologue = _main.get_node("Monologue")
	var ad := AudioDirector.of(_main.get_tree())
	mono.min_gap = 0.0
	ad.encounter_state(true)
	mono.say("crib", {"delay": 0.0})
	await wait_seconds(1.0)
	assert_ne(mono.speaking, "crib", "silent while the encounter runs")
	ad.encounter_state(false)
	await wait_seconds(0.6)
	assert_eq(mono.speaking, "crib", "and speaks once it is over")


func test_d_encounter_cues_are_wired() -> void:
	var mono: Monologue = _main.get_node("Monologue")
	var sink := _main.get_node("Encounters/Sink")
	var connected := false
	for c in sink.get_signal_connection_list("finished"):
		if (c["callable"] as Callable).get_object() == mono:
			connected = true
	assert_true(connected, "the spider line follows the sink encounter")
	assert_eq(String(mono.lines["sink_after"]["text"]), "Seriously... spiders? Why... why those?")


func test_e_the_highlight_marks_what_e_would_use() -> void:
	var player: FirstPersonPlayer = _main.get_node("Player")
	var it: Interactor = player.get_node("Interactor")
	var door: Door = _main.get_node("Room/Doors/RoomA")
	if door.is_open():
		door.close(0.05)
		await wait_seconds(0.4)
	var centre := door.leaf_body.global_transform * Vector3(0.45, 1.1, 0.0)
	var normal := door.leaf_body.global_basis.z.normalized()
	var found := false
	for s: float in [1.0, -1.0]:
		var stand := centre + normal * s * 1.3
		player.global_position = Vector3(stand.x, 0.0, stand.z)
		player.lock_look_at(centre, 0.05)
		await wait_seconds(1.2)
		if it.highlighted() == door:
			found = true
			break
	player.release_look(0.05)
	assert_true(found, "the door in reach and in view is highlighted")
	player.global_position = Vector3(centre.x, 0.0, centre.z) + normal * 5.0
	await wait_seconds(0.8)
	assert_ne(it.highlighted(), door, "not from across the room")


func test_f_settings_are_remembered() -> void:
	GameSettings.set_value("game", "subtitles", false)
	assert_false(bool(GameSettings.get_value("game", "subtitles")))
	GameSettings.set_value("game", "subtitles", true)
	assert_true(bool(GameSettings.get_value("game", "subtitles")))
	assert_eq(int(GameSettings.get_value("display", "fps_limit")), 0, "defaults for unset keys")


func test_g_pause_menu_pauses_and_resumes() -> void:
	var pm: PauseMenu = _main.get("pause_menu")
	assert_not_null(pm)
	pm.open()
	assert_true(_main.get_tree().paused and pm.is_open())
	pm.close()
	assert_false(_main.get_tree().paused or pm.is_open())


func test_h_main_menu_builds_its_options() -> void:
	var menu: Node = load("res://src/menu/main_menu.tscn").instantiate()
	add_child(menu)
	await wait_seconds(0.5)
	var title := menu.find_child("Title", true, false) as Label
	assert_eq(title.text, "Unwritten Memories")
	var opts := menu.find_child("Options", true, false)
	var names := []
	for b in opts.get_children():
		names.append((b as Button).text)
	assert_eq(names, ["New Game", "Continue", "Settings", "Credits", "Exit"])
	assert_true((opts.get_child(1) as Button).disabled, "Continue waits for saving")
	assert_not_null(menu.find_child("Lake", true, false), "the live lake view is there")
	menu.queue_free()
	await wait_process_frames(2)
