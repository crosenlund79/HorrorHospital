class_name InputGlyphs
extends Node
## Which input device the player used last (keyboard and mouse, or a game controller), so
## prompts show the matching button. One of these nodes lives in the game scene and one
## in the menu (no autoload); the device itself is shared (static).
##
## Only meaningful input switches the device: a key, a mouse button, a deliberate mouse
## movement, a controller button, or a stick/trigger pushed well past its deadzone. Stick
## noise and drift never switch to the controller, and a few pixels of mouse jitter never
## switch back.

signal device_changed(pad: bool)

const STICK_SWITCH := 0.55
const MOUSE_SWITCH_PX := 6.0

## True while the last meaningful input came from a controller.
static var pad := false
static var _instances: Array[InputGlyphs] = []

## Keyboard labels of the game's actions.
const KEYS := {
	"interact": "E", "lighter": "F", "camera_equip": "Q", "camera_view": "RMB", "quit": "Esc",
}
## Keyboard labels that differ in the keyboard-only test mode ([KeyboardMode]).
const KEYBOARD_ONLY := {"camera_equip": "C", "camera_view": "Q"}
## Controller buttons of the game's actions (see [ButtonGlyph]).
const PAD := {
	"interact": "cross", "lighter": "square", "camera_equip": "triangle", "camera_view": "l2",
	"quit": "options", "back": "circle",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instances.append(self)


func _exit_tree() -> void:
	_instances.erase(self)


func _input(event: InputEvent) -> void:
	note(event)


## Records [param event] as the last meaningful input when it is one.
static func note(event: InputEvent) -> void:
	var next := pad
	if event is InputEventKey and event.pressed:
		next = false
	elif event is InputEventMouseButton and event.pressed:
		next = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > MOUSE_SWITCH_PX:
		next = false
	elif event is InputEventJoypadButton and event.pressed:
		next = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > STICK_SWITCH:
		next = true
	if next != pad:
		pad = next
		for i in _instances:
			if is_instance_valid(i):
				i.device_changed.emit(pad)


## The glyph for [param action] on the current device: a keyboard label ("E") or a
## controller button name ("cross").
static func glyph(action: String) -> String:
	if pad:
		return String(PAD.get(action, "cross"))
	if KeyboardMode.active and KEYBOARD_ONLY.has(action):
		return String(KEYBOARD_ONLY[action])
	return String(KEYS.get(action, "E"))
