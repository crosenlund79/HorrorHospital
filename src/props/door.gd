class_name Door
extends Node3D
## A hinged ward door (leaf from assets/models/door_leaves.glb, modelled around its hinge).
## E opens/closes it; scripts call open()/close()/set_locked(). The leaf is world collision
## (blocks walking, line of sight and the mannequins' routes) and moving Steam Audio
## geometry, so a closed door muffles sound.

signal state_changed(open: bool)

const LEAVES := preload("res://assets/models/door_leaves.glb")
const GEOMETRY_CLASS := "ResonanceDynamicGeometry"
const ACOUSTIC := "res://assets/acoustics/wood.tres"
const GROUP := &"doors"

@export var leaf_name := "RoomA"
## Direction of opening: +1 or -1 (rotation about +Y).
@export var open_sign := 1.0
@export var open_angle_deg := 95.0
@export var initial_angle_deg := 0.0
@export var locked := false
@export var open_seconds := 1.15
@export var close_seconds := 0.85
## Mannequin route waypoint that passes through this doorway ("" = none).
@export var nav_waypoint := ""

var angle_deg := 0.0
var hinge: Node3D
var leaf_body: AnimatableBody3D
var _tween: Tween
var _closing_sound_done := false


func _ready() -> void:
	add_to_group(GROUP)
	hinge = Node3D.new()
	hinge.name = "Hinge"
	add_child(hinge)
	leaf_body = AnimatableBody3D.new()
	leaf_body.name = "Leaf"
	leaf_body.collision_layer = HospitalRoom.WORLD_LAYER | Interactor.INTERACT_LAYER
	leaf_body.collision_mask = 0
	leaf_body.sync_to_physics = false
	hinge.add_child(leaf_body)
	var src := LEAVES.instantiate()
	var aabb := AABB()
	for part in ["Leaf_" + leaf_name, "LeafHardware_" + leaf_name]:
		var mi := src.find_child(part, true, false) as MeshInstance3D
		if mi == null:
			continue
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = Transform3D.IDENTITY
		leaf_body.add_child(mi)
		if part.begins_with("Leaf_"):
			aabb = mi.get_aabb()
			_add_acoustics(mi)
	src.free()
	if aabb.size != Vector3.ZERO:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = aabb.size + Vector3(0, 0, 0.01)
		cs.shape = box
		cs.position = aabb.get_center()
		leaf_body.add_child(cs)
	_set_angle(initial_angle_deg)
	_update_nav.call_deferred()


func is_open() -> bool:
	return angle_deg > 20.0


func interact(_by: Node) -> void:
	if locked:
		_sound("door_locked", 0.6)
		return
	if is_open():
		close()
	else:
		open()


## Where a hand takes hold (see [HandReach]): the handle, on the player's side.
func get_grip(by: Node, _hit: Vector3) -> Dictionary:
	var aabb := AABB()
	for c in leaf_body.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Leaf_"):
			aabb = (c as MeshInstance3D).get_aabb()
	var x := aabb.position.x + aabb.size.x * (0.9 if aabb.position.x >= -0.01 else 0.1)
	var from := (by as Node3D).global_position if by is Node3D else global_position
	var local_from := leaf_body.global_transform.affine_inverse() * from
	var s := 1.0 if local_from.z >= aabb.get_center().z else -1.0
	var local := Vector3(x, 1.0, aabb.get_center().z + s * (aabb.size.z * 0.5 + 0.045))
	return {"point": leaf_body.global_transform * local, "normal": (leaf_body.global_basis.z * s).normalized(),
		"kind": "handle", "motion": Vector3(0, -0.035, 0)}


func open(angle := -1.0, seconds := -1.0, sound := "door_open") -> void:
	var target := open_angle_deg if angle < 0.0 else angle
	_animate(target, open_seconds if seconds < 0.0 else seconds, Tween.TRANS_SINE, Tween.EASE_OUT)
	if sound != "":
		_sound(sound, 0.55)
	_update_nav(true)


func close(seconds := -1.0, sound := "door_close") -> void:
	_closing_sound_done = sound == ""
	_animate(0.0, close_seconds if seconds < 0.0 else seconds, Tween.TRANS_QUAD, Tween.EASE_IN, sound)


## Slams the door shut (scripted events).
func slam() -> void:
	close(0.28, "door_slam" if AudioDirector.has_sound("door_slam") else "door_close")


func set_locked(value: bool) -> void:
	locked = value


func _animate(target: float, seconds: float, trans: int, ease: int, close_sound := "") -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(func(a: float):
		_set_angle(a)
		if close_sound != "" and not _closing_sound_done and a < 9.0:
			_closing_sound_done = true
			_sound(close_sound, 0.5), angle_deg, target, maxf(seconds, 0.05)).set_trans(trans).set_ease(ease)
	_tween.tween_callback(func():
		state_changed.emit(is_open())
		_update_nav())


func _set_angle(a: float) -> void:
	angle_deg = a
	if hinge:
		hinge.rotation = Vector3(0.0, deg_to_rad(a) * open_sign, 0.0)


func _sound(sound: String, along: float) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad == null or leaf_body == null:
		return
	# at the handle side of the leaf, ~1 m up
	var aabb := AABB()
	for c in leaf_body.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Leaf_"):
			aabb = (c as MeshInstance3D).get_aabb()
	var local := Vector3(aabb.position.x + aabb.size.x * (along if aabb.position.x >= -0.01 else 1.0 - along), 1.0, 0.0)
	ad.play_at(sound, leaf_body.global_transform * local)


func _update_nav(force_open := false) -> void:
	if nav_waypoint == "" or not is_inside_tree():
		return
	var nav := get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	if nav:
		nav.set_door_state(nav_waypoint, self, force_open or is_open())


func _add_acoustics(mi: MeshInstance3D) -> void:
	if not ClassDB.class_exists(GEOMETRY_CLASS) or not ResourceLoader.exists(ACOUSTIC):
		return
	var geo: Node3D = ClassDB.instantiate(GEOMETRY_CLASS)
	geo.name = "Acoustic"
	geo.set("material", load(ACOUSTIC))
	mi.add_child(geo)
