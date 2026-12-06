class_name ElevatorButton
extends Node3D
## One push button of the elevator (car panel or landing call button). E presses it: it
## sinks a few millimetres, clicks, and tells the [Elevator] which button it was.

signal pressed(button: ElevatorButton)

## "4", "3", "2", "1", "0", "m1", "Alarm", "Stop" or "call".
var label := ""
## For call buttons: the floor of their landing.
var landing_floor := 0
var _mesh: Node3D
var _rest := Vector3.ZERO
var _push_dir := Vector3.ZERO


static func wrap(mesh: Node3D, p_label: String, push_dir: Vector3, p_floor := 0) -> ElevatorButton:
	var b := ElevatorButton.new()
	b.name = "Button_" + p_label + ("" if p_label != "call" else str(p_floor))
	b.label = p_label
	b.landing_floor = p_floor
	var parent := mesh.get_parent()
	parent.add_child(b)
	b.transform = mesh.transform
	mesh.reparent(b, true)
	b._mesh = mesh
	b._rest = mesh.position
	b._push_dir = push_dir
	b._zone = Interactor.make_zone(b, Vector3(0.06, 0.06, 0.06), Vector3.ZERO)
	return b


var _zone: StaticBody3D


## Resizes the (invisible) hit box (A5): larger than the button itself, so aiming need not
## be pixel-exact, but never overlapping its neighbours.
func set_zone_size(size: Vector3) -> void:
	if _zone == null:
		return
	var cs := _zone.get_child(0) as CollisionShape3D
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box


func zone_size() -> Vector3:
	if _zone == null:
		return Vector3.ZERO
	return ((_zone.get_child(0) as CollisionShape3D).shape as BoxShape3D).size


func interaction_prompt() -> String:
	if label == "call":
		return "Call the lift"
	if label == "Alarm":
		return "Press the alarm"
	if label == "Stop":
		return "Press stop"
	return "Press " + ("-1" if label == "m1" else label)


func highlight_parts() -> Dictionary:
	var meshes: Array = []
	if _mesh is MeshInstance3D:
		meshes.append(_mesh)
	elif _mesh:
		meshes = _mesh.find_children("*", "MeshInstance3D", true, false)
	return {"glow": meshes, "outline": []}


func interact(_by: Node) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("elev_button", self, {"volume_db": 0.0})
	if _mesh:
		var tw := create_tween()
		tw.tween_property(_mesh, "position", _rest + _push_dir * 0.004, 0.06)
		tw.tween_interval(0.12)
		tw.tween_property(_mesh, "position", _rest, 0.15)
	pressed.emit(self)
