class_name GameSettings
extends RefCounted
## The player's settings, kept in user://settings.cfg (shared with [MusicDirector], which
## stores the music level there itself) and applied at start-up by the menu and the game.
## Audio: master, music, voice levels, subtitles, Steam Audio. Display and graphics
## (Operation 009): see [GraphicsSettings]. Picture: found footage, mouse sensitivity.
## Keyboard-only test mode: see [KeyboardMode].

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"audio": {"master_db": 0.0, "music_db": 0.0, "music_muted": false, "voice_db": 0.0, "steam_audio": true},
	"display": {"window_mode": 0, "resolution": "", "vsync": true, "fps_limit": 0, "overlay": false},
	"graphics": {"preset": 3, "render_scale": 1.0, "upscaler": 0, "texture_quality": 2, "shadow_quality": 3, "gi": 3,
		"ao": 3, "volumetric": 3, "mirrors": 3, "reflections": 3, "anti_aliasing": 4, "particles": 2,
		"post_processing": 1, "footage_effects": 1},
	"game": {"subtitles": true, "found_footage": true, "mouse_sensitivity": 1.0},
	"controller": {"look_sensitivity": 1.0, "deadzone": 0.15, "invert_y": false, "vibration": true},
	"keyboard": {"enabled": false, "look_sensitivity": 1.0},
	# R001: Developer & Cheats (Cheat Mode only discloses information, see [CheatMode])
	"dev": {"cheat_mode": false},
}

## Set at the start of a new game from the menu: the opening sequence plays only then
## (running the ward scene directly - tests, the editor - starts with full control).
static var new_game := false
## R001.1: the player held Space during the menu's lake flight (no opening; the game fades
## in at Claire's starting position).
static var intro_skipped := false


static func get_value(section: String, key: String) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	var fallback: Variant = (DEFAULTS.get(section, {}) as Dictionary).get(key)
	return cfg.get_value(section, key, fallback)


static func set_value(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value(section, key, value)
	cfg.save(PATH)


## Applies the audio levels and the display and graphics settings (not the scene-specific
## ones: found footage on/off, Steam Audio and mouse sensitivity are applied by the game scene).
static func apply(tree: SceneTree) -> void:
	_bus_db(&"Master", float(get_value("audio", "master_db")))
	_bus_db(&"Voice", float(get_value("audio", "voice_db")))
	_migrate()
	KeyboardMode.apply()
	GraphicsSettings.apply(tree)


## Settings files from before Operation 009 had a fullscreen switch (now a window mode).
static func _migrate() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not cfg.has_section_key("display", "fullscreen"):
		return
	if not cfg.has_section_key("display", "window_mode"):
		cfg.set_value("display", "window_mode", 0 if bool(cfg.get_value("display", "fullscreen")) else 2)
	cfg.erase_section_key("display", "fullscreen")
	for k in ["render_scale", "shadow_quality"]:
		if cfg.has_section_key("display", k):
			cfg.erase_section_key("display", k)
	cfg.save(PATH)


static func _bus_db(bus: StringName, db: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, clampf(db, -60.0, 6.0))
		AudioServer.set_bus_mute(i, db <= -59.0)
