extends GutTest
## AssetResolver contract (assets/README.md): override precedence, missing and invalid
## fallback, supported formats (PNG graphics; OGG, WAV, MP3 audio), variation sets and
## override-root selection,
## all against an injected temporary override folder.

const FALLBACK_TEXTURE := "wall_albedo"          # res://assets/graphics/template_wall_albedo.jpg
const FALLBACK_AUDIO := "footstep_01"            # res://assets/audio/template_footstep_01.ogg

var _root := ""


func before_each() -> void:
	_root = OS.get_user_data_dir().path_join("test_overrides_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_root.path_join("graphics"))
	DirAccess.make_dir_recursive_absolute(_root.path_join("audio"))


func after_each() -> void:
	for sub in ["graphics", "audio"]:
		var d := _root.path_join(sub)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)
	DirAccess.remove_absolute(_root)


func _write_png(logical: String, color: Color) -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(color)
	assert_eq(img.save_png(_root.path_join("graphics").path_join(logical + ".png")), OK)


func _write_bytes(rel: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(_root.path_join(rel), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _valid_ogg_bytes() -> PackedByteArray:
	# The packaged template source is a real Ogg Vorbis file.
	return FileAccess.get_file_as_bytes("res://assets/audio/template_footstep_02.ogg")


func test_texture_falls_back_to_template_when_no_override() -> void:
	var r := AssetResolver.new(_root)
	var tex := r.get_texture(FALLBACK_TEXTURE)
	assert_not_null(tex)
	assert_eq(tex.resource_path, "res://assets/graphics/template_wall_albedo.jpg")
	assert_null(r.get_texture_override(FALLBACK_TEXTURE))


func test_png_override_takes_precedence() -> void:
	_write_png(FALLBACK_TEXTURE, Color.RED)
	var r := AssetResolver.new(_root)
	var tex := r.get_texture(FALLBACK_TEXTURE)
	assert_true(tex is ImageTexture, "override should be a runtime ImageTexture")
	assert_eq(tex.get_width(), 4)
	assert_almost_eq(tex.get_image().get_pixel(1, 1).r, 1.0, 0.01)
	assert_not_null(r.get_texture_override(FALLBACK_TEXTURE))


func test_invalid_png_override_falls_back() -> void:
	_write_bytes("graphics/%s.png" % FALLBACK_TEXTURE, "not a png".to_utf8_buffer())
	var r := AssetResolver.new(_root)
	var tex := r.get_texture(FALLBACK_TEXTURE)
	assert_eq(tex.resource_path, "res://assets/graphics/template_wall_albedo.jpg")
	assert_null(r.get_texture_override(FALLBACK_TEXTURE))
	# The engine reports the undecodable file (3 errors per load attempt); this is expected.
	assert_engine_error_count(6, "decode errors from the deliberately invalid PNG")


func test_audio_falls_back_to_template_when_no_override() -> void:
	var r := AssetResolver.new(_root)
	var s := r.get_audio(FALLBACK_AUDIO)
	assert_not_null(s)
	assert_eq(s.resource_path, "res://assets/audio/template_footstep_01.ogg")


func test_ogg_override_takes_precedence() -> void:
	var bytes := _valid_ogg_bytes()
	assert_gt(bytes.size(), 0, "template OGG source must be readable for this test")
	_write_bytes("audio/%s.ogg" % FALLBACK_AUDIO, bytes)
	var r := AssetResolver.new(_root)
	var s := r.get_audio(FALLBACK_AUDIO)
	assert_true(s is AudioStreamOggVorbis)
	assert_eq(s.resource_path, "", "override is loaded at runtime, not from res://")
	assert_gt(s.get_length(), 0.0)


func test_invalid_ogg_override_falls_back() -> void:
	_write_bytes("audio/%s.ogg" % FALLBACK_AUDIO, "garbage".to_utf8_buffer())
	var r := AssetResolver.new(_root)
	var s := r.get_audio(FALLBACK_AUDIO)
	assert_eq(s.resource_path, "res://assets/audio/template_footstep_01.ogg")
	assert_engine_error_count(1, "decode error from the deliberately invalid OGG")


func test_unsupported_override_extension_is_ignored() -> void:
	_write_bytes("graphics/%s.bmp" % FALLBACK_TEXTURE, PackedByteArray([1, 2, 3]))
	var r := AssetResolver.new(_root)
	assert_eq(r.get_texture(FALLBACK_TEXTURE).resource_path, "res://assets/graphics/template_wall_albedo.jpg")


func test_unknown_name_returns_null() -> void:
	var r := AssetResolver.new(_root)
	assert_null(r.get_texture("does_not_exist"))
	assert_null(r.get_audio("does_not_exist"))


func test_results_are_cached_for_the_session() -> void:
	var r := AssetResolver.new(_root)
	var first := r.get_texture(FALLBACK_TEXTURE)
	_write_png(FALLBACK_TEXTURE, Color.BLUE)   # appears later: no hot reload
	assert_same(r.get_texture(FALLBACK_TEXTURE), first)


func test_injected_override_root_is_used() -> void:
	assert_eq(AssetResolver.new(_root).override_root, _root)


func test_default_override_root_in_development_is_project_custom() -> void:
	# Tests run from the project (not an exported template build).
	assert_eq(AssetResolver.default_override_root(), ProjectSettings.globalize_path("res://custom"))


func test_logical_name_from_template_path() -> void:
	assert_eq(AssetResolver.logical_name_from_path("res://assets/graphics/template_linen_albedo.jpg"), "linen_albedo")
	assert_eq(AssetResolver.logical_name_from_path("res://assets/models/wall_clock/textures/foo.jpg"), "")


# ---- Operation 002: variation sets and WAV/MP3

func _write_wav(rel: String, seconds := 0.2) -> void:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(int(22050 * seconds) * 2)
	for i in range(0, data.size(), 2):
		data.encode_s16(i, int(sin(i * 0.05) * 8000.0))
	w.data = data
	assert_eq(w.save_to_wav(_root.path_join(rel)), OK)


func test_packaged_variation_set_is_found_in_number_order() -> void:
	var r := AssetResolver.new(_root)
	var set := r.get_audio_set("mannequin_creak")
	assert_eq(set.size(), 6)
	assert_eq(set[0].resource_path, "res://assets/audio/template_mannequin_creak_1.ogg")
	assert_eq(r.get_audio_set("footstep").size(), 25)


func test_missing_sound_gives_an_empty_set() -> void:
	assert_eq(AssetResolver.new(_root).get_audio_set("no_such_sound").size(), 0)


func test_wav_override_loads_at_runtime() -> void:
	_write_wav("audio/door_open.wav")
	var set := AssetResolver.new(_root).get_audio_set("door_open")
	assert_eq(set.size(), 1)
	assert_true(set[0] is AudioStreamWAV)
	assert_gt(set[0].get_length(), 0.1)


func test_user_variations_any_count_and_single_file() -> void:
	_write_wav("audio/door_close_1.wav")
	_write_wav("audio/door_close_2.wav")
	_write_wav("audio/door_close_7.wav")
	_write_wav("audio/door_closed.wav")       # a different sound, not a variation
	_write_wav("audio/door_close_x.wav")      # not a numbered variation
	assert_eq(AssetResolver.new(_root).get_audio_set("door_close").size(), 3)


func test_numbered_override_replaces_one_packaged_variation() -> void:
	_write_bytes("audio/mannequin_creak_2.ogg", _valid_ogg_bytes())
	var set := AssetResolver.new(_root).get_audio_set("mannequin_creak")
	assert_eq(set.size(), 6)
	assert_eq(set[1].resource_path, "", "variation 2 comes from the user file")
	assert_eq(set[0].resource_path, "res://assets/audio/template_mannequin_creak_1.ogg")


func test_unnumbered_override_replaces_the_whole_packaged_set() -> void:
	_write_wav("audio/mannequin_creak.wav")
	var set := AssetResolver.new(_root).get_audio_set("mannequin_creak")
	assert_eq(set.size(), 1)
	assert_true(set[0] is AudioStreamWAV)
