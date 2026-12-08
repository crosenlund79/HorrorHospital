extends Node
## Game shell of the ward and the cabin: applies the saved settings, owns the global
## toggles and the pause menu. F1 clean/found-footage rendering, F2 Steam Audio/native
## spatialisation, F3/F4 music quieter/louder, F5 music on/off (all remembered), Esc
## pause (resume, settings, return to the main menu, exit). After the cabin's last shot
## the game returns to the main menu.

const MENU_SCENE := "res://src/menu/main_menu.tscn"
## Mouse sensitivity at a setting of 1.0.
const BASE_SENSITIVITY := 0.0022

@onready var footage: FootagePipeline = $FootagePipeline
@onready var runtime: Node = $ResonanceRuntime

var pause_menu: PauseMenu
var _leaving := false


func _ready() -> void:
	GameSettings.apply(get_tree())
	Input.mouse_mode = KeyboardMode.capture_mode()
	if SpatialEmitter.steam_audio_available():
		print("[UnwrittenMemories] Steam Audio (Nexus Resonance) active. F2 toggles native Godot spatialisation.")
	else:
		push_warning("[UnwrittenMemories] Steam Audio extension NOT loaded: all sources use native Godot stereo panning.")
	apply_scene_settings()
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	add_child(PerformanceOverlay.new())
	pause_menu.settings_changed.connect(apply_scene_settings)
	pause_menu.menu_requested.connect(return_to_menu)
	pause_menu.quit_requested.connect(quit)
	# a controller that drops out mid-game pauses it (reconnecting just works: actions
	# listen to every device)
	Input.joy_connection_changed.connect(func(_device: int, connected: bool):
		if not connected and InputGlyphs.pad and not pause_menu.is_open() and not _leaving:
			pause_menu.open())
	var cinematic := get_node_or_null("Cinematic")
	if cinematic and cinematic.has_signal("finished"):
		cinematic.connect("finished", _after_cabin)
	_fade_in_audio()


## Found footage, spatialisation and mouse sensitivity from the saved settings.
func apply_scene_settings() -> void:
	if footage:
		footage.set_enabled(bool(GameSettings.get_value("game", "found_footage")))
	var steam := bool(GameSettings.get_value("audio", "steam_audio")) and SpatialEmitter.steam_audio_available()
	SpatialEmitter.set_global_backend(get_tree(), SpatialEmitter.Backend.STEAM_AUDIO if steam else SpatialEmitter.Backend.NATIVE)
	var p := get_tree().get_first_node_in_group(&"player")
	if p:
		p.set("mouse_sensitivity", BASE_SENSITIVITY * float(GameSettings.get_value("game", "mouse_sensitivity")))
		p.set("stick_sensitivity", float(GameSettings.get_value("controller", "look_sensitivity")))
		p.set("stick_deadzone", float(GameSettings.get_value("controller", "deadzone")))
		p.set("invert_y", bool(GameSettings.get_value("controller", "invert_y")))
		p.set("key_look_sensitivity", float(GameSettings.get_value("keyboard", "look_sensitivity")))
	Rumble.enabled = bool(GameSettings.get_value("controller", "vibration"))


## Steam sources start before their first occlusion result has settled; a short fade-in of
## the master bus hides that start-up transient.
func _fade_in_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, false)
	var target := db_to_linear(clampf(float(GameSettings.get_value("audio", "master_db")), -60.0, 6.0))
	AudioServer.set_bus_volume_db(bus, -60.0)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.001))), 0.0, target, 2.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_footage"):
		footage.toggle()
		GameSettings.set_value("game", "found_footage", footage.enabled)
		print("[UnwrittenMemories] Rendering: ", "found footage" if footage.enabled else "clean")
	elif event.is_action_pressed("toggle_audio_backend"):
		var next := SpatialEmitter.Backend.NATIVE if SpatialEmitter.current_backend == SpatialEmitter.Backend.STEAM_AUDIO else SpatialEmitter.Backend.STEAM_AUDIO
		if next == SpatialEmitter.Backend.STEAM_AUDIO and not SpatialEmitter.steam_audio_available():
			push_warning("[UnwrittenMemories] Steam Audio unavailable; staying on native.")
			return
		SpatialEmitter.set_global_backend(get_tree(), next)
		GameSettings.set_value("audio", "steam_audio", next == SpatialEmitter.Backend.STEAM_AUDIO)
		print("[UnwrittenMemories] Spatialisation: ", "Steam Audio" if next == SpatialEmitter.Backend.STEAM_AUDIO else "native Godot")
	elif event.is_action_pressed("music_down"):
		print("[UnwrittenMemories] Music level: %.0f dB" % MusicDirector.adjust_level(-MusicDirector.STEP_DB))
	elif event.is_action_pressed("music_up"):
		print("[UnwrittenMemories] Music level: %.0f dB" % MusicDirector.adjust_level(MusicDirector.STEP_DB))
	elif event.is_action_pressed("music_mute"):
		print("[UnwrittenMemories] Music ", "muted" if MusicDirector.toggle_mute() else "on")
	elif event is InputEventMouseButton and event.pressed and not pause_menu.is_open() and not KeyboardMode.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and pause_menu and not pause_menu.is_open():
		Input.mouse_mode = KeyboardMode.capture_mode()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and pause_menu and not _leaving:
		pause_menu.open()


func _after_cabin() -> void:
	await get_tree().create_timer(4.0).timeout
	# (only as the running scene: not when a test has put the cabin inside its own tree)
	if get_tree().current_scene == self:
		return_to_menu()


## Leaves the game for the main menu (Steam Audio is shut down cleanly first).
func return_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().paused = false
	await _shutdown_audio()
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, false)
	AudioServer.set_bus_volume_db(master, float(GameSettings.get_value("audio", "master_db")))
	get_tree().change_scene_to_file(MENU_SCENE)


func quit() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().paused = false
	await _shutdown_audio()
	get_tree().quit()


## Steam Audio players go before the runtime (see [method SpatialEmitter.release_steam]).
## Public so that tests tear the ward down the same way as the game.
func shutdown_audio() -> void:
	await _shutdown_audio()


func _shutdown_audio() -> void:
	SpatialEmitter.release_all_steam(self)
	await get_tree().process_frame
	await get_tree().process_frame
	if runtime and runtime.has_method("prepare_for_shutdown"):
		runtime.call("prepare_for_shutdown")
	await get_tree().process_frame
	await get_tree().process_frame
