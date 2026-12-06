class_name FuseBox
extends Node3D
## The ward's master fuse: an open knife switch on a timber board (assets/models/fuse_box.glb,
## origin on the wall, +Z out of the wall). E throws the lever; it switches the PowerGrid.

const MODEL := preload("res://assets/models/fuse_box.glb")
const OFF_ANGLE := deg_to_rad(112.0)

var lever: Node3D
var _hum: SpatialEmitter
var _tween: Tween


func _ready() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	lever = model.find_child("Lever", true, false) as Node3D
	Interactor.make_zone(self, Vector3(0.56, 0.74, 0.2), Vector3(0, 0, 0.1))
	var grid := PowerGrid.of(get_tree())
	if grid:
		grid.power_changed.connect(_on_power)
		_on_power.call_deferred(grid.powered, false)


func interaction_prompt() -> String:
	var grid := PowerGrid.of(get_tree())
	return "Switch off the power" if grid == null or grid.powered else "Switch on the power"


## Highlight (A1): the lever only.
func highlight_parts() -> Dictionary:
	var meshes: Array = []
	if lever is MeshInstance3D:
		meshes.append(lever)
	elif lever:
		meshes = lever.find_children("*", "MeshInstance3D", true, false)
	return {"glow": meshes, "outline": []}


func interact(_by: Node) -> void:
	var grid := PowerGrid.of(get_tree())
	if grid:
		grid.set_powered(not grid.powered)


func _on_power(powered: bool, animate := true) -> void:
	var ad := AudioDirector.of(get_tree())
	if lever:
		if _tween:
			_tween.kill()
		var target := 0.0 if powered else OFF_ANGLE
		if animate:
			_tween = create_tween()
			_tween.tween_property(lever, "rotation:x", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			lever.rotation.x = target
	if ad and animate:
		ad.play_at("fuse_on" if powered else "fuse_off", global_transform * Vector3(0, 0.05, 0.08))
	if powered and _hum == null and ad:
		_hum = ad.loop_at("power_hum", self, {"fade_in": 1.0})
	elif not powered and _hum != null and ad:
		ad.release(_hum, 0.15)
		_hum = null
