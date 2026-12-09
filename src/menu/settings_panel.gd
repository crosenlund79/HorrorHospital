class_name SettingsPanel
extends VBoxContainer
## Settings, shared by the main menu and the pause menu. Every change is saved at once
## ([GameSettings]) and applied: audio levels, display and graphics here ([GraphicsSettings],
## Operation 009), the in-game ones (found footage, spatialisation, mouse) by whoever
## listens to [signal changed]. A change of window mode or resolution must be confirmed
## within [constant CONFIRM_SECONDS] seconds or it is undone.

signal changed
signal closed

const CONFIRM_SECONDS := 15

var _grid: GridContainer
## Graphics controls, kept to show a preset's values when one is chosen.
var _features: Dictionary = {}      # key -> OptionButton
var _preset: OptionButton
var _perf_note: Label
var _scale: HSlider
var _scale_label: Label
var _upscaler: OptionButton
var _window_mode: OptionButton
var _resolution: OptionButton
var _confirm: PanelContainer
var _confirm_label: Label
var _confirm_left := 0.0
var _confirm_undo: Dictionary = {}
var _keep: Button
var _updating := false


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	add_child(MenuStyle.heading("Settings"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(620, 0)
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 36)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	_section("Sound")
	_slider("Master volume", "audio", "master_db", -40.0, 6.0, true)
	_slider("Music volume", "audio", "music_db", -40.0, 12.0, true, func(v): MusicDirector.set_level(v))
	_check("Music", "audio", "music_muted", true, func(muted): _music_mute(muted))
	_slider("Voice volume", "audio", "voice_db", -40.0, 6.0, true)
	_check("Subtitles", "game", "subtitles")
	_check("Steam Audio (binaural, occlusion)", "audio", "steam_audio")
	_build_display()
	_build_graphics()
	_section("Controls")
	_slider("Mouse sensitivity", "game", "mouse_sensitivity", 0.3, 2.5, false)
	_section("Controller")
	_slider("Look sensitivity", "controller", "look_sensitivity", 0.3, 2.5, false)
	_slider("Stick deadzone", "controller", "deadzone", 0.05, 0.4, false)
	_check("Invert vertical look", "controller", "invert_y")
	_check("Vibration", "controller", "vibration")
	_section("Keyboard-only test mode")
	_check("Keyboard-only test mode (arrow keys look, Q viewfinder, C camera)", "keyboard", "enabled")
	_slider("Keyboard look sensitivity", "keyboard", "look_sensitivity", 0.3, 2.5, false)
	# R001: information disclosure only; the developer actions are on F10 in the Hall of Memories
	_section("Developer & Cheats")
	_check("Enable Cheat Mode (memory information; F10 developer tools)", "dev", "cheat_mode", false, func(on): CheatMode.set_enabled(on))
	_label("Developer actions: F10 in the Hall of Memories")
	_grid.add_child(Control.new())

	var back := MenuStyle.option("Back", 24)
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	_build_confirm()


func focus_first() -> void:
	for c in _grid.get_children():
		if c is Control and (c as Control).focus_mode != Control.FOCUS_NONE:
			(c as Control).grab_focus()
			return


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", MenuStyle.ACCENT)
	_grid.add_child(l)
	_grid.add_child(Control.new())


func _label(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	_grid.add_child(l)


func _slider(text: String, section: String, key: String, lo: float, hi: float, is_db: bool, extra := Callable()) -> void:
	_label(text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.5 if is_db else 0.05
	s.custom_minimum_size = Vector2(240, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = float(GameSettings.get_value(section, key))
	s.value_changed.connect(func(v: float):
		if extra.is_valid():
			extra.call(v)
		else:
			GameSettings.set_value(section, key, v)
		_apply())
	_grid.add_child(s)


func _check(text: String, section: String, key: String, inverted := false, extra := Callable()) -> void:
	var c := CheckButton.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 20)
	var v := bool(GameSettings.get_value(section, key))
	c.button_pressed = (not v) if inverted else v
	c.toggled.connect(func(on: bool):
		var value := (not on) if inverted else on
		GameSettings.set_value(section, key, value)
		if extra.is_valid():
			extra.call(value)
		_apply())
	_grid.add_child(c)
	_grid.add_child(Control.new())


func _choice(text: String, section: String, key: String, items: Array) -> void:
	_label(text)
	var o := OptionButton.new()
	for it in items:
		o.add_item(String(it))
	o.select(clampi(int(GameSettings.get_value(section, key)), 0, items.size() - 1))
	o.item_selected.connect(func(i: int):
		GameSettings.set_value(section, key, i)
		_apply())
	_grid.add_child(o)


func _music_mute(muted: bool) -> void:
	var b := AudioServer.get_bus_index(MusicDirector.BUS)
	if b >= 0:
		AudioServer.set_bus_mute(b, muted)


func _apply() -> void:
	GameSettings.apply(get_tree())
	get_tree().call_group(PerformanceOverlay.GROUP, "refresh_visibility")
	changed.emit()
	if _scale_label:
		_update_scale_label()


# ---------------------------------------------------------------- display (Operation 009)

func _build_display() -> void:
	_section("Display")
	_label("Window mode")
	_window_mode = _options(GraphicsSettings.WINDOW_MODE_NAMES, int(GameSettings.get_value("display", "window_mode")),
			func(i: int): _display_change("window_mode", i))
	_label("Resolution")
	_resolution = OptionButton.new()
	var cur := GraphicsSettings.resolution()
	for r in GraphicsSettings.resolutions():
		_resolution.add_item("%d x %d" % [r.x, r.y])
		_resolution.set_item_metadata(_resolution.item_count - 1, "%dx%d" % [r.x, r.y])
		if r == cur:
			_resolution.select(_resolution.item_count - 1)
	_resolution.item_selected.connect(func(i: int): _display_change("resolution", _resolution.get_item_metadata(i)))
	_grid.add_child(_resolution)
	_check("V-Sync", "display", "vsync")
	_label("Frame rate limit")
	_options(GraphicsSettings.FPS_LIMIT_NAMES, int(GameSettings.get_value("display", "fps_limit")), func(i: int):
		GameSettings.set_value("display", "fps_limit", i)
		_apply())
	_check("Performance overlay (F9)", "display", "overlay")
	_label("Rendering method")
	var box := VBoxContainer.new()
	var current := GraphicsSettings.renderer_index()
	var restart := _note("")
	var rm := _options(GraphicsSettings.RENDERER_NAMES, current, func(i: int):
		GraphicsSettings.set_renderer(i)
		_update_restart_note(restart, i), false)
	box.add_child(rm)
	box.add_child(restart)
	_grid.add_child(box)
	_update_restart_note(restart, current)


func _update_restart_note(l: Label, chosen: int) -> void:
	var running := GraphicsSettings.RENDERERS.find(RenderingServer.get_current_rendering_method())
	l.text = "Restart required" if chosen != running else "Restart required to change"
	l.modulate = Color(1.0, 0.75, 0.45) if chosen != running else Color(1, 1, 1, 0.55)


## Window mode and resolution: applied at once, kept only when confirmed.
func _display_change(key: String, value: Variant) -> void:
	if _updating:
		return
	if _confirm_undo.is_empty():
		_confirm_undo = {"window_mode": GameSettings.get_value("display", "window_mode"),
				"resolution": GameSettings.get_value("display", "resolution")}
	GameSettings.set_value("display", key, value)
	_apply()
	_confirm_left = CONFIRM_SECONDS
	_confirm.visible = true
	_update_confirm()
	if KeyboardMode.active:
		_keep.grab_focus()


func _build_confirm() -> void:
	_confirm = PanelContainer.new()
	_confirm.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.05, 0.96)
	sb.border_color = MenuStyle.ACCENT
	sb.set_border_width_all(1)
	sb.set_content_margin_all(18)
	_confirm.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_confirm.add_child(v)
	_confirm_label = Label.new()
	_confirm_label.add_theme_font_size_override("font_size", 20)
	v.add_child(_confirm_label)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	var keep := MenuStyle.option("Keep", 22)
	_keep = keep
	keep.pressed.connect(func():
		_confirm_undo = {}
		_confirm.visible = false
		if KeyboardMode.active:
			focus_first())
	var revert := MenuStyle.option("Revert", 22)
	revert.pressed.connect(_revert_display)
	h.add_child(keep)
	h.add_child(revert)
	v.add_child(h)
	add_child(_confirm)
	move_child(_confirm, 1)


func _update_confirm() -> void:
	_confirm_label.text = "Keep these display settings? Reverting in %d s." % ceili(_confirm_left)


func _revert_display() -> void:
	for k in _confirm_undo:
		GameSettings.set_value("display", k, _confirm_undo[k])
	_confirm_undo = {}
	_confirm.visible = false
	if KeyboardMode.active:
		focus_first()
	_updating = true
	_window_mode.select(int(GameSettings.get_value("display", "window_mode")))
	var cur := "%dx%d" % [GraphicsSettings.resolution().x, GraphicsSettings.resolution().y]
	for i in _resolution.item_count:
		if _resolution.get_item_metadata(i) == cur:
			_resolution.select(i)
	_updating = false
	_apply()


func _process(delta: float) -> void:
	if _confirm == null or not _confirm.visible:
		return
	_confirm_left -= delta
	if _confirm_left <= 0.0:
		_revert_display()
	else:
		_update_confirm()


# ---------------------------------------------------------------- graphics (Operation 009)

func _build_graphics() -> void:
	_section("Graphics")
	_check("Found footage (F1)", "game", "found_footage")
	_label("Preset")
	var box := VBoxContainer.new()
	_preset = _options(GraphicsSettings.PRESET_NAMES, GraphicsSettings.preset(), func(i: int):
		if i == GraphicsSettings.Preset.CUSTOM:
			GameSettings.set_value("graphics", "preset", i)
		else:
			GraphicsSettings.set_preset(i)
		_show_graphics()
		_apply(), false)
	box.add_child(_preset)
	_perf_note = Label.new()
	_perf_note.text = GraphicsSettings.PERFORMANCE_NOTE
	_perf_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perf_note.custom_minimum_size.x = 300
	_perf_note.add_theme_font_size_override("font_size", 15)
	_perf_note.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))
	box.add_child(_perf_note)
	_grid.add_child(box)
	_label("Render resolution")
	var sbox := HBoxContainer.new()
	_scale = HSlider.new()
	_scale.min_value = 0.33
	_scale.max_value = 1.0
	_scale.step = 0.01
	_scale.custom_minimum_size = Vector2(200, 24)
	_scale.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scale.value_changed.connect(func(v: float):
		if _updating:
			return
		GraphicsSettings.set_feature("render_scale", snappedf(v, 0.01))
		_after_feature())
	sbox.add_child(_scale)
	_scale_label = Label.new()
	_scale_label.add_theme_font_size_override("font_size", 16)
	_scale_label.custom_minimum_size.x = 130
	sbox.add_child(_scale_label)
	_grid.add_child(sbox)
	_label("Upscaling")
	_upscaler = _options(GraphicsSettings.UPSCALER_NAMES, int(GraphicsSettings.get_g("upscaler")), func(i: int):
		GraphicsSettings.set_feature("upscaler", i)
		_after_feature())
	for f in GraphicsSettings.FEATURES:
		var key: String = f[0]
		_label(f[1])
		_features[key] = _options(f[2], int(GraphicsSettings.get_g(key)), func(i: int):
			GraphicsSettings.set_feature(key, i)
			_after_feature())
	var note := _note("All graphics settings apply immediately; only the rendering method needs a restart.")
	_grid.add_child(note)
	_grid.add_child(Control.new())
	_show_graphics()


