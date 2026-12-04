extends Node
## Application shell: launches straight into the room and owns the global toggles.
## F1 clean/found-footage rendering, F2 Steam Audio/native spatialisation, Esc quit.

@onready var footage: FootagePipeline = $FootagePipeline
@onready var runtime: Node = $ResonanceRuntime

var _quitting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if SpatialEmitter.steam_audio_available():
		print("[Operation000] Steam Audio (Nexus Resonance) active. F2 toggles native Godot spatialisation.")
	else:
		push_warning("[Operation000] Steam Audio extension NOT loaded: all sources use native Godot stereo panning.")
	SpatialEmitter.set_global_backend(get_tree(), SpatialEmitter.Backend.STEAM_AUDIO)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):
		quit()
	elif event.is_action_pressed("toggle_footage"):
		footage.toggle()
		print("[Operation000] Rendering: ", "found footage" if footage.enabled else "clean")
	elif event.is_action_pressed("toggle_audio_backend"):
		var next := SpatialEmitter.Backend.NATIVE if SpatialEmitter.current_backend == SpatialEmitter.Backend.STEAM_AUDIO else SpatialEmitter.Backend.STEAM_AUDIO
		if next == SpatialEmitter.Backend.STEAM_AUDIO and not SpatialEmitter.steam_audio_available():
			push_warning("[Operation000] Steam Audio unavailable; staying on native.")
			return
		SpatialEmitter.set_global_backend(get_tree(), next)
		print("[Operation000] Spatialisation: ", "Steam Audio" if next == SpatialEmitter.Backend.STEAM_AUDIO else "native Godot")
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
