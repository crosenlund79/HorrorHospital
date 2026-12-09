class_name AntiqueCamera
extends Node3D
## Operation 006: the early-1900s folding hand camera Claire finds in the ward. It lives
## under the player's view camera (like the [Lighter]) and does nothing until it is picked
## up ([method acquire]). Then [code]camera_equip[/code] (Q / Triangle) takes it out or
## puts it away, and holding [code]camera_view[/code] (right mouse button / L2) raises it
## to the eye: the view narrows to the small direct-vision finder ([code]viewfinder.gdshader[/code]),
## walking slows and the look slows with the narrower view. It takes no pictures.
##
## Encounters listen to [signal viewing_changed] ([ViewfinderEncounter]).

signal viewing_changed(on: bool)
signal acquired

const GROUP := &"antique_camera"
const MODEL := preload("res://assets/models/antique_camera.glb")
const SHADER := preload("res://src/camera/viewfinder.gdshader")
## Camera-space places of the camera: put away (out of view), held low in the left hand,
## and at the eye (the finder's rear lens just in front of the right eye).
const AWAY := Vector3(-0.3, -0.62, -0.22)
const HELD := Vector3(-0.15, -0.19, -0.36)
const AT_EYE := Vector3(-0.0525, -0.061, -0.07)
## The finder's narrower view (degrees of vertical field) and its overlay's layer (below
## the found-footage pipeline, above the vision distortion).
const FINDER_FOV := 36.0
const OVERLAY_LAYER := 95
## Where the left hand holds it (model space: the body's left end).
const GRIP := Vector3(-0.09, -0.005, 0.02)

## The fixed left hand on the camera's left end: palm against it (+X), fingers forward.
const HAND_BASIS := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
const HAND_OFFSET := Vector3(-0.035, -0.01, 0.075)

@export var raise_seconds := 0.45
@export var view_seconds := 0.38

var owned := false
var equipped := false
var viewing := false
var model: Node3D
var _raise := 0.0
var _view := 0.0
var _base_fov := 62.0
var _cam: Camera3D
var _overlay: CanvasLayer
var _mat: ShaderMaterial
var _tw: Tween
var _view_tw: Tween


static func of(tree: SceneTree) -> AntiqueCamera:
	return tree.get_first_node_in_group(GROUP) as AntiqueCamera if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_cam = get_parent() as Camera3D
	if _cam:
		_base_fov = _cam.fov
	model = MODEL.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(m as MeshInstance3D).extra_cull_margin = 1.0
		(m as MeshInstance3D).layers = Lighter.HAND_LAYER
	# Operation 014: a fixed partial left hand holds it (the body is not drawn in first person)
	var hand := PlayerBody.fixed_hand("HandGrip_L", Lighter.HAND_LAYER)
	model.add_child(hand)
	hand.transform = Transform3D(HAND_BASIS, GRIP + HAND_OFFSET)
	_overlay = CanvasLayer.new()
	_overlay.name = "Viewfinder"
	_overlay.layer = OVERLAY_LAYER
	_overlay.visible = false
	add_child(_overlay)
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_overlay.add_child(bb)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("seed", randf() * 10.0)
	rect.material = _mat
	_overlay.add_child(rect)
	visible = false
	_apply()


## Claire picks the camera up: it is hers from now on, and comes out in her hand.
func acquire() -> void:
	if owned:
		return
	owned = true
	acquired.emit()
	equip(true)


func _unhandled_input(event: InputEvent) -> void:
	if not owned or not _player_free():
		return
	if event.is_action_pressed("camera_equip"):
		if viewing:
			set_viewing(false)
		equip(not equipped)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_view"):
		if not equipped:
			equip(true)
		set_viewing(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("camera_view") and viewing:
		set_viewing(false)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# the hold-to-view button let go while paused or in a menu
	if viewing and not Input.is_action_pressed("camera_view"):
		set_viewing(false)
	if viewing and not _player_free():
		set_viewing(false)


func _player_free() -> bool:
	var p := _player()
	return p != null and bool(p.get("look_enabled")) and not get_tree().paused


func _player() -> Node:
	return get_tree().get_first_node_in_group(&"player")


## Takes the camera out ([param on]) or puts it away.
func equip(on: bool) -> void:
	if not owned or on == equipped:
		return
	equipped = on
	if not on and viewing:
		set_viewing(false)
	_rustle()
	if _tw:
		_tw.kill()
	visible = true
	_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.tween_method(func(v: float): _raise = v; _apply(), _raise, 1.0 if on else 0.0, raise_seconds)
	if not on:
		_tw.tween_callback(func(): visible = equipped)


## Raises the camera to the eye ([param on]) or lowers it again.
func set_viewing(on: bool) -> void:
	if on == viewing or (on and not equipped):
		return
	viewing = on
	if _view_tw:
		_view_tw.kill()
	_overlay.visible = true
	_view_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_view_tw.tween_method(func(v: float): _view = v; _apply(), _view, 1.0 if on else 0.0,
			view_seconds if on else view_seconds * 0.7)
	if not on:
		_view_tw.tween_callback(func(): _overlay.visible = viewing)
	var p := _player()
	if p:
		p.set("speed_scale", 0.45 if on else 1.0)
		p.set("look_scale", FINDER_FOV / _base_fov if on else 1.0)
	viewing_changed.emit(on)


## How far the camera is held into view (0 put away .. 1 in the hand or at the eye).
func raise_amount() -> float:
	return _raise if visible else 0.0


## How far it is raised to the eye (0 .. 1).
func view_amount() -> float:
	return _view


## World position of the left hand's grip on the camera body.
func grip_position() -> Vector3:
	return model.global_transform * GRIP


func _apply() -> void:
	var held := AWAY.lerp(HELD, smoothstep(0.0, 1.0, _raise))
	var k := smoothstep(0.0, 1.0, _view)
	position = held.lerp(AT_EYE, k)
	# held: tilted a little towards the body; at the eye: square to the view
	basis = Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(14.0), deg_to_rad(4.0))).slerp(Basis.IDENTITY, k)
	# the finder only fills the eye once the camera is all but there; by then the body of the
	# camera is behind the eye's view and is not drawn
	var a := smoothstep(0.55, 1.0, _view)
	if model:
		model.visible = _view < 0.8
	_mat.set_shader_parameter("amount", a)
	var vp := get_viewport()
	if vp:
		var s := vp.get_visible_rect().size
		_mat.set_shader_parameter("aspect", s.x / maxf(s.y, 1.0))
	if _cam:
		_cam.fov = lerpf(_base_fov, FINDER_FOV, smoothstep(0.35, 1.0, _view))


func _rustle() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("player_cloth_rustle", global_position)