func _after_feature() -> void:
	_updating = true
	_preset.select(GraphicsSettings.preset())
	_updating = false
	_perf_note.visible = GraphicsSettings.preset() == GraphicsSettings.Preset.PERFORMANCE
	_apply()
	_update_scale_label()


## Shows the stored values (after a preset was chosen).
func _show_graphics() -> void:
	_updating = true
	_preset.select(GraphicsSettings.preset())
	_scale.value = float(GraphicsSettings.get_g("render_scale"))
	_upscaler.select(int(GraphicsSettings.get_g("upscaler")))
	for key in _features:
		(_features[key] as OptionButton).select(int(GraphicsSettings.get_g(key)))
	_updating = false
	_perf_note.visible = GraphicsSettings.preset() == GraphicsSettings.Preset.PERFORMANCE
	_update_scale_label()


func _update_scale_label() -> void:
	if _scale_label == null or not is_inside_tree():
		return
	var r := GraphicsSettings.internal_resolution(get_tree())
	_scale_label.text = "%d%%  (%d x %d)" % [roundi(_scale.value * 100.0), r.x, r.y]


func _options(items: Array, current: int, cb: Callable, add := true) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(String(it))
	o.select(clampi(current, 0, items.size() - 1))
	o.item_selected.connect(func(i: int):
		if not _updating:
			cb.call(i))
	if add:
		_grid.add_child(o)
	return o


func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 280
	l.add_theme_font_size_override("font_size", 14)
	l.modulate = Color(1, 1, 1, 0.6)
	return l
