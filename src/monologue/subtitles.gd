class_name MonologueSubtitles
extends CanvasLayer
## Subtitles of the inner monologue: one quiet line, low and centred, above the found-
## footage layer (so it is never distorted), fading in and out. Italic: it is thought.

const LAYER := 110

var label: Label
var _tween: Tween


func _ready() -> void:
	layer = LAYER
	var box := MarginContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_left", 160)
	box.add_theme_constant_override("margin_right", 160)
	box.add_theme_constant_override("margin_bottom", 92)
	add_child(box)
	label = Label.new()
	label.size_flags_vertical = Control.SIZE_SHRINK_END
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman", "DejaVu Serif", "serif"])
	font.font_italic = true
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 27)
	label.add_theme_color_override("font_color", Color(0.9, 0.89, 0.86))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
	label.modulate.a = 0.0
	box.add_child(label)


## Shows [param text] for [param seconds] (fades included).
func show_line(text: String, seconds: float) -> void:
	if label == null:
		return
	label.text = text
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(label, "modulate:a", 1.0, 0.35)
	_tween.tween_interval(maxf(seconds - 0.8, 0.4))
	_tween.tween_property(label, "modulate:a", 0.0, 0.45)


## R001.1: hides the current line at once.
func hide_now() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if label:
		label.modulate.a = 0.0


func is_showing() -> bool:
	return label != null and label.modulate.a > 0.01
