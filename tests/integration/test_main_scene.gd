extends GutTest
## Cross-module contracts in the shipped scene: Steam Audio runtime + listener + acoustic
## geometry + emitters, F1/F2 toggles, and a found-footage pipeline that works without
## the environment (perception independent of the room).

var _main: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)


func after_all() -> void:
	SpatialEmitter.set_global_backend(get_tree(), SpatialEmitter.Backend.STEAM_AUDIO)
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func test_steam_audio_runtime_listener_and_geometry() -> void:
	assert_eq(_main.get_node("ResonanceRuntime").get_class(), "ResonanceRuntime")
	var listener := _main.find_child("ResonanceListener", true, false)
	assert_not_null(listener)
	assert_true(listener.get_parent() is Camera3D, "listener follows the camera")
	var room: HospitalRoom = _main.get_node("Room")
	assert_gt(room.acoustic_meshes.size(), 10, "room surfaces registered as Steam Audio geometry")
	assert_eq(room.panes.size(), 32, "every window pane of the ward (the corridor end opens into the children's ward, Op012)")
	var server := Engine.get_singleton("ResonanceServer")
	assert_true(server.call("is_initialized"))
	assert_gt(int(server.call("get_global_triangle_count")), 1000)


func test_glass_and_exterior_materials_are_assigned() -> void:
	var room: HospitalRoom = _main.get_node("Room")
	var glass := room.find_child("glass__RoomA_0", true, false)
	var geo := glass.get_node("Acoustic")
	assert_eq(geo.get("material").resource_path, "res://assets/acoustics/glass.tres")


func test_soundscape_emitters_use_steam_audio() -> void:
	var emitters := get_tree().get_nodes_in_group(SpatialEmitter.GROUP)
	# 7 rain-on-glass, 7 outside rain, 3 wind, 2 drips, 4 scratch, thunder, footsteps, 4 per mannequin
	# (x3 roaming + the staff quarters' crumpled fixture, Operation 006), the Other Presence's
	# voice and footsteps (Operation 008); the children's ward: 6 rain-on-glass, 2 outside rain, wind,
	# 3 drips and the fourth mannequin (Operation 012);
	# AudioDirector loops and one-shots (bulb and fuse-board hum, ambience) come and go
	var fixed := emitters.filter(func(e): return not (String(e.name).begins_with("Loop_") or String(e.name).begins_with("OneShot")))
	assert_eq(fixed.size(), 58)
	for e in emitters:
		assert_eq((e as SpatialEmitter).get_effective_backend(), SpatialEmitter.Backend.STEAM_AUDIO, e.name)


func test_exterior_rain_is_heard_through_the_glass() -> void:
	# From the spawn point in room A, RainOutsideNorth2 is behind room A's window.
	await wait_seconds(1.0)
	var e := _main.get_node("Room/Soundscape/RainOutsideNorth2") as SpatialEmitter
	var out: Dictionary = e.get_steam_player().call("get_outputs")
	assert_lt(float(out["occlusion"]), 0.5, "direct path is blocked by the window")
	var t: Array = out["transmission"]
	assert_almost_eq(float(t[0]), 0.32, 0.01, "low-band transmission of the glass material")
	assert_lt(float(t[2]), float(t[0]), "glass passes less treble than bass")


func test_pane_radiation_reaches_the_room_unfiltered() -> void:
	var e := _main.get_node("Room/Soundscape/RainOnGlassRoomA") as SpatialEmitter
	var out: Dictionary = e.get_steam_player().call("get_outputs")
	assert_almost_eq(float(out["occlusion"]), 1.0, 0.01)


func test_f2_switches_spatialiser_for_every_emitter() -> void:
	var ev := InputEventAction.new()
	ev.action = "toggle_audio_backend"
	ev.pressed = true
	_main._unhandled_input(ev)
	for e in get_tree().get_nodes_in_group(SpatialEmitter.GROUP):
		assert_eq((e as SpatialEmitter).get_effective_backend(), SpatialEmitter.Backend.NATIVE)
	_main._unhandled_input(ev)
	for e in get_tree().get_nodes_in_group(SpatialEmitter.GROUP):
		assert_eq((e as SpatialEmitter).get_effective_backend(), SpatialEmitter.Backend.STEAM_AUDIO)


func test_f1_toggles_found_footage() -> void:
	var footage: FootagePipeline = _main.get_node("FootagePipeline")
	var cam := footage.get_target_camera()
	assert_not_null(cam)
	var ev := InputEventAction.new()
	ev.action = "toggle_footage"
	ev.pressed = true
	var was := footage.enabled
	_main._unhandled_input(ev)
	assert_ne(footage.enabled, was)
	_main._unhandled_input(ev)
	assert_eq(footage.enabled, was)


func test_footage_pipeline_works_without_the_room() -> void:
	var holder := Node3D.new()
	var mount := Node3D.new()
	var cam := Camera3D.new()
	mount.add_child(cam)
	holder.add_child(mount)
	var vp := SubViewport.new()
	vp.add_child(holder)
	var fp := FootagePipeline.new()
	vp.add_child(fp)
	add_child_autofree(vp)
	cam.make_current()
	await wait_process_frames(2)
	fp.set_enabled(true)
	assert_eq(fp.get_target_camera(), cam)
	assert_true(cam.attributes is CameraAttributesPractical)
	assert_true((cam.attributes as CameraAttributesPractical).auto_exposure_enabled)
	fp.set_enabled(false)
	assert_null(cam.attributes)
	assert_eq(cam.transform, Transform3D.IDENTITY)
