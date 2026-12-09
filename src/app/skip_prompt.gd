class_name SkipPrompt
extends CanvasLayer
## R001.1: "Hold Space to skip" during the cinematic introduction (the menu's lake flight and
## the opening). A discreet line at the lower right with a thin bar that fills while Space is
## held; [signal skipped] once it has been held for [constant HOLD_SECONDS]. Letting go
## drains the bar. Pauses with the game.

signal skipped

const HOLD_SECONDS := 1.2
const BAR_WIDTH := 150.0

var _held := 0.0
var _done := false
var _box: Control
var _bar: ColorRect
var _shown := 0.0


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_box.offset_left = -BAR_WIDTH - 48.0
	_box.offset_top = -76.0
	_box.offset_right = -48.0
	_box.offset_bottom = -46.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	add_child(_box)
	var label := Label.new()
	label.text = "Hold Space to skip"
	label.add_theme_font_override("font", MenuStyle.body_font())
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", MenuStyle.TEXT)
	label.size = Vector2(BAR_WIDTH, 22.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_box.add_child(label)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.12)
	track.position = Vector2(0.0, 26.0)
	track.size = Vector2(BAR_WIDTH, 2.0)
	_box.add_child(track)
	_bar = ColorRect.new()
	_bar.color = MenuStyle.ACCENT
	_bar.position = track.position
	_bar.size = Vector2(0.0, 2.0)
	_box.add_child(_bar)


func _process(delta: float) -> void:
	if _done:
		return
	_shown += delta
	var down := Input.is_physical_key_pressed(KEY_SPACE)
	if down:
		_held += delta
	else:
		_held = maxf(0.0, _held - delta * 2.5)
	# appears faintly after a moment; brighter while held
	var target := 0.0 if _shown < 1.2 else (0.95 if _held > 0.0 else 0.45)
	_box.modulate.a = move_toward(_box.modulate.a, target, delta * 2.0)
	_bar.size.x = BAR_WIDTH * clampf(_held / HOLD_SECONDS, 0.0, 1.0)
	if _held >= HOLD_SECONDS:
		_done = true
		_bar.size.x = BAR_WIDTH
		skipped.emit()
		var tw := create_tween()
		tw.tween_property(_box, "modulate:a", 0.0, 0.4)
		tw.tween_callback(queue_free)


func is_holding() -> bool:
	return _held > 0.0
