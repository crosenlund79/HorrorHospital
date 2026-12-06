class_name PropInteractable
extends Node3D
## A static prop the player can touch with E (the doll, the cane, the crib). It plays its
## interaction sound and emits [signal interacted]; encounters connect to that signal.

signal interacted(by: Node)

@export var model: PackedScene
@export var sound := ""
@export var zone_size := Vector3(0.4, 0.4, 0.4)
@export var zone_centre := Vector3(0, 0.2, 0)
## Box collider for walking and sight (zero = none).
@export var solid_size := Vector3.ZERO
@export var solid_centre := Vector3.ZERO
## What the contextual prompt says (A6).
@export var prompt := "Examine"

var interactions := 0


func _ready() -> void:
	if model:
		_model = model.instantiate() as Node3D
		add_child(_model)
	Interactor.make_zone(self, zone_size, zone_centre)
	if solid_size != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = HospitalRoom.WORLD_LAYER
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = solid_size
		cs.shape = box
		cs.position = solid_centre
		body.add_child(cs)
		add_child(body)


var _model: Node3D


func interaction_prompt() -> String:
	return prompt


func interact(by: Node) -> void:
	interactions += 1
	var ad := AudioDirector.of(get_tree())
	if ad and sound != "":
		ad.play_at(sound, global_transform * zone_centre)
	interacted.emit(by)
