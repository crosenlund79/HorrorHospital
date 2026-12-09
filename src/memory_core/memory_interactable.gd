class_name MemoryInteractable
extends Node3D
## A simple E-usable thing for memory interiors (a lever, a bell, a cabinet, a note):
## an interaction zone, a prompt and a callback. Built by [method MemoryKit.usable].

signal used(by: Node)

var prompt := "Examine"
var enabled := true
## Meshes that catch the highlight.
var glow_meshes: Array = []


func interaction_prompt() -> String:
	return prompt


func highlight_parts() -> Dictionary:
	return {"glow": glow_meshes, "outline": [], "focus": {}}


func interact(by: Node) -> void:
	if enabled:
		used.emit(by)
