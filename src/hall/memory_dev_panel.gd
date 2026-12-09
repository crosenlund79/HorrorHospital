class_name MemoryDevPanel
extends CanvasLayer
## F10 in the Hall of Memories (R001): developer actions, kept apart from Cheat Mode
## (which only discloses information). Unlock a memory, enter any registered memory
## directly, choose the elevation, ascend or descend, force a pass or fail, adjust or
## reset stress, grant items, choose the floor reshuffling policy, and inspect the results
## and progression. Opening it frees the mouse; closing it gives control back.

const LAYER := 112

var game: MemoryGame
var _root: Control
var _memory: OptionButton
var _elev: OptionButton
var _policy: OptionButton
var _stress: HSlider
var _stress_label: Label
var _item: LineEdit
var _inspect: RichTextLabel
var _place: Label
var _ids: Array[int] = []
var _was_mode := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = PanelContainer.new()
	_root.theme = MenuStyle.theme()
	_root.anchor_left = 0.0
	_root.anchor_top = 0.0
	_root.anchor_bottom = 1.0
	_root.offset_left = 18
	_root.offset_top = 18
	_root.offset_bottom = -18
	_root.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.92)
	sb.set_content_margin_all(14)
	_root.add_theme_stylebox_override("panel", sb)
	_root.visible = false
	add_child(_root)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	v.add_child(_title("Hall of Memories — developer tools (F10)"))
	_place = Label.new()
	_place.add_theme_font_size_override("font_size", 15)
	v.add_child(_place)

	v.add_child(_title("Memory"))
	_memory = OptionButton.new()
	for id in game.registry.ids():
		var def := game.registry.get_definition(id)
		_ids.append(id)
		_memory.add_item("#%d  %s  [E%d, %s]" % [id, def.internal_name, def.elevation, def.type_name()])
	v.add_child(_memory)
	v.add_child(_row([["Unlock", func(): game.dev_unlock(_sel())], ["Enter directly", func(): _close_then(game.enter_memory.bind(_sel()))],
		["Force pass", func(): game.dev_force(_sel(), MemoryResult.Outcome.PASS)],
		["Force fail", func(): game.dev_force(_sel(), MemoryResult.Outcome.FAIL)]]))

	v.add_child(_title("Elevation"))
	_elev = OptionButton.new()
	for e in game.state.elevations:
		_elev.add_item("Elevation %d (%s, ascent: %s)" % [e.index, e.title, e.ascent])
	v.add_child(_elev)
	v.add_child(_row([["Go to elevation", func(): _close_then(game.dev_set_elevation.bind(game.state.elevations[_elev.selected].index))],
		["Ascend", func(): _close_then(game.dev_set_elevation.bind(game.state.elevation + 1))],
		["Descend (fall)", func(): _close_then(game.dev_set_elevation.bind(game.state.elevation - 1, true))]]))
	_policy = OptionButton.new()
	for p in ["Revisit: unchanged assignments", "Revisit: shuffle unresolved", "Revisit: shuffle all"]:
		_policy.add_item(p)
	_policy.item_selected.connect(func(i): game.state.reshuffle = i as MemoryGameState.Reshuffle)
	v.add_child(_policy)

	v.add_child(_title("Stress"))
	var sh := HBoxContainer.new()
	_stress = HSlider.new()
	_stress.min_value = 0.0
	_stress.max_value = 1.0
	_stress.step = 0.05
	_stress.custom_minimum_size = Vector2(300, 24)
	_stress.value_changed.connect(func(x): if absf(x - game.state.stress) > 0.001: game.dev_set_stress(x))
	sh.add_child(_stress)
	_stress_label = Label.new()
	sh.add_child(_stress_label)
	v.add_child(sh)
	v.add_child(_row([["Reset stress", func(): game.dev_set_stress(0.0)], ["+25%", func(): game.dev_set_stress(game.state.stress + 0.25)]]))

	v.add_child(_title("Items"))
	var ih := HBoxContainer.new()
	_item = LineEdit.new()
	_item.placeholder_text = "item id, e.g. brass_key"
	_item.custom_minimum_size = Vector2(300, 0)
	ih.add_child(_item)
	var give := Button.new()
	give.text = "Grant"
	give.pressed.connect(func(): game.dev_give_item(_item.text))
	ih.add_child(give)
	v.add_child(ih)

	v.add_child(_title("Results and progression"))
	_inspect = RichTextLabel.new()
	_inspect.fit_content = true
	_inspect.scroll_active = false
	_inspect.add_theme_font_size_override("normal_font_size", 14)
	_inspect.custom_minimum_size = Vector2(530, 200)
	v.add_child(_inspect)
	var close := Button.new()
	close.text = "Close (F10)"
	close.pressed.connect(toggle)
	v.add_child(close)


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t.to_upper()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", MenuStyle.ACCENT)
	return l


func _row(items: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(it[1])
		h.add_child(b)
	return h


func _sel() -> int:
	return _ids[_memory.selected] if _memory.selected >= 0 and _memory.selected < _ids.size() else 0


func _close_then(action: Callable) -> void:
	if is_open():
		toggle()
	action.call()


func is_open() -> bool:
	return _root.visible


func toggle() -> void:
	_root.visible = not _root.visible
	if _root.visible:
		_was_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_policy.select(game.state.reshuffle)
		var i := game.state.elevations.map(func(e): return e.index).find(game.state.elevation)
		_elev.select(maxi(i, 0))
		_memory.grab_focus()
	else:
		Input.mouse_mode = KeyboardMode.capture_mode()
	var p := get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
	if p and not game.is_busy():
		p.look_enabled = not _root.visible
		p.movement_enabled = not _root.visible


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _root.visible:
		return
	_place.text = game.current_place() + ("   (Cheat Mode on)" if CheatMode.enabled() else "")
	_stress_label.text = "  %.0f%%" % (game.state.stress * 100.0)
	if absf(_stress.value - game.state.stress) > 0.001 and not _stress.has_focus():
		_stress.set_value_no_signal(game.state.stress)
	var txt := game.state.dump()
	txt += "\nCached memory scenes: " + (", ".join(game.cached_scenes()) if not game.cached_scenes().is_empty() else "-")
	if _inspect.text != txt:
		_inspect.text = txt
