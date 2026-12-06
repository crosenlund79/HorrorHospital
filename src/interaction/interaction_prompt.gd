class_name InteractionPrompt
extends CanvasLayer
## A small, discreet contextual prompt under the centre of the view while something can
## be used: the button of the active device ([InputGlyphs]) and what it does ("Open
## door", "Turn on light", "Press button"). It fades in and out with the target; no
## panel, no effects.

var glyph: ButtonGlyph
var label: Label
var _box: HBoxContainer
var _alpha := 0.0
var _text := ""


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_box = HBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 8)
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 0.585
	_box.anchor_bottom = 0.585
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_box)
	glyph = ButtonGlyph.new()
	_box.add_child(glyph)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92, 0.82))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(label)
	_box.modulate.a = 0.0


## Shows [param text] for [param action] (empty text hides the prompt, or shows a pending
## [method hint]).
func show_prompt(text: String, action := "interact") -> void:
	if text == "" and Time.get_ticks_msec() < _hint_until:
		text = _hint_text
		action = _hint_action
	if text != "":
		_text = text
		label.text = "— " + text
		glyph.glyph = InputGlyphs.glyph(action)
	_want = text != ""


var _want := false
var _hint_text := ""
var _hint_action := ""
var _hint_until := 0


## Shows [param text] for [param action] for [param seconds] whenever nothing in reach has
## a prompt of its own (a one-off hint, e.g. after picking up the camera).
func hint(text: String, action: String, seconds: float) -> void:
	_hint_text = text
	_hint_action = action
	_hint_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func is_showing() -> bool:
	return _want


func current_text() -> String:
	return _text if _want else ""


func _process(delta: float) -> void:
	_alpha = move_toward(_alpha, 1.0 if _want else 0.0, delta / 0.15)
	_box.modulate.a = _alpha
	# keep centred as the text changes
	_box.offset_left = -_box.size.x * 0.5
	_box.offset_right = _box.size.x * 0.5
