extends GutTest
## SpatialEmitter: one emitter, two spatialisers (Steam Audio ResonancePlayer and native
## AudioStreamPlayer3D); loops follow the global backend switch (F2).

var _saved_backend: int


func before_each() -> void:
	_saved_backend = SpatialEmitter.current_backend
	SpatialEmitter.current_backend = SpatialEmitter.Backend.STEAM_AUDIO


func after_each() -> void:
	SpatialEmitter.current_backend = _saved_backend


func _make(steam: bool, looping := true) -> SpatialEmitter:
	var e := SpatialEmitter.new()
	e.sounds = PackedStringArray(["rain_glass"])
	e.looping = looping
	if steam:
		e.steam_config = load("res://assets/audio/steam_glass_source.tres")
	add_child_autofree(e)
	return e


func test_steam_audio_extension_is_loaded() -> void:
	assert_true(SpatialEmitter.steam_audio_available(), "Nexus Resonance GDExtension should load")


func test_without_steam_config_uses_native_only() -> void:
	var e := _make(false)
	assert_null(e.get_steam_player())
	assert_not_null(e.get_native_player())
	assert_eq(e.get_effective_backend(), SpatialEmitter.Backend.NATIVE)


func test_with_steam_config_creates_resonance_player() -> void:
	var e := _make(true)
	assert_not_null(e.get_steam_player())
	assert_eq(e.get_steam_player().get_class(), "ResonancePlayer")
	assert_eq(e.get_effective_backend(), SpatialEmitter.Backend.STEAM_AUDIO)
	assert_eq(e.get_native_player().area_mask, SpatialEmitter.NATIVE_AREA_MASK,
			"native player only sees the native reverb zone")
	assert_eq(e.get_steam_player().area_mask, 0, "Steam player must not double up native reverb")


func test_release_steam_frees_the_player_and_falls_back_to_native() -> void:
	var e := _make(true)
	var steam := e.get_steam_player()
	e.play()
	SpatialEmitter.release_all_steam(e.get_parent())
	assert_null(e.get_steam_player())
	assert_false(e.is_playing(), "released emitters are silent")
	assert_eq(e.get_effective_backend(), SpatialEmitter.Backend.NATIVE)
	await wait_process_frames(2)
	assert_false(is_instance_valid(steam), "the Steam player is freed before the scene is")


func test_loop_runs_on_both_players_and_switch_only_changes_which_is_heard() -> void:
	var e := _make(true)
	e.set_backend(SpatialEmitter.Backend.NATIVE)
	e.play()
	var native := e.get_native_player()
	var steam := e.get_steam_player()
	assert_true(native.playing)
	assert_true((steam as Object).get("playing"), "Steam source keeps running while muted")
	assert_true(e.is_audible(native))
	assert_false(e.is_audible(steam))
	assert_eq((steam as Object).get("volume_db"), SpatialEmitter.MUTED_DB)
	e.set_backend(SpatialEmitter.Backend.STEAM_AUDIO)
	assert_true(e.is_audible(steam))
	assert_false(e.is_audible(native))
	assert_eq(native.volume_db, SpatialEmitter.MUTED_DB)
	assert_almost_eq(float((steam as Object).get("volume_db")), e.volume_db, 0.001)
	assert_true(native.playing, "no restart: the muted native loop keeps its position")


func test_one_shot_plays_only_on_active_backend() -> void:
	var e := _make(true, false)
	e.set_sounds(PackedStringArray(["scratch_1"]))
	e.set_backend(SpatialEmitter.Backend.NATIVE)
	e.play()
	assert_true(e.get_native_player().playing)
	assert_false((e.get_steam_player() as Object).get("playing"))


func test_loop_position_is_tracked_and_wraps() -> void:
	var e := _make(false)
	e.play(1.0)
	var len := e.get_native_player().stream.get_length()
	var pos := e.get_loop_position()
	assert_between(pos, 0.0, len)
	assert_almost_eq(pos, 1.0, 0.2)


func test_native_volume_offset_only_applies_to_native() -> void:
	var e := _make(true)
	e.volume_db = 3.0
	e.native_volume_offset_db = -10.0
	assert_eq(e._effective_volume_db(e.get_native_player()), -7.0)
	assert_eq(e._effective_volume_db(e.get_steam_player()), 3.0)


func test_one_shot_picks_from_all_takes() -> void:
	var e := _make(false, false)
	e.set_sounds(PackedStringArray(["scratch_1", "scratch_2", "scratch_3", "scratch_4"]))
	var seen := {}
	for i in range(40):
		e.play()
		seen[e.get_native_player().stream] = true
	assert_gt(seen.size(), 1)


func test_global_backend_reaches_all_emitters() -> void:
	var a := _make(true)
	var b := _make(true)
	SpatialEmitter.set_global_backend(get_tree(), SpatialEmitter.Backend.NATIVE)
	assert_eq(a.get_effective_backend(), SpatialEmitter.Backend.NATIVE)
	assert_eq(b.get_effective_backend(), SpatialEmitter.Backend.NATIVE)
	assert_eq(SpatialEmitter.current_backend, SpatialEmitter.Backend.NATIVE)
