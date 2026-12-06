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


func interaction_prompt() -> String:
	return "Open door"


## (the leaf is part of the building: nothing of its own to mark)
func highlight_parts() -> Dictionary:
	return {}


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
