class_name Interactor
extends Node3D
## E-key interaction from the player's view: a ray from the camera that walls block.
## The first hit's collider, or its nearest ancestor with an interact(by) method, is used.

const INTERACT_LAYER := 1 << 2       # physics layer 3: interaction-only colliders
const RANGE := 2.1

signal interacted(target: Node)

@export var camera_path: NodePath
var enabled := true
var _camera: Camera3D
var _last_hit := Vector3.ZERO


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D


func _unhandled_input(event: InputEvent) -> void:
	if enabled and event.is_action_pressed("interact"):
		try_interact()


## Interacts with what the player is looking at; returns the target or null. With a
## [PlayerBody], a hand reaches for it first and the interaction happens on contact.
func try_interact() -> Node:
	var target := find_target()
	if target == null:
		return null
	var by: Node = owner if owner else get_parent()
	var body := by.get_node_or_null("Body") as PlayerBody if by else null
	if body and body.hands:
		if body.hands.busy:
			return null
		if body.hands.reach(target, _last_hit, func():
				if is_instance_valid(target):
					target.call("interact", by)
					interacted.emit(target)):
			return target
	target.call("interact", by)
	interacted.emit(target)
	return target


func find_target() -> Node:
	var cam := _camera if _camera else get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.global_position
	var to := from - cam.global_basis.z * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, HospitalRoom.WORLD_LAYER | INTERACT_LAYER)
	q.collide_with_areas = true
	var body := get_parent()
	if body is CollisionObject3D:
		q.exclude = [(body as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	_last_hit = hit["position"]
	return interactive_of(hit["collider"])


static func interactive_of(n: Object) -> Node:
	var node := n as Node
	while node != null:
		if node.has_method("interact"):
			return node
		node = node.get_parent()
	return null


## An interaction-only box collider (does not block sight or movement).
static func make_zone(parent: Node3D, size: Vector3, centre: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "InteractZone"
	body.collision_layer = INTERACT_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = centre
	body.add_child(cs)
	parent.add_child(body)
	return body
