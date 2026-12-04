extends Node3D
## Drives the imported wall clock's hands from the system clock (second hand ticks).

@onready var _hours: Node3D = find_child("wall_clock_hours_hand", true, false)
@onready var _minutes: Node3D = find_child("wall_clock_minute_hand", true, false)
@onready var _seconds: Node3D = find_child("wall_clock_second_hand", true, false)


func _process(_delta: float) -> void:
	var t := Time.get_time_dict_from_system()
	var s := float(t.second)
	var m := float(t.minute) + s / 60.0
	var h := float(t.hour % 12) + m / 60.0
	# hands rotate clockwise when viewed from the front (+Z): negative about Z
	if _seconds:
		_seconds.rotation.z = -TAU * s / 60.0
	if _minutes:
		_minutes.rotation.z = -TAU * m / 60.0
	if _hours:
		_hours.rotation.z = -TAU * h / 12.0
