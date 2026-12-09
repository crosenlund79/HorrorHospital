class_name ElevationDefinition
extends Resource
## One memory elevation (a floor of the Hall of Memories): which memories its doors
## initially lead to, in door order, and how its Goal room ascends. One `.tres` per
## elevation in `res://src/hall/elevations/`.

@export var index := 1
@export var title := ""
## Memory IDs in initial door order (north and south walls alternate, west to east).
@export var door_memories: PackedInt32Array = PackedInt32Array()
## The Goal room's way up: "staircase", "ladder", "elevator" or "rope".
@export_enum("staircase", "ladder", "elevator", "rope") var ascent := "staircase"
## Tint of the hallway's light (each elevation feels a little different).
@export var light_color := Color(0.86, 0.9, 1.0)
@export var light_energy := 1.0
