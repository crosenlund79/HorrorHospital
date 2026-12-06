class_name SettingsPanel
extends VBoxContainer
## Settings, shared by the main menu and the pause menu. Every change is saved at once
## ([GameSettings]) and applied: audio levels and display settings here, the in-game
## ones (found footage, spatialisation, mouse) by whoever listens to [signal changed].

signal changed
signal closed

var _grid: GridContainer


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	add_child(MenuStyle.heading("Settings"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
	_section("Picture")
	_check("Found footage", "game", "found_footage")
	_check("Fullscreen", "display", "fullscreen")
	_check("V-Sync", "display", "vsync")
	_slider("Render resolution", "display", "render_scale", 0.5, 1.0, false)
	_choice("Shadow quality", "display", "shadow_quality", ["Low", "Medium", "High", "Ultra"])
	_section("Controls")
	_slider("Mouse sensitivity", "game", "mouse_sensitivity", 0.3, 2.5, false)
	_section("Controller")
	_slider("Look sensitivity", "controller", "look_sensitivity", 0.3, 2.5, false)
	_slider("Stick deadzone", "controller", "deadzone", 0.05, 0.4, false)
	_check("Invert vertical look", "controller", "invert_y")
	_check("Vibration", "controller", "vibration")

	var back := MenuStyle.option("Back", 24)
	back.pressed.connect(func(): closed.emit())
	add_child(back)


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
	changed.emit()
