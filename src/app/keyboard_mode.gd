class_name KeyboardMode
extends RefCounted
## Keyboard-only test mode: a development and playtesting utility for running the game
## where the mouse cannot be captured (a cloud PC streamed through a browser). Chosen in
## Settings > Keyboard-only test mode and kept in user://settings.cfg ([GameSettings]).
##
## While it is on: the arrow keys turn the view ([FirstPersonPlayer]); Q, held, raises the
## camera's viewfinder (the right mouse button's job) and C takes the camera out or puts it
## away (Q's usual job); the mouse is never captured, only hidden in play, and mouse
## movement and clicks do nothing in play. Menus are driven by Tab / Shift+Tab, the arrow
## keys, Enter and Escape (Godot's ui_* actions). Every other binding is unchanged, and
## turning the mode off restores the standard bindings.

## Arrow keys for looking (actions read only while the mode is on).
const LOOK := {
	&"kb_look_left": KEY_LEFT, &"kb_look_right": KEY_RIGHT,
	&"kb_look_up": KEY_UP, &"kb_look_down": KEY_DOWN,
}

## True while the mode is on (set by [method apply]).
static var active := false
## Mouse-button events taken off the actions while the mode is on (put back when it is off).
static var _mouse_events := {}      # action -> Array[InputEvent]


## Whether the mode is chosen in the saved settings.
static func enabled() -> bool:
	return bool(GameSettings.get_value("keyboard", "enabled"))


## Sets the input bindings to match the saved setting (called with the other settings).
static func apply() -> void:
	active = enabled()
	for a: StringName in LOOK:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.0)
			_bind(a, LOOK[a], true)
	# the camera: Q, held, looks through the viewfinder; C takes it out or puts it away
	_bind(&"camera_view", KEY_Q, active)
	_bind(&"camera_equip", KEY_Q, not active)
	_bind(&"camera_equip", KEY_C, active)
	# no mouse button does anything in play (a stray click in a streamed browser window)
	for action: StringName in [&"camera_view"]:
		if active and not _mouse_events.has(action):
			var taken: Array[InputEvent] = []
			for e in InputMap.action_get_events(action):
				if e is InputEventMouseButton:
					taken.append(e)
					InputMap.action_erase_event(action, e)
			_mouse_events[action] = taken
		elif not active and _mouse_events.has(action):
			for e: InputEvent in _mouse_events[action]:
				InputMap.action_add_event(action, e)
			_mouse_events.erase(action)


## The mouse mode for play: captured normally, only hidden in this mode.
static func capture_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_HIDDEN if active else Input.MOUSE_MODE_CAPTURED


## True when the mouse is in its play mode (captured, or hidden in this mode).
static func in_play_mode() -> bool:
	return Input.mouse_mode == capture_mode()


## Makes every control under [param root] reachable with Tab and the arrow keys and focuses
## the first one (used for panels that normally keep keyboard focus out, like F10's).
static func make_focusable(root: Node) -> void:
	var first: Control = null
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c is TabContainer:
			# the tab bar takes the focus: left / right switch the tabs
			c.focus_mode = Control.FOCUS_NONE
			c = (c as TabContainer).get_tab_bar()
		if c is BaseButton or (c is Range and not c is ScrollBar) or c is TabBar:
			c.focus_mode = Control.FOCUS_ALL
			if first == null and c.is_visible_in_tree():
				first = c
	if first:
		first.grab_focus()


static func _bind(action: StringName, key: Key, on: bool) -> void:
	if not InputMap.has_action(action):
		return
	var found: InputEventKey = null
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and ((e as InputEventKey).physical_keycode == key or (e as InputEventKey).keycode == key):
			found = e
	if on and found == null:
		var k := InputEventKey.new()
		k.physical_keycode = key
		InputMap.action_add_event(action, k)
	elif not on and found != null:
		InputMap.action_erase_event(action, found)
