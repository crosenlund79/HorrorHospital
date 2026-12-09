class_name OriginReveal
extends CanvasLayer
## The memory-origin reveal (R002), shown when Claire completes a memory: first, if the
## memory asks it, the recognition question "Does this memory belong to me?", then the
## object that settles it - a typed manuscript page, a photograph (a sepia print of what she
## is looking at), a tape recording's transcript, or a plain restrained line - and under it
## the origin: PERSONAL ("This happened to me.") or FICTIONAL ("I wrote this.").
##
## Reusable and data-driven: every memory's definition says what to show
## ([member MemoryDefinition.reveal_medium], [member MemoryDefinition.reveal_title],
## [member MemoryDefinition.reveal_text]); [MemoryModule] presents it on a pass. The answer
## and the origin travel back in the [MemoryResult]; puzzle completion and recognition stay
## separate outcomes. Keyboard, mouse and gamepad: the options take the focus (up / down,
## accept); Enter / Cross / a click continues.

signal done(answer: String)

const LAYER := 104
const QUESTION := "Does this memory belong to me?"
const ANSWERS := [["yes", "Yes. It's mine."], ["no", "No."], ["unsure", "I don't know."]]
const ORIGIN_LINES := {
	"personal": ["PERSONAL", "This happened to me."],
	"fictional": ["FICTIONAL", "I wrote this."],
}
const PAPER := Color(0.86, 0.83, 0.74)
const INK := Color(0.12, 0.11, 0.1)
const TYPE_RATE := 0.022

## Automated checks: when set ("yes", "no", "unsure", or "-" for no answer), the reveal is
## skipped at once and this answer returned.
static var auto_answer := ""

var data: Dictionary = {}
var _dim: ColorRect
var _box: VBoxContainer
var _answer := ""
var _can_continue := false
var _continued := false


## Shows the reveal over [param host]'s tree and returns Claire's answer ("" if not asked).
## [param d]: origin, ask (bool), medium, title, text, snapshot (Texture2D, photographs).
static func present(host: Node, d: Dictionary) -> String:
	if auto_answer != "":
		await host.get_tree().process_frame
		return "" if auto_answer == "-" or not d.get("ask", true) else auto_answer
	var r := OriginReveal.new()
	r.data = d
	host.add_child(r)
	var a: String = await r.done
	r.queue_free()
	return a


func _ready() -> void:
	layer = LAYER
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 22)
	_box.theme = MenuStyle.theme()
	_dim.add_child(_box)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if not KeyboardMode.active else Input.MOUSE_MODE_HIDDEN
	_run.call_deferred()


func _run() -> void:
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", 0.82, 0.9)
	await tw.finished
	if bool(data.get("ask", true)):
		_answer = await _ask()
		await _fade_box(0.0, 0.5)
		_clear()
		await get_tree().create_timer(0.6).timeout
	await _show_object()
	await get_tree().create_timer(0.9).timeout
	_show_origin()
	await get_tree().create_timer(2.2).timeout
	_can_continue = true
	var hint := _small("Continue", 15, Color(0.55, 0.55, 0.53))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(hint)
	while not _continued:
		await get_tree().process_frame
	await _fade_box(0.0, 0.6)
	var out := create_tween()
	out.tween_property(_dim, "color:a", 0.0, 0.5)
	await out.finished
	Input.mouse_mode = KeyboardMode.capture_mode()
	done.emit(_answer)


# ---------------------------------------------------------------- recognition

func _ask() -> String:
	_box.modulate.a = 0.0
	var q := MenuStyle.heading(QUESTION, 34)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(q)
	var opts := VBoxContainer.new()
	opts.add_theme_constant_override("separation", 6)
	_box.add_child(opts)
	var chosen := [""]
	var first: Button = null
	for a in ANSWERS:
		var b := MenuStyle.option(a[1], 24)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(func(): chosen[0] = a[0])
		opts.add_child(b)
		if first == null:
			first = b
	await _fade_box(1.0, 0.8)
	first.grab_focus()
	while chosen[0] == "":
		await get_tree().process_frame
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("typewriter_key"), {"gain_db": 2.0})
	return chosen[0]


# ---------------------------------------------------------------- the object

func _show_object() -> void:
	_box.modulate.a = 1.0
	match String(data.get("medium", "text")):
		"manuscript":
			await _manuscript()
		"photograph":
			await _photograph()
		"recording":
			await _recording()
		_:
			var l := _small(String(data.get("text", "")), 22, Color(0.82, 0.8, 0.76))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.custom_minimum_size = Vector2(760, 0)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.modulate.a = 0.0
			_box.add_child(l)
			var tw := create_tween()
			tw.tween_property(l, "modulate:a", 1.0, 1.2)
			await tw.finished


