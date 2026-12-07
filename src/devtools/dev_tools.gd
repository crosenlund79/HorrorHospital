class_name DevTools
extends CanvasLayer
## Developer tools (Operation 008): F10 opens a panel at the right of the screen while the
## game keeps running, so things can be tuned while playing. The mouse is freed and the
## view held still while it is open; walking still works. One tab per category; the only
## category so far is the Other Presence ([OtherPresence]).

const LAYER := 110
const WIDTH := 470.0

var _root: Control
var _panel: PanelContainer
var _presence: OtherPresence
var _status: Label
var _wp: OptionButton
var _line: OptionButton
var _tier: OptionButton
var _say_tier: OptionButton
var _profile: OptionButton
var _enabled: CheckBox
var _marker: CheckBox
var _sliders: Dictionary = {}     # key -> HSlider
var _anxiety: HSlider
var _updating := false
var _look_was := true


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -WIDTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.88)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)
	var tabs := TabContainer.new()
	_panel.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.name = "Other Presence"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	_build_presence(box)


func is_open() -> bool:
	return _root.visible


func toggle() -> void:
	_root.visible = not _root.visible
	var p := get_tree().get_first_node_in_group(&"player")
	if _root.visible:
		_refresh_from_presence()
		if p:
			_look_was = bool(p.get("look_enabled"))
			p.set("look_enabled", false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if p:
			p.set("look_enabled", _look_was)
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _root.visible:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _presence == null:
		_presence = OtherPresence.of(get_tree())
		if _presence:
			_refresh_from_presence()
	if _presence:
		_status.text = _presence.status_text()
		if not _anxiety.has_focus():
			_updating = true
			_anxiety.value = _presence.anxiety
			_updating = false


# ---------------------------------------------------------------- Other Presence

func _build_presence(box: VBoxContainer) -> void:
	_presence = OtherPresence.of(get_tree())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 62
	_status.add_theme_font_size_override("font_size", 13)
	box.add_child(_status)

	var row := HBoxContainer.new()
	_enabled = CheckBox.new()
	_enabled.text = "Enabled"
	_enabled.toggled.connect(func(v: bool):
		if not _updating and _p():
			_presence.set_enabled(v))
	row.add_child(_enabled)
	_marker = CheckBox.new()
	_marker.text = "Show marker"
	_marker.toggled.connect(func(v: bool):
		if _p():
			_presence.show_marker = v)
	row.add_child(_marker)
	box.add_child(row)

	_heading(box, "Position and navigation")
	_wp = OptionButton.new()
	box.add_child(_wp)
	row = HBoxContainer.new()
	_button(row, "Teleport there", func():
		if _p() and _wp.selected >= 0:
			_presence.teleport(_wp.get_item_text(_wp.selected)))
	_button(row, "Walk there", func():
		if _p() and _wp.selected >= 0:
			_presence.walk_to(_wp.get_item_text(_wp.selected)))
	box.add_child(row)
	row = HBoxContainer.new()
	_button(row, "Noise at Claire", func():
		var pl := get_tree().get_first_node_in_group(&"player") as Node3D
		if _p() and pl:
			_presence.hear(pl.global_position + Vector3.UP, OtherPresence.LOUDNESS["test"], "test"))
	_button(row, "Teleport near Claire", func():
		var pl := get_tree().get_first_node_in_group(&"player") as Node3D
		if _p() and pl and _presence._nav:
			var best := ""
			var best_d := INF
			for w in _presence._nav.waypoints:
				var d := (_presence._nav.waypoints[w] as Vector3).distance_to(pl.global_position)
				if d > 4.0 and d < best_d:
					best_d = d
					best = w
			if best != "":
				_presence.teleport(best))
	box.add_child(row)

	_heading(box, "Emotional state")
	_anxiety = _slider(box, "Anxiety", 0.0, 1.0, 0.01, func(v: float):
		if _p():
			_presence.anxiety = v)
	_tier = _options(box, "Delivery", ["From anxiety", "Calm (original)", "Uneasy", "Frightened", "Panicked"], func(i: int):
		if _p():
			_presence.tier_override = i - 1)

	_heading(box, "Voice")
	_line = OptionButton.new()
	for t in OtherPresence.LINE_TEXT:
		_line.add_item(t)
	box.add_child(_line)
	row = HBoxContainer.new()
	_say_tier = OptionButton.new()
	for t in ["Current", "Calm", "Uneasy", "Frightened", "Panicked"]:
		_say_tier.add_item(t)
	row.add_child(_say_tier)
	_button(row, "Say it", func():
		if _p():
			_presence.say(OtherPresence.LINES[_line.selected], _say_tier.selected - 1))
	box.add_child(row)
	_profile = _options(box, "Audio profile", PresenceVoiceFX.PROFILE_NAMES, func(i: int):
		if _p():
			_presence.set_profile(i)
			_refresh_from_presence())
	_slider(box, "Voice volume (dB)", -30.0, 12.0, 0.5, func(v: float):
		if _p():
			_presence.voice_db = v
			_presence.apply_voice_level(), "voice_db")
	_slider(box, "Footstep volume (dB)", -40.0, 0.0, 0.5, func(v: float):
		if _p():
			_presence.step_db = v, "step_db")
	_heading(box, "Signal (applies to the next line)")
	for spec in [["Low cut (Hz)", "low_cut", 40.0, 1200.0, 5.0], ["High cut (Hz)", "high_cut", 1200.0, 9000.0, 50.0],
			["Resonance (dB)", "resonance", 0.0, 12.0, 0.1], ["Distortion", "distortion", 0.0, 1.0, 0.01],
			["Static", "static", 0.0, 1.0, 0.01], ["Signal instability", "instability", 0.0, 1.0, 0.01],
			["Static lead-in (s)", "lead_in", 0.0, 2.0, 0.05], ["Static tail (s)", "tail", 0.0, 3.0, 0.05]]:
		var key: String = spec[1]
		_slider(box, spec[0], spec[2], spec[3], spec[4], func(v: float):
			if _p():
				_presence.params[key] = v, "p:" + key)
	_slider(box, "Fear drives the signal", 0.0, 1.0, 0.01, func(v: float):
		if _p():
			_presence.fear_drives_signal = v, "fear_drives_signal")

	_heading(box, "Behaviour")
	_slider(box, "Voice frequency (x)", 0.25, 4.0, 0.05, func(v: float):
		if _p():
			_presence.voice_frequency = v, "voice_frequency")
	_slider(box, "Hearing (x)", 0.2, 3.0, 0.05, func(v: float):
		if _p():
			_presence.hearing = v, "hearing")

	row = HBoxContainer.new()
	_button(row, "Save", func():
		if _p():
			_presence.save_settings())
	_button(row, "Profile defaults", func():
		if _p():
			_presence.set_profile(_presence.profile)
			_refresh_from_presence())
	_button(row, "Copy values", func():
		if _p():
			DisplayServer.clipboard_set(_presence.settings_text()))
	box.add_child(row)
	var note := Label.new()
	note.text = "F10 closes. Save keeps these settings for later sessions (%s)." % OtherPresence.CONFIG_PATH
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.modulate = Color(1, 1, 1, 0.6)
	box.add_child(note)


func _p() -> bool:
	if _presence == null:
		_presence = OtherPresence.of(get_tree())
	return _presence != null and not _updating


func _refresh_from_presence() -> void:
	if _presence == null:
		return
	_updating = true
	_enabled.button_pressed = _presence.enabled
	_marker.button_pressed = _presence.show_marker
	_profile.selected = _presence.profile
	_tier.selected = _presence.tier_override + 1
	_anxiety.value = _presence.anxiety
	if _wp.item_count == 0 and _presence._nav:
		var names: Array = _presence._nav.waypoints.keys()
		names.sort()
		for n in names:
			_wp.add_item(n)
	for key in _sliders:
		var s: HSlider = _sliders[key]
		if key.begins_with("p:"):
			s.value = float(_presence.params.get(key.substr(2), s.value))
		else:
			s.value = float(_presence.get(key))
	_updating = false


func _heading(box: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.modulate = Color(1.0, 0.8, 0.6)
	box.add_child(HSeparator.new())
	box.add_child(l)


func _button(row: HBoxContainer, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	row.add_child(b)


func _options(box: VBoxContainer, label: String, items: Array, cb: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 150
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in items:
		o.add_item(String(it))
	o.item_selected.connect(func(i: int):
		if not _updating:
			cb.call(i))
	row.add_child(o)
	box.add_child(row)
	return o


func _slider(box: VBoxContainer, label: String, lo: float, hi: float, step: float, cb: Callable, key := "") -> HSlider:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 150
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_CLICK
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size.x = 56
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 13)
	row.add_child(v)
	s.value_changed.connect(func(x: float):
		v.text = ("%.0f" % x) if step >= 1.0 else ("%.2f" % x)
		if not _updating:
			cb.call(x))
	box.add_child(row)
	if key != "":
		_sliders[key] = s
	return s
