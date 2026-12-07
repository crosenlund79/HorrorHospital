extends GutTest
## Operation 009 (graphics settings): basic checks of the presets and of their application
## to the shipped scene. The look and the speed of each preset are judged on a GPU.

var _main: Node
var _saved := PackedByteArray()


func before_all() -> void:
	if FileAccess.file_exists(GameSettings.PATH):
		_saved = FileAccess.get_file_as_bytes(GameSettings.PATH)
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)


func after_all() -> void:
	GraphicsSettings.set_preset(GraphicsSettings.Preset.HIGH)
	GameSettings.apply(get_tree())
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)
	if _saved.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	else:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_buffer(_saved)
		f.close()


func test_every_preset_sets_every_setting_and_is_recognised() -> void:
	for p in GraphicsSettings.PRESETS.size():
		assert_eq(GraphicsSettings.PRESETS[p].keys().size(), GraphicsSettings.KEYS.size(), "preset %d" % p)
		GraphicsSettings.set_preset(p)
		assert_eq(GraphicsSettings.preset(), p)
		assert_eq(GraphicsSettings.matching_preset(GraphicsSettings.values()), p)


func test_one_change_makes_the_preset_custom() -> void:
	GraphicsSettings.set_preset(GraphicsSettings.Preset.HIGH)
	GraphicsSettings.set_feature("ao", 1)
	assert_eq(GraphicsSettings.preset(), GraphicsSettings.Preset.CUSTOM)
	GraphicsSettings.set_feature("ao", 3)
	assert_eq(GraphicsSettings.preset(), GraphicsSettings.Preset.HIGH)


func test_performance_is_below_low_everywhere() -> void:
	var perf: Dictionary = GraphicsSettings.PRESETS[GraphicsSettings.Preset.PERFORMANCE]
	var low: Dictionary = GraphicsSettings.PRESETS[GraphicsSettings.Preset.LOW]
	assert_lt(float(perf["render_scale"]), float(low["render_scale"]))
	for k in ["texture_quality", "shadow_quality", "gi", "ao", "volumetric", "mirrors", "reflections", "particles", "post_processing"]:
		assert_lt(int(perf[k]), int(low[k]), k)


func test_performance_turns_the_expensive_effects_off_in_the_scene_and_high_restores_them() -> void:
	GraphicsSettings.set_preset(GraphicsSettings.Preset.PERFORMANCE)
	GameSettings.apply(get_tree())
	await wait_process_frames(2)
	var envs := _environments()
	assert_gt(envs.size(), 0)
	for env in envs:
		assert_false(env.sdfgi_enabled)
		assert_false(env.ssao_enabled)
		assert_false(env.ssr_enabled)
		assert_false(env.volumetric_fog_enabled)
	assert_lte(get_tree().root.scaling_3d_scale, 0.501)
	var mirrors := get_tree().get_nodes_in_group(&"mirrors")
	for m in mirrors:
		if m is PlanarMirror and (m as PlanarMirror).viewport:
			assert_lte(maxi(m.viewport.size.x, m.viewport.size.y), 256)
	GraphicsSettings.set_preset(GraphicsSettings.Preset.HIGH)
	GameSettings.apply(get_tree())
	await wait_process_frames(2)
	var any_sdfgi := false
	for env in envs:
		var a: Dictionary = env.get_meta("gfx_authored")
		assert_eq(env.sdfgi_enabled, bool(a["sdfgi"]))
		assert_eq(env.volumetric_fog_enabled, bool(a["fog"]))
		any_sdfgi = any_sdfgi or env.sdfgi_enabled
	assert_true(any_sdfgi, "High keeps the authored real-time GI")


func _environments() -> Array[Environment]:
	var out: Array[Environment] = []
	for n in _main.find_children("*", "WorldEnvironment", true, false):
		var env := (n as WorldEnvironment).environment
		if env and env.has_meta("gfx_authored"):
			out.append(env)
	return out
