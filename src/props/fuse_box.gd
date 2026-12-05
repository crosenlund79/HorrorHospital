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


## The lever's grip, thrown up or down with it (see [HandReach]).
func get_grip(_by: Node, _hit: Vector3) -> Dictionary:
	var point := global_transform * Vector3(0, 0.12, 0.12)
	if lever:
		var aabb := AABB()
		var first := true
		for mi in lever.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			aabb = box if first else aabb.merge(box)
			first = false
		if not first:
			# the end of the lever furthest from its pivot
			var pivot := lever.global_position
			var best := aabb.get_center()
			var best_d := -1.0
			for i in 8:
				var corner := aabb.get_endpoint(i)
				if corner.distance_to(pivot) > best_d:
					best_d = corner.distance_to(pivot)
					best = corner
			point = aabb.get_center().lerp(best, 0.75)
	var grid := PowerGrid.of(get_tree())
	var down := grid != null and grid.powered
	return {"point": point, "normal": global_basis.z, "kind": "lever",
		"motion": Vector3(0, -0.12 if down else 0.12, 0)}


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
