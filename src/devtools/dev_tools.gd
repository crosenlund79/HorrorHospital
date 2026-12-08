class_name DevTools
extends CanvasLayer
## Developer tools (Operation 008): F10 opens a panel at the right of the screen while the
## game keeps running, so things can be tuned while playing. The mouse is freed and the
## view held still while it is open; walking still works. One tab per category: the Other
## Presence ([OtherPresence]); since Operation 011 also the Locked Room ([LockedRoom]),
## the Red Candles ([RedCandles]), the Temptation ([Temptation]) and Sanity ([Sanity]).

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
	_build_locked_room(_tab(tabs, "Locked Room"))
	_build_candles(_tab(tabs, "Candles"))
	_build_temptation(_tab(tabs, "Temptation"))
	_build_sanity(_tab(tabs, "Sanity"))
	_build_childrens_ward(_tab(tabs, "Children's Ward"))


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	return box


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
		# keyboard-only test mode: Tab / arrows / Enter work the panel
		if KeyboardMode.active:
			KeyboardMode.make_focusable(_root)
	else:
		if p:
			p.set("look_enabled", _look_was)
		_root.get_viewport().gui_release_focus()
		if not get_tree().paused:
			Input.mouse_mode = KeyboardMode.capture_mode()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()
	elif KeyboardMode.active and _root.visible and event.is_action_pressed("quit"):
		# keyboard-only test mode: Escape closes the panel before it pauses the game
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
	_process_op011()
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


# ---------------------------------------------------------------- Operation 011

var _lr_status: Label
var _cnd_status: Label
var _tmp_status: Label
var _san_status: Label
var _san_value: HSlider
var _cfg_sliders: Array = []      # [HSlider, target Callable -> Object, key]


func _status_label(box: VBoxContainer) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y = 44
	l.add_theme_font_size_override("font_size", 13)
	box.add_child(l)
	return l


