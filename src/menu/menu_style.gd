class_name MenuStyle
extends RefCounted
## The restrained look of the menus: a light serif for the title, a quiet sans for the
## options, pale warm grey text that brightens under the pointer, no boxes or panels.

const TEXT := Color(0.70, 0.70, 0.68)
const TEXT_HOVER := Color(0.96, 0.95, 0.91)
const TEXT_DISABLED := Color(0.36, 0.36, 0.36)
const ACCENT := Color(0.83, 0.80, 0.72)


static func title_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cormorant Garamond", "Garamond", "Palatino Linotype", "Book Antiqua",
			"Georgia", "DejaVu Serif", "serif"])
	f.font_weight = 300
	return f


static func body_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI Light", "Segoe UI", "Helvetica Neue", "Arial", "DejaVu Sans", "sans-serif"])
	f.font_weight = 300
	return f


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 22
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(s, "Button", empty)
		t.set_stylebox(s, "CheckButton", empty)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT_HOVER)
	t.set_color("font_focus_color", "Button", TEXT_HOVER)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_hover_pressed_color", "Button", TEXT_HOVER)
	t.set_color("font_disabled_color", "Button", TEXT_DISABLED)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", TEXT_HOVER)
	t.set_color("font_focus_color", "CheckButton", TEXT_HOVER)
	t.set_color("font_pressed_color", "CheckButton", TEXT)
	t.set_color("font_hover_pressed_color", "CheckButton", TEXT_HOVER)
	t.set_color("font_color", "Label", TEXT)
	# sliders: a hairline track with a small round grabber
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(ACCENT, 0.7)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _dot(Color(0.85, 0.84, 0.8), 7))
	t.set_icon("grabber_highlight", "HSlider", _dot(TEXT_HOVER, 8))
	var opt := StyleBoxFlat.new()
	opt.bg_color = Color(1, 1, 1, 0.05)
	opt.set_content_margin_all(6)
	for s in ["normal", "hover", "pressed", "focus"]:
		t.set_stylebox(s, "OptionButton", opt)
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_color("font_hover_color", "OptionButton", TEXT_HOVER)
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(0.06, 0.065, 0.07, 0.96)
	pop.set_content_margin_all(8)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT_HOVER)
	return t


static func _dot(c: Color, r: int) -> ImageTexture:
	var img := Image.create(r * 2 + 2, r * 2 + 2, false, Image.FORMAT_RGBA8)
	var ctr := Vector2(r + 1, r + 1)
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5, y + 0.5).distance_to(ctr)
			img.set_pixel(x, y, Color(c, clampf(r + 0.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## A plain menu option button.
static func option(text: String, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size)
	return b


static func heading(text: String, size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)
	return l
