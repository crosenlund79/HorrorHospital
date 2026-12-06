class_name Rumble
extends RefCounted
## Restrained controller vibration (D4), off with the setting. Weak (high-frequency) and
## strong (low-frequency) motors 0..1; every connected controller. Used sparingly: the
## lift's travel, heavy impacts, the violent mannequin scare.

static var enabled := true


## A single pulse.
static func pulse(weak: float, strong: float, seconds: float) -> void:
	if not enabled:
		return
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(seconds, 0.02))


static func stop() -> void:
	for d in Input.get_connected_joypads():
		Input.stop_joy_vibration(d)
