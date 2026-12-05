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


## Kind of hold for [HandReach]: "grab" (lifted a little), "press", "handle"...
@export var grip_kind := "grab"
## Where the hand takes hold, in this node's space (zero = the zone centre).
@export var grip_point := Vector3.ZERO
## Lift the prop a little while holding it.
@export var lift := true

var _model: Node3D


func get_grip(_by: Node, hit: Vector3) -> Dictionary:
	var g := {"kind": grip_kind}
	g["point"] = global_transform * (grip_point if grip_point != Vector3.ZERO else zone_centre) if grip_kind != "press" else hit
	if lift and _model:
		g["carry"] = _model
		g["carry_offset"] = Vector3(0, 0.045, 0)
	return g


func interact(by: Node) -> void:
	interactions += 1
	var ad := AudioDirector.of(get_tree())
	if ad and sound != "":
		ad.play_at(sound, global_transform * zone_centre)
	interacted.emit(by)
