class_name CabinCinematic
extends Node3D
## The cabin scene after the End of Prologue card (Operation 003). A first-person shot,
## no control: she wakes with her head on the desk, sideways, out of focus. The cabin
## breathes - rain on the far window, the lake under the moon, the old timber, the
## forest. The ice settles in the glass. She lifts her head; her hands rest on the desk.
## One key of the typewriter strikes by itself. Silence. Another. Cut to black.
## Nothing is explained. Esc quits afterwards (as everywhere).

signal finished

@export var room_path: NodePath = ^"../Room"
@export var body_path: NodePath = ^"../Body"

@onready var mount: Node3D = $Mount
@onready var camera: Camera3D = $Mount/Camera3D

var room: CabinRoom
var body: CabinBody
var _black: ColorRect
var _attrs := CameraAttributesPractical.new()
var _focus := 0.0          # 0 = blurred, 1 = sharp
var _lift := 0.0
var _lean := 0.0           # 0..1: drawn slowly towards the page
var _t := 0.0
var _breath_amp := 1.0
var _rain: Array[SpatialEmitter] = []
var _hands: Array[Vector3] = []
var _fixed: Array[Node3D] = []

# camera poses: slumped (head on the desk, on its side) and sitting up over the page
var _slump := Transform3D()
var _up := Transform3D()
var _read := Transform3D()


func _ready() -> void:
	room = get_node_or_null(room_path) as CabinRoom
	body = get_node_or_null(body_path) as CabinBody
	# Operation 014: the seated body is for its shadow only; her hands on the desk are
	# fixed partial hands, moved rigidly (no arms in view, nothing bends out of shape)
	camera.cull_mask &= ~(PlayerBody.HEAD_LAYER | PlayerBody.BODY_LAYER)
	for side in ["L", "R"]:
		var h := PlayerBody.fixed_hand("HandRest_" + side, 1)
		add_child(h)
		h.visible = false
		_fixed.append(h)
	camera.current = true
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)
	_attrs.dof_blur_far_enabled = true
	_attrs.dof_blur_near_enabled = true
	_attrs.dof_blur_amount = 0.2
	_run.call_deferred()


func _poses() -> void:
	var top := room.desk_top
	var tw := room.typewriter.global_position
	# slumped: the right cheek just above the wood, looking across the desk to the window
	var eye := Vector3(room.DESK_POS.x + 0.2, top + 0.075, -0.13)
	var look := room.window_centre + Vector3(0.0, -0.45, 0.25)
	var b := Basis.looking_at(look - eye, Vector3.UP)
	b = b * Basis(Vector3.BACK, deg_to_rad(74.0))
	_slump = Transform3D(b, eye)
	# sitting up a little, leaning over the desk, eyes on the page in the typewriter
	var eye2 := Vector3(room.DESK_POS.x + 0.42, top + 0.3, tw.z - 0.02)
	var page := tw + Vector3(0.1, 0.0, 0.0)
	var b2 := Basis.looking_at(page - eye2, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(4.0))
	_up = Transform3D(b2, eye2)
	# drawn towards the page: the typed line, the hands still at the bottom of the view
	var pg := room.paper as MeshInstance3D
	var page_box: AABB = pg.global_transform * pg.get_aabb() if pg else AABB(tw, Vector3.ZERO)
	var line := Vector3(page_box.get_center().x, page_box.end.y - 0.016, page_box.get_center().z) if pg else tw + Vector3(0.03, 0.105, 0.0)
	var eye3 := line + Vector3(0.31, 0.13, -0.01)
	_read = Transform3D(Basis.looking_at(line - eye3, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(3.0)), eye3)
	if body:
		# slumped: one arm by the head, the other towards the glass; sitting up: both
		# hands rest in front of the typewriter, well clear of it
		_hands = [Vector3(room.DESK_POS.x + 0.12, top, 0.3), Vector3(room.DESK_POS.x + 0.2, top, -0.36),
				Vector3(room.DESK_POS.x + 0.17, top, 0.21), Vector3(room.DESK_POS.x + 0.18, top, -0.2)]


func _process(delta: float) -> void:
	_t += delta
	if room == null:
		return
	# breathing (slower and deeper while still half asleep)
	var breath := sin(_t * TAU / lerpf(5.2, 4.0, _lift)) * _breath_amp
	var base := _slump.interpolate_with(_up, smoothstep(0.0, 1.0, _lift))
	if _lean > 0.0:
		base = base.interpolate_with(_read, smoothstep(0.0, 1.0, _lean))
	var bob := Vector3(0, breath * lerpf(0.0025, 0.004, _lift), 0)
	mount.global_transform = Transform3D(base.basis * Basis(Vector3.RIGHT, breath * 0.004), base.origin + bob)
	# the eyes settle on the page: the view narrows a little as she leans in
	camera.fov = lerpf(60.0, 46.0, smoothstep(0.0, 1.0, _lean))
	if body:
		body.lift = _lift
		if _hands.size() == 4:
			var k := smoothstep(0.0, 1.0, _lift)
			body.hand_l = _hands[0].lerp(_hands[2], k)
			body.hand_r = _hands[1].lerp(_hands[3], k)
			_place_hands(k)
	_apply_focus()


