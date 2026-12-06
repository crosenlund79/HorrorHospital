class_name ButtonGlyph
extends Control
## A small drawn button symbol for prompts: a keyboard key cap with its label ("E"), or a
## PlayStation-style controller button (cross, circle, square, triangle, L2, R2, Options)
## drawn as a ring with its symbol, so no special font is needed.

const LINE := Color(1.0, 0.97, 0.92, 0.82)

var glyph := "E":
	set(v):
		glyph = v
		queue_redraw()
var font_size := 15


func _init() -> void:
	custom_minimum_size = Vector2(24, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.5 - 1.0
	var w := 1.4
	match glyph:
		"cross":
			draw_arc(c, r, 0.0, TAU, 32, LINE, w, true)
			var k := r * 0.42
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), LINE, w + 0.4, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), LINE, w + 0.4, true)
		"circle":
			draw_arc(c, r, 0.0, TAU, 32, LINE, w, true)
			draw_arc(c, r * 0.45, 0.0, TAU, 24, LINE, w + 0.4, true)
		"square":
			draw_arc(c, r, 0.0, TAU, 32, LINE, w, true)
			var k := r * 0.4
			draw_rect(Rect2(c - Vector2(k, k), Vector2(k, k) * 2.0), LINE, false, w + 0.4)
		"triangle":
			draw_arc(c, r, 0.0, TAU, 32, LINE, w, true)
			var k := r * 0.5
			var pts := PackedVector2Array([c + Vector2(0, -k), c + Vector2(k * 0.9, k * 0.6), c + Vector2(-k * 0.9, k * 0.6), c + Vector2(0, -k)])
			draw_polyline(pts, LINE, w + 0.4, true)
		"l2", "r2", "options":
			var label := {"l2": "L2", "r2": "R2", "options": "≡"}[glyph] as String
			var rect := Rect2(Vector2(1, 3), s - Vector2(2, 6))
			draw_rect(rect, LINE, false, w)
			_label(label, c)
		_:
			# a keyboard key cap
			var rect := Rect2(Vector2(1, 1), s - Vector2(2, 2))
			draw_rect(rect, LINE, false, w)
			_label(glyph, c)


func _label(text: String, c: Vector2) -> void:
	var font := get_theme_default_font()
	var fs := font_size if text.length() == 1 else font_size - 3
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(font, c + Vector2(-ts.x * 0.5, ts.y * 0.32), text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, LINE)
