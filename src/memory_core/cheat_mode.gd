class_name CheatMode
extends RefCounted
## Settings > Developer & Cheats > Enable Cheat Mode (R001). Information disclosure only:
## turning it on reveals memory metadata on the hallway map and in door prompts, and never
## changes progression, stress or access. Off by default; cached so prompts can ask every
## frame without reading the settings file.

static var _enabled := false
static var _loaded := false


static func enabled() -> bool:
	if not _loaded:
		_loaded = true
		_enabled = bool(GameSettings.get_value("dev", "cheat_mode"))
	return _enabled


static func set_enabled(on: bool) -> void:
	_loaded = true
	_enabled = on
	GameSettings.set_value("dev", "cheat_mode", on)
