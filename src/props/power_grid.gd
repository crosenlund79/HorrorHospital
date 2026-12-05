class_name PowerGrid
extends Node
## Mains power for the ward, switched by the master fuse (or a script). Lights keep their
## own switch state: they are lit only while switched on AND powered.

signal power_changed(powered: bool)

const GROUP := &"power_grid"

@export var powered := true


static func of(tree: SceneTree) -> PowerGrid:
	return tree.get_first_node_in_group(GROUP) as PowerGrid if tree else null


func _enter_tree() -> void:
	add_to_group(GROUP)


func set_powered(value: bool) -> void:
	if value == powered:
		return
	powered = value
	power_changed.emit(powered)
