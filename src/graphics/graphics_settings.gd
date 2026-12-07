class_name GraphicsSettings
extends RefCounted
## Operation 009: display and graphics settings, presets and their application.
##
## The values live in [GameSettings]' file (sections "display" and "graphics"). [method apply]
## sets the engine-wide parts (window, frame cap, the root viewport's scaling, anti-aliasing
## and texture filtering, the RenderingServer's shadow, GI, AO, fog and reflection quality)
## and every node in the tree it concerns: each [WorldEnvironment] (its authored effects are
## remembered and switched on or off, never invented), the [PlanarMirror]s, positional lights'
## shadows and the [FootagePipeline]. Nodes that enter the tree later are set as they arrive.
## Everything applies at once while playing except the rendering method (restart).
##
## High is the intended picture (the game as it shipped before Operation 009). Ultra raises
## quality where it shows. Performance turns off real-time GI, SSR, volumetric fog and SSAO,
## keeps only the directional and Claire's own light's shadows, renders at half resolution
## (FSR 1 upscaling), drops mirror reflections to a small image a few times a second and
## lightens the found-footage pass, so that play can be judged on modest hardware.

enum Preset { PERFORMANCE, LOW, MEDIUM, HIGH, ULTRA, CUSTOM }
const PRESET_NAMES := ["Performance", "Low", "Medium", "High", "Ultra", "Custom"]
const PERFORMANCE_NOTE := "Performance Mode significantly reduces visual fidelity and atmospheric effects. This is not the intended visual experience of Unwritten Memories."

enum WindowMode { FULLSCREEN, BORDERLESS, WINDOWED }
const WINDOW_MODE_NAMES := ["Fullscreen", "Borderless", "Windowed"]
const FPS_LIMITS := [0, 30, 60, 120, 144]
const FPS_LIMIT_NAMES := ["Unlimited", "30", "60", "120", "144"]
const RENDERERS := ["forward_plus", "mobile", "gl_compatibility"]
const RENDERER_NAMES := ["Forward+ (intended)", "Mobile", "Compatibility (OpenGL)"]
## Written at runtime and read by the engine at start-up (project setting
## application/config/project_settings_override).
const RENDERER_OVERRIDE := "user://renderer_override.cfg"
const COMMON_RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 900),
	Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1080),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160)]

## The individual settings in the order the menu shows them, with their choices.
const FEATURES := [
	["texture_quality", "Texture quality", ["Low", "Medium", "High", "Ultra"]],
	["shadow_quality", "Shadow quality", ["Minimal", "Low", "Medium", "High", "Ultra"]],
	["gi", "Global illumination", ["Off", "Low", "Medium", "High", "Ultra"]],
	["ao", "Ambient occlusion", ["Off", "Low", "Medium", "High", "Ultra"]],
	["volumetric", "Volumetric fog and lighting", ["Off", "Low", "Medium", "High", "Ultra"]],
	["mirrors", "Mirror quality", ["Minimal", "Low", "Medium", "High", "Ultra"]],
	["reflections", "Surface reflections", ["Off", "Low", "Medium", "High", "Ultra"]],
	["anti_aliasing", "Anti-aliasing", ["Off", "FXAA", "SMAA", "TAA", "MSAA 2x + TAA", "MSAA 4x + TAA"]],
	["particles", "Environmental particles", ["Minimal", "Reduced", "Full"]],
	["post_processing", "Post-processing", ["Minimal", "Standard", "High"]],
	["footage_effects", "Found-footage effects", ["Reduced", "Full"]],
]
const UPSCALER_NAMES := ["Bilinear", "AMD FSR 1.0", "AMD FSR 2.2"]