## The fixed hands lie palm down where the body's hands rest, fingers away from her
## (-X, towards the window), turned a little inwards; the wrists a little nearer to her
## than the body's own, so the cut cuffs stay below the frame.
func _place_hands(k: float) -> void:
	if _fixed.size() != 2:
		return
	for i in 2:
		var at: Vector3 = _hands[i].lerp(_hands[i + 2], k)
		var inward := deg_to_rad(14.0) * (1.0 if i == 0 else -1.0)
		# hand frame: fingers -Z -> world -X, palm -Y -> down
		var b := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))
		_fixed[i].global_transform = Transform3D(Basis(Vector3.UP, inward) * b, at + Vector3(0.08, 0.022, 0.03 if i == 0 else -0.01))
		_fixed[i].visible = true


func _apply_focus() -> void:
	# the footage pipeline owns the camera's attributes when on; borrow its depth of field
	var a := camera.attributes as CameraAttributesPractical
	if a == null:
		camera.attributes = _attrs
		a = _attrs
	var target := 0.42 if _lift < 0.5 else 0.36
	a.dof_blur_far_enabled = true
	a.dof_blur_near_enabled = true
	a.dof_blur_far_distance = lerpf(0.05, target + 0.5, _focus)
	a.dof_blur_far_transition = lerpf(0.25, 1.8, _focus)
	a.dof_blur_near_distance = lerpf(4.0, maxf(target - 0.22, 0.05), _focus)
	a.dof_blur_near_transition = lerpf(1.0, 0.12, _focus)
	a.dof_blur_amount = lerpf(0.28, 0.06, _focus)


func _run() -> void:
	if room == null:
		return
	_poses()
	var ad := AudioDirector.of(get_tree())
	if ad:
		_rain.append(ad.loop_at("rain_glass", room.window_centre + Vector3(-0.05, 0, 0), {"gain_db": 4.0, "steam": "exterior"}))
		_rain.append(ad.loop_at("rain_outside", room.window_centre + Vector3(-4.0, -0.6, 1.5), {"gain_db": 2.0, "steam": "exterior"}))
	# eyes open (twice: the first time they fall shut again)
	await _wait(2.4)
	if ad:
		ad.play_2d("claire_wake")
	await _eyes(0.25, 1.4)
	await _wait(0.9)
	await _eyes(1.0, 0.35)
	await _wait(1.6)
	await _eyes(0.0, 2.2)
	_tween("_focus", 0.55, 7.0)
	await _wait(6.5)
	# the ice settles in the glass
	if ad:
		ad.play_at("whiskey_ice", room.glass.global_position + Vector3(0, 0.05, 0))
	_settle_ice()
	await _wait(5.0)
	# she lifts her head, slowly
	_tween("_focus", 1.0, 6.0)
	_tween("_lift", 1.0, 6.5, Tween.TRANS_SINE)
	await _wait(7.0)
	# drawn to the page: she reads the last line
	_tween("_lean", 1.0, 8.0)
	await _wait(10.5)
	# one key, by itself: the type bar strikes the page in front of her
	_strike(ad)
	await _wait(0.35)
	# she pulls back - her hands lie on the desk, nowhere near the keys
	_tween("_lean", 0.1, 1.6)
	# silence: everything seems to hold its breath
	var amb := AmbienceDirector.of(get_tree())
	if amb:
		amb.duck(-14.0, 1.2)
	for e in _rain:
		if e:
			e.fade_to(e.volume_db - 9.0, 1.2)
	_breath_amp = 0.25
	await _wait(5.2)
	_strike(ad)
	await _wait(0.42)
	# cut to black
	_black.modulate.a = 1.0
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	finished.emit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Eyelids: 0 = open, 1 = closed.
func _eyes(closed: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", closed, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _tween(prop: String, to: float, seconds: float, trans := Tween.TRANS_SINE) -> void:
	create_tween().tween_property(self, prop, to, seconds).set_trans(trans).set_ease(Tween.EASE_IN_OUT)


func _settle_ice() -> void:
	if room.ice.is_empty():
		return
	var c := room.ice[0]
	var tw := c.create_tween()
	tw.tween_property(c, "position", c.position + Vector3(0.002, -0.0025, -0.0015), 0.18).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(c, "rotation", c.rotation + Vector3(0.12, 0.05, -0.08), 0.22)


## One type bar flies up to the platen and back; the carriage steps one letter.
func _strike(ad: AudioDirector) -> void:
	if ad and room.typewriter:
		ad.play_at("typewriter_key", room.typewriter.global_position + Vector3(0, 0.1, 0))
	if room.typebar:
		var bar := room.typebar
		var rest := bar.rotation
		var tw := bar.create_tween()
		tw.tween_property(bar, "rotation", rest + Vector3(deg_to_rad(34.0), 0, 0), 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(bar, "rotation", rest, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for n in [room.carriage, room.paper]:
		if n:
			var tw2 := (n as Node3D).create_tween()
			tw2.tween_interval(0.05)
			tw2.tween_property(n, "position:x", (n as Node3D).position.x - 0.00254, 0.03)