func _note(box: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(0.75, 0.75, 0.75)
	box.add_child(l)


func _process_op011() -> void:
	var lr := LockedRoom.of(get_tree())
	if _lr_status:
		_lr_status.text = lr.status_text() if lr else "(no locked room in this scene)"
	var rc := get_tree().get_first_node_in_group(&"red_candles_encounter") as RedCandles
	if _cnd_status:
		_cnd_status.text = rc.status_text() if rc else "(no candles in this scene)"
	var t := Temptation.of(get_tree())
	if _tmp_status:
		_tmp_status.text = t.status_text() if t else "(no Temptation in this scene)"
	var s := Sanity.of(get_tree())
	if _san_status:
		if s:
			_san_status.text = "Sanity %.1f / 100%s%s" % [s.value, " · in the dark" if s.is_dark() else "",
				" · frozen" if s.frozen else ""]
		else:
			_san_status.text = "(no sanity in this scene)"
		if s and not _san_value.has_focus():
			_updating = true
			_san_value.value = s.value
			_updating = false


func _build_locked_room(box: VBoxContainer) -> void:
	_lr_status = _status_label(box)
	_note(box, "The mortuary doors at the west end of the basement corridor. Answers play there, behind the doors (go down to hear them in place).")
	_heading(box, "Answer now")
	var names: Array = LockedRoom.RESPONSE_NAMES
	for i in range(0, names.size(), 2):
		var row := HBoxContainer.new()
		for j in range(i, mini(i + 2, names.size())):
			var k := j
			_button(row, String(names[j]), func():
				var lr := LockedRoom.of(get_tree())
				if lr:
					lr.respond(k, PackedFloat64Array([0.0, 0.45, 0.9])))
		box.add_child(row)
	_heading(box, "Knock (as Claire) and let it choose")
	var row2 := HBoxContainer.new()
	_button(row2, "Knock ×3", func(): _knock([0.0, 0.42, 0.84]))
	_button(row2, "Knock-knock … knock", func(): _knock([0.0, 0.25, 1.0]))
	box.add_child(row2)
	var row3 := HBoxContainer.new()
	_options(box, "Next answer", ["(chosen as usual)"] + names, func(i: int):
		var lr := LockedRoom.of(get_tree())
		if lr:
			lr.forced = i - 1)
	_button(row3, "Reset (forget all knocking)", func():
		var lr := LockedRoom.of(get_tree())
		if lr:
			lr.reset())
	box.add_child(row3)


func _knock(times: Array) -> void:
	var lr := LockedRoom.of(get_tree())
	if lr:
		lr.knock_pattern(PackedFloat64Array(times))


func _build_candles(box: VBoxContainer) -> void:
	_cnd_status = _status_label(box)
	_note(box, "Stages 1 and 2 place a lit candle in a room Claire is not in (out of her sight). Stage 3 arms the next elevator journey with Claire inside (the black hands are held off for it).")
	var row := HBoxContainer.new()
	for n in [1, 2, 3]:
		var k: int = n
		_button(row, ["", "1: first candle", "2: second candle", "3: arm the elevator"][k], func():
			var rc := get_tree().get_first_node_in_group(&"red_candles_encounter") as RedCandles
			if rc:
				rc.force_stage(k))
	box.add_child(row)


func _build_temptation(box: VBoxContainer) -> void:
	_tmp_status = _status_label(box)
	_heading(box, "Spawn")
	var row := HBoxContainer.new()
	for k in ["pills", "pen", "page"]:
		var kind: String = k
		_button(row, "Lying: " + kind, func():
			var t := Temptation.of(get_tree())
			if t:
				t.spawn_stationary(kind, true))
	box.add_child(row)
	var row2 := HBoxContainer.new()
	_button(row2, "Rolling (harmless)", func():
		var t := Temptation.of(get_tree())
		if t:
			t.spawn_mover(false, true))
	_button(row2, "Rolling (ends in a scare)", func():
		var t := Temptation.of(get_tree())
		if t:
			t.spawn_mover(true, true))
	box.add_child(row2)
	_note(box, "Lying objects go beside a route point anywhere; rolling ones start at the corridor point of the pursuit nearest Claire.")
	_heading(box, "Force a Temptation scare now")
	var row3 := HBoxContainer.new()
	for v in ["", "door", "breath"]:
		var vv: String = v
		_button(row3, "any" if vv == "" else vv, func():
			var t := Temptation.of(get_tree())
			if t:
				t.force_scare(vv))
	box.add_child(row3)
	var row4 := HBoxContainer.new()
	for v in ["snatch", "mannequin", "bulb"]:
		var vv: String = v
		_button(row4, vv, func():
			var t := Temptation.of(get_tree())
			if t:
				t.force_scare(vv))
	box.add_child(row4)
	_heading(box, "Settings (saved with Save)")
	var t := Temptation.of(get_tree())
	var ranges := {
		"reward_pills": [0, 40, 1], "reward_pen": [0, 40, 1], "reward_page": [0, 40, 1],
		"stationary_count": [0, 15, 1], "mover_count": [0, 4, 1], "mover_share": [0, 1, 0.05],
		"respawn_after": [20, 600, 10], "trigger_distance": [1, 8, 0.1], "roll_speed": [0.3, 4, 0.1],
		"wait_distance": [3, 15, 0.5], "resume_distance": [1, 10, 0.5], "scare_chance": [0, 1, 0.01],
		"safe_pursuits": [0, 10, 1],
	}
	_cfg_block(box, ranges, func(): return Temptation.of(get_tree()))
	var row5 := HBoxContainer.new()
	_button(row5, "Save", func():
		var tt := Temptation.of(get_tree())
		if tt:
			tt.save_settings())
	_button(row5, "Defaults", func():
		var tt := Temptation.of(get_tree())
		if tt:
			tt.cfg = Temptation.DEFAULTS.duplicate()
			_refresh_cfg())
	box.add_child(row5)
	if t == null:
		_note(box, "(no Temptation in this scene)")


func _build_sanity(box: VBoxContainer) -> void:
	_san_status = _status_label(box)
	_san_value = _slider(box, "Sanity", 0, 100, 0.5, func(x: float):
		var s := Sanity.of(get_tree())
		if s:
			s.set_value(x))
	var row := HBoxContainer.new()
	var freeze := CheckBox.new()
	freeze.text = "Freeze"
	freeze.toggled.connect(func(v: bool):
		var s := Sanity.of(get_tree())
		if s:
			s.frozen = v)
	row.add_child(freeze)
	for d in [-20, -5, 5, 20]:
		var dd: int = d
		_button(row, ("%+d" % dd), func(): Sanity.apply(get_tree(), dd))
	box.add_child(row)
	_heading(box, "Settings (saved with Save)")
	var ranges := {
		"start": [0, 100, 1], "drain_per_min": [0, 5, 0.1], "dark_drain_per_min": [0, 10, 0.1],
		"encounter_loss": [0, 30, 0.5], "effects_below": [0, 100, 1], "effect_strength": [0, 2, 0.05],
		"whispers_below": [0, 100, 1], "whisper_interval": [10, 300, 5],
	}
	_cfg_block(box, ranges, func(): return Sanity.of(get_tree()))
	var en := CheckBox.new()
	en.text = "Enabled"
	var s0 := Sanity.of(get_tree())
	en.button_pressed = bool(s0.cfg["enabled"]) if s0 else true
	en.toggled.connect(func(v: bool):
		var s := Sanity.of(get_tree())
		if s:
			s.cfg["enabled"] = v)
	box.add_child(en)
	var row2 := HBoxContainer.new()
	_button(row2, "Save", func():
		var s := Sanity.of(get_tree())
		if s:
			s.save_settings())
	_button(row2, "Defaults", func():
		var s := Sanity.of(get_tree())
		if s:
			s.cfg = Sanity.DEFAULTS.duplicate()
			_refresh_cfg())
	box.add_child(row2)


## One slider per key of a node's [code]cfg[/code] dictionary.
func _cfg_block(box: VBoxContainer, ranges: Dictionary, target: Callable) -> void:
	for key: String in ranges:
		var r: Array = ranges[key]
		var k := key
		var s := _slider(box, key.replace("_", " "), r[0], r[1], r[2], func(x: float):
			var o: Object = target.call()
			if o:
				var cfg: Dictionary = o.get("cfg")
				if typeof(cfg.get(k)) == TYPE_INT:
					cfg[k] = int(x)
				else:
					cfg[k] = x)
		_cfg_sliders.append([s, target, k])
	_refresh_cfg()


func _refresh_cfg() -> void:
	_updating = true
	for e: Array in _cfg_sliders:
		var o: Object = (e[1] as Callable).call()
		if o:
			(e[0] as HSlider).value = float((o.get("cfg") as Dictionary).get(e[2], 0.0))
	_updating = false


# ---------------------------------------------------------------- Operation 012: the children's ward

func _cw(path: String) -> Node:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("ChildrensWard/Haunting/" + path) if scene else null


func _build_childrens_ward(box: VBoxContainer) -> void:
	_note(box, "The wing west of the ward corridor. Most events wait for Claire to be in the wing, out of sight of what changes; these buttons run them now.")
	var row0 := HBoxContainer.new()
	_button(row0, "Go to the wing", func():
		var p := get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
		if p:
			p.global_position = Vector3(-9.4, 0.05, 0.2)
			p.set("_yaw", deg_to_rad(90.0))
			p.call("_apply_view"))
	_button(row0, "Haunting on/off", func():
		for n in ["Voices", "Toys", "Ball", "Hand", "Teddy"]:
			var x := _cw(n)
			if x:
				x.set("enabled", not bool(x.get("enabled"))))
	box.add_child(row0)
	_heading(box, "The children who are not there")
	var kinds := ["laugh", "run", "behind_door", "music_box", "door_creep", "whisper"]
	for i in range(0, kinds.size(), 3):
		var row := HBoxContainer.new()
		for j in range(i, mini(i + 3, kinds.size())):
			var k: String = kinds[j]
			_button(row, k.replace("_", " "), func():
				var v := _cw("Voices")
				if v:
					v.call("play_random", k))
		box.add_child(row)
	_heading(box, "Toys, the rocking horse, the teddy")
	var row2 := HBoxContainer.new()
	_button(row2, "Move an unseen toy", func():
		var t := _cw("Toys")
		if t:
			t.call("shuffle_one", false))
	_button(row2, "Move a toy (even seen)", func():
		var t := _cw("Toys")
		if t:
			t.call("shuffle_one", true))
	_button(row2, "Rock the horse", func():
		var t := _cw("Toys")
		if t:
			t.call("rock_horse", 7.0))
	box.add_child(row2)
	var row3 := HBoxContainer.new()
	_button(row3, "Move the teddy (unseen)", func():
		var t := _cw("Teddy")
		if t:
			t.call("relocate", false))
	_button(row3, "Move the teddy now", func():
		var t := _cw("Teddy")
		if t:
			t.call("relocate", true))
	box.add_child(row3)
	_heading(box, "Encounters")
	var row4 := HBoxContainer.new()
	_button(row4, "Roll the ball (side room 3)", func():
		var b := _cw("Ball")
		if b:
			b.call("roll"))
	_button(row4, "Hand on the playroom frame", func():
		var h := _cw("Hand")
		if h:
			h.set("done", false)
			h.call("appear"))
	box.add_child(row4)
	var row5 := HBoxContainer.new()
	_button(row5, "Under the bed (side room 2)", func():
		var u := _cw("UnderBed") as Encounter
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		if u == null or p == null:
			return
		u.runs = 0
		(u.get_node("Drawing") as Node3D).visible = true
		p.global_position = Vector3(-16.6, 0.05, 2.6)
		if is_open():
			toggle()
		u.start())
	box.add_child(row5)