## Each preset's values (Custom keeps whatever was set).
const PRESETS := [
	{"render_scale": 0.5, "upscaler": 1, "texture_quality": 0, "shadow_quality": 0, "gi": 0, "ao": 0, "volumetric": 0,
		"mirrors": 0, "reflections": 0, "anti_aliasing": 1, "particles": 0, "post_processing": 0, "footage_effects": 0},
	{"render_scale": 0.75, "upscaler": 1, "texture_quality": 1, "shadow_quality": 1, "gi": 1, "ao": 1, "volumetric": 1,
		"mirrors": 1, "reflections": 1, "anti_aliasing": 1, "particles": 1, "post_processing": 1, "footage_effects": 0},
	{"render_scale": 0.9, "upscaler": 1, "texture_quality": 2, "shadow_quality": 2, "gi": 2, "ao": 2, "volumetric": 2,
		"mirrors": 2, "reflections": 2, "anti_aliasing": 3, "particles": 2, "post_processing": 1, "footage_effects": 1},
	{"render_scale": 1.0, "upscaler": 0, "texture_quality": 2, "shadow_quality": 3, "gi": 3, "ao": 3, "volumetric": 3,
		"mirrors": 3, "reflections": 3, "anti_aliasing": 4, "particles": 2, "post_processing": 1, "footage_effects": 1},
	{"render_scale": 1.0, "upscaler": 0, "texture_quality": 3, "shadow_quality": 4, "gi": 4, "ao": 4, "volumetric": 4,
		"mirrors": 4, "reflections": 4, "anti_aliasing": 5, "particles": 2, "post_processing": 2, "footage_effects": 1},
]
const KEYS := ["render_scale", "upscaler", "texture_quality", "shadow_quality", "gi", "ao", "volumetric",
	"mirrors", "reflections", "anti_aliasing", "particles", "post_processing", "footage_effects"]

## Mirror quality levels: reflection texels per metre (scale), longest side, frames between
## updates, MSAA, the reflection's own positional shadows and screen-space effects.
const MIRROR_LEVELS := [
	{"scale": 0.25, "max": 256, "every": 3, "msaa": Viewport.MSAA_DISABLED, "shadow_atlas": 0, "effects": false},
	{"scale": 0.45, "max": 512, "every": 2, "msaa": Viewport.MSAA_DISABLED, "shadow_atlas": 1024, "effects": false},
	{"scale": 0.7, "max": 900, "every": 1, "msaa": Viewport.MSAA_DISABLED, "shadow_atlas": 2048, "effects": true},
	{"scale": 1.0, "max": 1280, "every": 1, "msaa": Viewport.MSAA_2X, "shadow_atlas": 2048, "effects": true},
	{"scale": 1.4, "max": 2048, "every": 1, "msaa": Viewport.MSAA_4X, "shadow_atlas": 4096, "effects": true},
]
## Fraction of particles that encounters emit, per environmental particle level.
const PARTICLE_SCALES := [0.3, 0.6, 1.0]
## Minimal shadows: lamps cast shadows only within this distance of the camera.
const MINIMAL_SHADOW_DISTANCE := 7.0
## Without real-time GI, environments authored with it get this much more ambient light.
const GI_OFF_AMBIENT := 1.35

static var _cur: Dictionary = {}
static var _hooked: SceneTree


# ---------------------------------------------------------------- values

static func get_g(key: String) -> Variant:
	return GameSettings.get_value("graphics", key)


static func values() -> Dictionary:
	var out := {}
	for k in KEYS:
		out[k] = get_g(k)
	return out


static func preset() -> int:
	return int(get_g("preset"))


## Chooses a preset: every individual setting takes its value (not for Custom).
static func set_preset(p: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GameSettings.PATH)
	cfg.set_value("graphics", "preset", p)
	if p >= 0 and p < PRESETS.size():
		for k in PRESETS[p]:
			cfg.set_value("graphics", k, PRESETS[p][k])
	cfg.save(GameSettings.PATH)


## Changes one setting; the preset becomes Custom unless the values still match one.
static func set_feature(key: String, value: Variant) -> void:
	GameSettings.set_value("graphics", key, value)
	GameSettings.set_value("graphics", "preset", matching_preset(values()))


static func matching_preset(v: Dictionary) -> int:
	for i in PRESETS.size():
		var same := true
		for k in PRESETS[i]:
			if not is_equal_approx(float(v.get(k, -1)), float(PRESETS[i][k])):
				same = false
				break
		if same:
			return i
	return Preset.CUSTOM


static func particle_scale() -> float:
	return PARTICLE_SCALES[clampi(int(_val("particles")), 0, PARTICLE_SCALES.size() - 1)]


