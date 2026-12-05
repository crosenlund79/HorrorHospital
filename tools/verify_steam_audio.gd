extends SceneTree
## Runtime check of the Steam Audio integration (not a quality judgement).
## Usage: godot --path . --script tools/verify_steam_audio.gd
## Loads the main scene, lets the simulation settle, then prints the Steam Audio
## engine state and each emitter's simulation readback (occlusion / transmission /
## distance attenuation), and checks that F2-style backend switching swaps players.

func _init() -> void:
	change_scene_to_file("res://src/app/main.tscn")
	_run()


func _run() -> void:
	await create_timer(4.0).timeout
	var ok := true
	var server := Engine.get_singleton("ResonanceServer") if Engine.has_singleton("ResonanceServer") else null
	print("steam_audio_available=", SpatialEmitter.steam_audio_available())
	if server:
		print("server initialized=", server.call("is_initialized"), " simulating=", server.call("is_simulating"),
				" triangles=", server.call("get_global_triangle_count"),
				" output_ready=", server.call("is_spatial_audio_output_ready"))
		ok = ok and server.call("is_initialized") and server.call("get_global_triangle_count") > 0
	else:
		print("ResonanceServer singleton missing")
		ok = false
	var room = current_scene.get_node("Room")
	print("acoustic meshes=", room.acoustic_meshes.size())
	# Start the event emitters so every source has a live simulation handle.
	current_scene.get_node("Room/Storm").call("strike", 0.5)
	for scratches in current_scene.get_node("Room/Soundscape").get_children():
		if scratches is GlassScratches:
			scratches.call("_on_timeout")
	current_scene.get_node("Player").call("_step")
	var mannequin := current_scene.get_node_or_null("MannequinFemale")
	if mannequin:
		for cue in ["step", "creak", "friction", "settle"]:
			mannequin.call("_cue", cue)
	await create_timer(1.5).timeout
	for e in get_nodes_in_group(SpatialEmitter.GROUP):
		var emitter := e as SpatialEmitter
		var sp := emitter.get_steam_player()
		var out: Dictionary = sp.call("get_outputs") if sp else {}
		var line := "%-14s backend=%s steam_playing=%s native_playing=%s" % [
			emitter.name, "steam" if emitter.get_effective_backend() == SpatialEmitter.Backend.STEAM_AUDIO else "native",
			(sp as Object).get("playing") if sp else false, emitter.get_native_player().playing]
		if out.has("occlusion"):
			line += " occl=%.2f trans=%s dist=%.3f" % [out["occlusion"], str(out["transmission"]), out.get("distance_attenuation", -1.0)]
		print(line)
	# Backend switch: every loop's native player becomes the audible one, and back.
	SpatialEmitter.set_global_backend(self, SpatialEmitter.Backend.NATIVE)
	await create_timer(0.3).timeout
	var native_ok := true
	for e in get_nodes_in_group(SpatialEmitter.GROUP):
		var emitter := e as SpatialEmitter
		if emitter.looping and (not emitter.is_audible(emitter.get_native_player()) or emitter.is_audible(emitter.get_steam_player())):
			native_ok = false
	SpatialEmitter.set_global_backend(self, SpatialEmitter.Backend.STEAM_AUDIO)
	await create_timer(0.3).timeout
	var steam_ok := true
	for e in get_nodes_in_group(SpatialEmitter.GROUP):
		var emitter := e as SpatialEmitter
		if emitter.looping and (emitter.is_audible(emitter.get_native_player()) or not emitter.is_audible(emitter.get_steam_player())):
			steam_ok = false
	print("switch_to_native_ok=", native_ok, " switch_back_ok=", steam_ok)
	ok = ok and native_ok and steam_ok
	print("VERIFY ", "PASS" if ok else "FAIL")
	current_scene.get_node("ResonanceRuntime").call("prepare_for_shutdown")
	quit(0 if ok else 1)
