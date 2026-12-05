class_name LockedDoor
extends Node3D
## A door that never opens (store, linen room, the stairwell exit): E rattles it.
## Interaction-only collider; the leaf itself is part of the building mesh.

@export var size := Vector3(0.9, 2.1, 0.1)
@export var sound := "door_locked"


func _ready() -> void:
	add_to_group(&"locked_doors")
	Interactor.make_zone(self, size, Vector3(0, size.y * 0.5, 0))


func interact(_by: Node) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound, global_position + Vector3(0, 1.0, 0))


## Scripted: rattling and pounding from the other side or by an unseen hand.
func rattle(sound_name := "") -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound_name if sound_name != "" else sound, global_position + Vector3(0, 1.0, 0))