static func volumetric_enabled() -> bool:
	return int(_val("volumetric")) > 0 and is_forward_plus()


static func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


static func renderer_index() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(RENDERER_OVERRIDE) != OK:
		return 0
	return maxi(0, RENDERERS.find(String(cfg.get_value("rendering", "renderer/rendering_method", RENDERERS[0]))))


## Chooses the rendering method used from the next start (restart required).
static func set_renderer(i: int) -> void:
	if i <= 0:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_OVERRIDE))
		return
	var cfg := ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", RENDERERS[i])
	cfg.save(RENDERER_OVERRIDE)


static func current_renderer_name() -> String:
	var m := RenderingServer.get_current_rendering_method()
	var i := RENDERERS.find(m)
	return (RENDERER_NAMES[i] as String).get_slice(" (", 0) if i >= 0 else m


## Resolutions to offer: common sizes that fit the screen, and the screen's own.
static func resolutions() -> Array[Vector2i]:
	var screen := screen_size()
	var out: Array[Vector2i] = []
	for r in COMMON_RESOLUTIONS:
		if r.x <= screen.x and r.y <= screen.y:
			out.append(r)
	if not out.has(screen):
		out.append(screen)
	out.sort_custom(func(a, b): return a.x * a.y < b.x * b.y)
	return out


static func screen_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## The chosen resolution (the screen's when none is set or it no longer fits).
static func resolution() -> Vector2i:
	var s := String(GameSettings.get_value("display", "resolution"))
	var screen := screen_size()
	var parts := s.split("x")
	if parts.size() == 2:
		var r := Vector2i(int(parts[0]), int(parts[1]))
		if r.x >= 640 and r.y >= 360 and r.x <= screen.x and r.y <= screen.y:
			return r
	return screen


## The 3D image's size before upscaling.
static func internal_resolution(tree: SceneTree) -> Vector2i:
	var size := Vector2(tree.root.size) if tree else Vector2(resolution())
	return Vector2i(size * tree.root.scaling_3d_scale) if tree else Vector2i(size)


# ---------------------------------------------------------------- applying

## Applies every display and graphics setting (engine-wide and to the nodes in the tree).
static func apply(tree: SceneTree) -> void:
	_cur = values()
	_apply_display(tree)
	_apply_globals()
	if tree == null:
		return
	_apply_viewport(tree.root)
	var nodes := tree.root.find_children("*", "", true, false)
	# environments first: the mirrors follow what the world's environment shows
	for n in nodes:
		if n is WorldEnvironment:
			_apply_node(n)
	for n in nodes:
		if not n is WorldEnvironment:
			_apply_node(n)
	if _hooked != tree:
		_hooked = tree
		tree.node_added.connect(_on_node_added)


static func _val(key: String) -> Variant:
	if _cur.is_empty():
		_cur = values()
	return _cur.get(key, (PRESETS[Preset.HIGH] as Dictionary).get(key))


static func _apply_display(tree: SceneTree) -> void:
	Engine.max_fps = int(FPS_LIMITS[clampi(int(GameSettings.get_value("display", "fps_limit")), 0, FPS_LIMITS.size() - 1)])
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(GameSettings.get_value("display", "vsync")) else DisplayServer.VSYNC_DISABLED)
	var wm := clampi(int(GameSettings.get_value("display", "window_mode")), 0, 2)
	var mode: DisplayServer.WindowMode = [DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_WINDOWED][wm]
	var res := resolution()
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		var scr := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(scr)
		var size := Vector2i(mini(res.x, usable.size.x), mini(res.y, usable.size.y))
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


