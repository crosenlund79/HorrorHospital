class_name LockedDoor
extends Node3D
## A door that never opens (store, linen room, the stairwell exit): E rattles it.
## Interaction-only collider; the leaf itself is part of the building mesh.
## With [member opens] (the corridor's end door, see [PrologueEnd]) it does not rattle:
## it reports the interaction and whoever listens opens it.

signal interacted(by: Node)

@export var size := Vector3(0.9, 2.1, 0.1)
@export var sound := "door_locked"
@export var opens := false


func _ready() -> void:
	add_to_group(&"locked_doors")
	Interactor.make_zone(self, size, Vector3(0, size.y * 0.5, 0))


## The handle: where the view ray hit the door, at handle height (see [HandReach]).
func get_grip(by: Node, hit: Vector3) -> Dictionary:
	var from := (by as Node3D).global_position if by is Node3D else hit
	var n := global_basis.z
	if n.dot(from - global_position) < 0.0:
		n = -n
	var local := global_transform.affine_inverse() * hit
	local.y = 1.0
	local.z = (size.z * 0.5 + 0.04) * signf(global_basis.z.dot(n))
	return {"point": global_transform * local, "normal": n, "kind": "handle", "motion": Vector3(0, -0.04, 0)}


func interact(by: Node) -> void:
	if opens:
		interacted.emit(by)
		return
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound, global_position + Vector3(0, 1.0, 0))


## Scripted: rattling and pounding from the other side or by an unseen hand.
func rattle(sound_name := "") -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound_name if sound_name != "" else sound, global_position + Vector3(0, 1.0, 0))