## A typed page: paper, a title line, the passage typed out key by key.
func _manuscript() -> void:
	var page := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.set_content_margin_all(38)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	page.add_theme_stylebox_override("panel", sb)
	page.custom_minimum_size = Vector2(640, 0)
	page.rotation_degrees = -0.8
	_box.add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	page.add_child(v)
	var title := _typed_label(22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var body := _typed_label(18)
	v.add_child(body)
	page.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(page, "modulate:a", 1.0, 0.7)
	await tw.finished
	await _type(title, String(data.get("title", "")).to_upper())
	await get_tree().create_timer(0.4).timeout
	await _type(body, String(data.get("text", "")))


## A photograph: a sepia print of the moment, white border, a pencilled caption under it.
func _photograph() -> void:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.91, 0.86)
	sb.set_content_margin_all(16)
	sb.content_margin_bottom = 54
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	frame.add_theme_stylebox_override("panel", sb)
	frame.rotation_degrees = 1.4
	_box.add_child(frame)
	var v := VBoxContainer.new()
	frame.add_child(v)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(520, 340)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = data.get("snapshot")
	if tex:
		pic.texture = tex
	else:
		var g := GradientTexture2D.new()
		g.gradient = Gradient.new()
		g.gradient.set_color(0, Color(0.3, 0.26, 0.2))
		g.gradient.set_color(1, Color(0.08, 0.07, 0.06))
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.45)
		pic.texture = g
	var mat := ShaderMaterial.new()
	mat.shader = _sepia_shader()
	pic.material = mat
	v.add_child(pic)
	var cap := _small(String(data.get("title", "")), 20, Color(0.25, 0.24, 0.22))
	cap.add_theme_font_override("font", MenuStyle.title_font())
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	frame.modulate.a = 0.0
	mat.set_shader_parameter("develop", 0.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(frame, "modulate:a", 1.0, 0.8)
	tw.tween_method(func(x): mat.set_shader_parameter("develop", x), 0.0, 1.0, 3.0)
	await tw.finished
	var text := String(data.get("text", ""))
	if text != "":
		var note := _small(text, 19, Color(0.78, 0.76, 0.72))
		note.add_theme_font_override("font", MenuStyle.title_font())
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(620, 0)
		note.modulate.a = 0.0
		_box.add_child(note)
		var t2 := create_tween()
		t2.tween_property(note, "modulate:a", 1.0, 1.0)
		await t2.finished


## A recording: a tape's label and its transcript appearing line by line under the hiss.
func _recording() -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.065)
	sb.border_color = Color(0.3, 0.29, 0.27)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(640, 0)
	_box.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var label := _small("▶  " + String(data.get("title", "")), 18, Color(0.85, 0.55, 0.3))
	v.add_child(label)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("mem_tape_hiss"), {"gain_db": -4.0})
	for line in String(data.get("text", "")).split("\n"):
		var l := _small(line, 18, Color(0.78, 0.77, 0.74))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(580, 0)
		l.modulate.a = 0.0
		v.add_child(l)
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.6)
		await get_tree().create_timer(maxf(1.2, line.length() * 0.045)).timeout


func _show_origin() -> void:
	var o := String(data.get("origin", ""))
	var lines: Array = ORIGIN_LINES.get(o, ["", ""])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.modulate.a = 0.0
	_box.add_child(v)
	var head := _small(lines[0], 17, Color(0.62, 0.6, 0.56))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_constant_override("outline_size", 0)
	v.add_child(head)
	var sub := MenuStyle.heading(lines[1], 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var tw := create_tween()
	tw.tween_property(v, "modulate:a", 1.0, 1.6)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("mem_origin_" + o))


# ---------------------------------------------------------------- helpers

func _typed_label(size: int) -> Label:
	var l := Label.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Courier Prime", "Courier New", "Courier", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	l.visible_characters = 0
	return l


func _type(l: Label, text: String) -> void:
	l.text = text
	l.visible_characters = 0
	var ad := AudioDirector.of(get_tree())
	var key := AudioDirector.resolve("typewriter_key")
	for i in text.length():
		if _continued:
			break
		l.visible_characters = i + 1
		if ad and text[i] != " " and i % 2 == 0:
			ad.play_2d(key, {"gain_db": -3.0 + randf() * 2.0})
		await get_tree().create_timer(TYPE_RATE * (6.0 if text[i] in ".,\n" else 1.0)).timeout
	l.visible_characters = -1


func _small(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _fade_box(to: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_box, "modulate:a", to, seconds)
	await tw.finished


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_box.modulate.a = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if not _can_continue or _continued:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_continued = true
		get_viewport().set_input_as_handled()


static func _sepia_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;
uniform float develop = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = pow(clamp(l * 1.35 + 0.04, 0.0, 1.0), 0.85);
	vec3 sep = vec3(l * 1.07 + 0.03, l * 0.93 + 0.02, l * 0.74);
	float d = distance(UV, vec2(0.5));
	sep *= 1.0 - smoothstep(0.35, 0.8, d) * 0.65;
	sep += (hash(UV * 731.0) - 0.5) * 0.05;
	vec3 paper = vec3(0.9, 0.87, 0.8);
	COLOR = vec4(mix(paper, sep, smoothstep(0.0, 1.0, develop)), 1.0);
}
"""
	return s