static func _apply_globals() -> void:
	# shadows
	var sq := clampi(int(_val("shadow_quality")), 0, 4)
	var filt: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][sq]
	RenderingServer.directional_soft_shadow_filter_set_quality(filt)
	RenderingServer.positional_soft_shadow_filter_set_quality(filt)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048, 4096, 8192][sq], true)
	# global illumination (SDFGI rays, half resolution) and screen-space indirect light
	var gi := clampi(int(_val("gi")), 0, 4)
	RenderingServer.gi_set_use_half_resolution(gi <= 1)
	RenderingServer.environment_set_sdfgi_ray_count([RenderingServer.ENV_SDFGI_RAY_COUNT_8, RenderingServer.ENV_SDFGI_RAY_COUNT_8,
			RenderingServer.ENV_SDFGI_RAY_COUNT_16, RenderingServer.ENV_SDFGI_RAY_COUNT_32, RenderingServer.ENV_SDFGI_RAY_COUNT_64][gi])
	RenderingServer.environment_set_sdfgi_frames_to_update_light([RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_16_FRAMES,
			RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_8_FRAMES, RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES,
			RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_2_FRAMES, RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_1_FRAME][gi])
	RenderingServer.environment_set_ssil_quality([RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_VERY_LOW,
			RenderingServer.ENV_SSIL_QUALITY_LOW, RenderingServer.ENV_SSIL_QUALITY_HIGH, RenderingServer.ENV_SSIL_QUALITY_ULTRA][gi],
			gi < 4, 0.5, 4, 50.0, 300.0)
	# ambient occlusion
	var ao := clampi(int(_val("ao")), 0, 4)
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW,
			RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH, RenderingServer.ENV_SSAO_QUALITY_ULTRA][ao],
			ao < 4, 0.5, 2, 50.0, 300.0)
	# volumetric fog resolution
	var vf := clampi(int(_val("volumetric")), 0, 4)
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 80, 96, 128][vf], [48, 48, 64, 64, 128][vf])
	RenderingServer.environment_set_volumetric_fog_filter_active(vf >= 2)
	# screen-space reflections
	var rf := clampi(int(_val("reflections")), 0, 4)
	RenderingServer.environment_set_ssr_roughness_quality([RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_DISABLED,
			RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_DISABLED, RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW,
			RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_MEDIUM, RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_HIGH][rf])
	# post-processing
	RenderingServer.environment_glow_set_use_bicubic_upscale(int(_val("post_processing")) >= 2)


static func _apply_viewport(vp: Viewport) -> void:
	var fsr2 := int(_val("upscaler")) == 2 and is_forward_plus()
	var scale := clampf(float(_val("render_scale")), 0.33, 1.0)
	# a lower resolution in a fullscreen mode is rendered (the 3D image) at that size and
	# upscaled: the screen's mode is never changed, the menus stay sharp
	var wm := int(GameSettings.get_value("display", "window_mode"))
	if wm != WindowMode.WINDOWED and DisplayServer.get_name() != "headless":
		var screen := screen_size()
		scale *= clampf(float(resolution().y) / float(maxi(screen.y, 1)), 0.25, 1.0)
	vp.scaling_3d_scale = scale
	var up := int(_val("upscaler"))
	if not is_forward_plus():
		up = 0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else mini(up, 1)
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][up]
	# anti-aliasing (FSR 2 brings its own temporal anti-aliasing)
	var aa := clampi(int(_val("anti_aliasing")), 0, 5)
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED,
			Viewport.MSAA_2X, Viewport.MSAA_4X][aa]
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA,
			Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED][aa]
	vp.use_taa = aa >= 3 and not fsr2 and is_forward_plus()
	# texture filtering and level of detail
	var tq := clampi(int(_val("texture_quality")), 0, 3)
	vp.texture_mipmap_bias = [1.0, 0.5, 0.0, 0.0][tq]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][tq]
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][tq]
	# positional (omni/spot) shadow atlas
	var sq := clampi(int(_val("shadow_quality")), 0, 4)
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 8192, 8192][sq]
	vp.positional_shadow_atlas_16_bits = sq < 4
	vp.use_debanding = int(_val("post_processing")) >= 1


static func _on_node_added(n: Node) -> void:
	if n is WorldEnvironment or n is PlanarMirror or n is Light3D or n is FootagePipeline:
		_apply_node.call_deferred(n)


