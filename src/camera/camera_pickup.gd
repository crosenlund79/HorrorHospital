class_name CameraPickup
extends Node3D
## Operation 006: the folding camera where Claire finds it (on a nightstand in the ward).
## E picks it up: the prop goes, and the player's [AntiqueCamera] becomes hers.

const MODEL := preload("res://assets/models/antique_camera.glb")

var _model: Node3D


func _ready() -> void:
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	# set down on its bed, opened, a little askew (the model's origin is the body centre)
	_model.basis = Basis(Vector3.UP, deg_to_rad(28.0))
	_model.position = Vector3(0, 0.058, 0)
	Interactor.make_zone(self, Vector3(0.24, 0.16, 0.24), Vector3(0, 0.06, 0))


func interaction_prompt() -> String:
	return "Pick up camera"


func highlight_parts() -> Dictionary:
	return {"glow": _model.find_children("*", "MeshInstance3D", true, false), "outline": []}


func interact(_by: Node) -> void:
	var cam := AntiqueCamera.of(get_tree())
	if cam == null:
		return
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("player_hand_contact", global_position)
	cam.acquire()
	var it := get_tree().get_first_node_in_group(&"player")
	if it:
		var interactor := it.get_node_or_null("Interactor") as Interactor
		if interactor and interactor.prompt:
			interactor.prompt.hint("Look through the viewfinder", "camera_view", 7.0)
	queue_free()
