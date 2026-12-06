class_name GameSettings
extends RefCounted
## The player's settings, kept in user://settings.cfg (shared with [MusicDirector], which
## stores the music level there itself) and applied at start-up by the menu and the game.
## Audio: master, music, voice levels, subtitles, Steam Audio. Display: window mode,
## V-Sync, 3D render scale, shadow quality. Picture: found footage, mouse sensitivity.

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"audio": {"master_db": 0.0, "music_db": 0.0, "music_muted": false, "voice_db": 0.0, "steam_audio": true},
	"display": {"fullscreen": true, "vsync": true, "render_scale": 1.0, "shadow_quality": 2},
	"game": {"subtitles": true, "found_footage": true, "mouse_sensitivity": 1.0},
	"controller": {"look_sensitivity": 1.0, "deadzone": 0.15, "invert_y": false, "vibration": true},
}

## Set at the start of a new game from the menu: the opening sequence plays only then
## (running the ward scene directly - tests, the editor - starts with full control).
static var new_game := false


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


## Applies the audio levels and the display settings (not the scene-specific ones: found
## footage, Steam Audio and mouse sensitivity are applied by the game scene).
static func apply(tree: SceneTree) -> void:
	_bus_db(&"Master", float(get_value("audio", "master_db")))
	_bus_db(&"Voice", float(get_value("audio", "voice_db")))
	if DisplayServer.get_name() == "headless":
		return
	var fs := bool(get_value("display", "fullscreen"))
	var mode := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("display", "vsync")) else DisplayServer.VSYNC_DISABLED)
	if tree:
		tree.root.scaling_3d_scale = clampf(float(get_value("display", "render_scale")), 0.5, 1.0)
	var q := clampi(int(get_value("display", "shadow_quality")), 0, 3)
	var filt: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q]
	RenderingServer.directional_soft_shadow_filter_set_quality(filt)
	RenderingServer.positional_soft_shadow_filter_set_quality(filt)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][q], true)


static func _bus_db(bus: StringName, db: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, clampf(db, -60.0, 6.0))
		AudioServer.set_bus_mute(i, db <= -59.0)