static func _apply_node(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	if n is WorldEnvironment:
		_apply_environment((n as WorldEnvironment).environment)
	elif n is PlanarMirror:
		(n as PlanarMirror).set_quality(MIRROR_LEVELS[clampi(int(_val("mirrors")), 0, MIRROR_LEVELS.size() - 1)])
	elif n is OmniLight3D or n is SpotLight3D:
		_apply_light_shadow(n as Light3D)
	elif n is FootagePipeline:
		(n as FootagePipeline).set_effects_quality(int(_val("footage_effects")))


## Switches an environment's effects within what it was authored with.
static func _apply_environment(env: Environment) -> void:
	if env == null:
		return
	if not env.has_meta("gfx_authored"):
		env.set_meta("gfx_authored", {
			"sdfgi": env.sdfgi_enabled, "ssil": env.ssil_enabled, "ssao": env.ssao_enabled, "ssr": env.ssr_enabled,
			"ssr_steps": env.ssr_max_steps, "fog": env.volumetric_fog_enabled, "glow": env.glow_enabled,
			"cascades": env.sdfgi_cascades})
	var a: Dictionary = env.get_meta("gfx_authored")
	var gi := int(_val("gi"))
	var rf := int(_val("reflections"))
	# (only what changes is set: re-setting SDFGI, for one, restarts its convergence)
	_set_changed(env, "sdfgi_enabled", bool(a["sdfgi"]) and gi >= 1)
	# without real-time GI the flat ambient light stands in for part of the lost bounce light
	# (scaled relative to the current value: the basement sets its own while Claire is there)
	var mult := GI_OFF_AMBIENT if bool(a["sdfgi"]) and gi < 1 else 1.0
	var was := float(env.get_meta("gfx_ambient", 1.0))
	if not is_equal_approx(mult, was):
		env.ambient_light_energy *= mult / was
		env.set_meta("gfx_ambient", mult)
	_set_changed(env, "sdfgi_cascades", clampi(int(a["cascades"]) + (1 if gi >= 4 else 0), 1, 8))
	_set_changed(env, "ssil_enabled", bool(a["ssil"]) and gi >= 2)
	_set_changed(env, "ssao_enabled", bool(a["ssao"]) and int(_val("ao")) >= 1)
	_set_changed(env, "ssr_enabled", bool(a["ssr"]) and rf >= 1)
	_set_changed(env, "ssr_max_steps", maxi(8, int(float(a["ssr_steps"]) * [0.0, 0.35, 0.65, 1.0, 2.0][rf])))
	_set_changed(env, "volumetric_fog_enabled", bool(a["fog"]) and int(_val("volumetric")) >= 1)
	_set_changed(env, "glow_enabled", bool(a["glow"]) and int(_val("post_processing")) >= 1)


static func _set_changed(o: Object, prop: String, v: Variant) -> void:
	if o.get(prop) != v:
		o.set(prop, v)


## At minimal shadow quality the lamps keep their shadows only close to the camera (they
## fade out within MINIMAL_SHADOW_DISTANCE), so nearby walls still stop their light while
## distant lamps render no shadow maps; Claire's own light always casts shadows. Otherwise
## each light keeps the shadow and distance fade it was authored with.
static func _apply_light_shadow(light: Light3D) -> void:
	if not light.has_meta("gfx_shadow"):
		light.set_meta("gfx_shadow", [light.shadow_enabled, light.distance_fade_enabled,
			light.distance_fade_begin, light.distance_fade_shadow, light.distance_fade_length])
	var a: Array = light.get_meta("gfx_shadow")
	light.shadow_enabled = bool(a[0])
	var players := light.get_tree().get_nodes_in_group(&"player")
	var own := not players.is_empty() and (players[0] as Node).is_ancestor_of(light)
	if int(_val("shadow_quality")) > 0 or own or not bool(a[0]):
		light.distance_fade_enabled = bool(a[1])
		light.distance_fade_begin = float(a[2])
		light.distance_fade_shadow = float(a[3])
		light.distance_fade_length = float(a[4])
		return
	light.distance_fade_enabled = true
	if not bool(a[1]):
		light.distance_fade_begin = 4096.0     # the light itself does not fade
	light.distance_fade_shadow = minf(float(a[3]) if bool(a[1]) else 1e9, MINIMAL_SHADOW_DISTANCE)
	light.distance_fade_length = 2.0
