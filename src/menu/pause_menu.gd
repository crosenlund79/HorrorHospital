class_name PauseMenu
extends CanvasLayer
## In-game pause (Esc): the game stops under a dark veil; Resume, Settings, Return to
## Menu, Exit. Esc again resumes (or leaves the settings).

signal settings_changed
signal menu_requested
signal quit_requested

const LAYER := 115

var _root: Control
var _main: VBoxContainer
var _settings: SettingsPanel
var _was_captured := true


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = MenuStyle.theme()
	_root.visible = false
	add_child(_root)
	var veil := ColorRect.new()
	veil.color = Color(0.0, 0.0, 0.0, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(veil)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 150)
	margin.add_theme_constant_override("margin_top", 150)
	margin.add_theme_constant_override("margin_bottom", 110)
	_root.add_child(margin)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	margin.add_child(_main)
	_main.add_child(MenuStyle.heading("Paused", 40))
	_main.add_child(_spacer(18))
	for item in [["Resume", close], ["Settings", _show_settings], ["Return to Menu", func(): _leave(menu_requested)],
			["Exit", func(): _leave(quit_requested)]]:
		var b := MenuStyle.option(item[0])
		b.pressed.connect(item[1])
		_main.add_child(b)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.changed.connect(func(): settings_changed.emit())
	_settings.closed.connect(_show_main)
	margin.add_child(_settings)


func is_open() -> bool:
	return _root != null and _root.visible


func open() -> void:
	if is_open():
		return
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_root.visible = true
	_show_main()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open():
		return
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Esc / Options, or Circle (ui_cancel) as "back" on a controller
	if not is_open() or not (event.is_action_pressed("quit") or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	if _settings.visible:
		_show_main()
	else:
		close()


func _show_settings() -> void:
	_main.visible = false
	_settings.visible = true
	_settings.focus_first()


func _show_main() -> void:
	_settings.visible = false
	_main.visible = true
	for c in _main.get_children():
		if c is Button:
			(c as Button).grab_focus()
			break


func _leave(sig: Signal) -> void:
	_root.visible = false
	sig.emit()


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
