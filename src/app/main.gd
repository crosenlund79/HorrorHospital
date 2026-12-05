extends Node
## Application shell: launches straight into the ward and owns the global toggles.
## F1 clean/found-footage rendering, F2 Steam Audio/native spatialisation, F3/F4 music
## quieter/louder, F5 music on/off, Esc quit.

@onready var footage: FootagePipeline = $FootagePipeline
@onready var runtime: Node = $ResonanceRuntime

var _quitting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if SpatialEmitter.steam_audio_available():
		print("[UnwrittenMemories] Steam Audio (Nexus Resonance) active. F2 toggles native Godot spatialisation.")
	else:
		push_warning("[UnwrittenMemories] Steam Audio extension NOT loaded: all sources use native Godot stereo panning.")
	SpatialEmitter.set_global_backend(get_tree(), SpatialEmitter.Backend.STEAM_AUDIO)
	_fade_in_audio()


## Steam sources start before their first occlusion result has settled; a short fade-in of
## the master bus hides that start-up transient.
func _fade_in_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, -60.0)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.001))), 0.0, 1.0, 2.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):
		quit()
	elif event.is_action_pressed("toggle_footage"):
		footage.toggle()
		print("[UnwrittenMemories] Rendering: ", "found footage" if footage.enabled else "clean")
	elif event.is_action_pressed("toggle_audio_backend"):
		var next := SpatialEmitter.Backend.NATIVE if SpatialEmitter.current_backend == SpatialEmitter.Backend.STEAM_AUDIO else SpatialEmitter.Backend.STEAM_AUDIO
		if next == SpatialEmitter.Backend.STEAM_AUDIO and not SpatialEmitter.steam_audio_available():
			push_warning("[UnwrittenMemories] Steam Audio unavailable; staying on native.")
			return
		SpatialEmitter.set_global_backend(get_tree(), next)
		print("[UnwrittenMemories] Spatialisation: ", "Steam Audio" if next == SpatialEmitter.Backend.STEAM_AUDIO else "native Godot")
	elif event.is_action_pressed("music_down"):
		print("[UnwrittenMemories] Music level: %.0f dB" % MusicDirector.adjust_level(-MusicDirector.STEP_DB))
	elif event.is_action_pressed("music_up"):
		print("[UnwrittenMemories] Music level: %.0f dB" % MusicDirector.adjust_level(MusicDirector.STEP_DB))
	elif event.is_action_pressed("music_mute"):
		print("[UnwrittenMemories] Music ", "muted" if MusicDirector.toggle_mute() else "on")
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func quit() -> void:
	if _quitting:
		return
	_quitting = true
	if runtime and runtime.has_method("prepare_for_shutdown"):
		runtime.call("prepare_for_shutdown")
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
