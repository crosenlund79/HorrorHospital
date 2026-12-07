extends Node3D
## Operation 012: one teddy bear (one button eye, the ribbon faded) that is never where it
## was. While Claire cannot see it, and is not close to where it is or where it goes, it is
## moved to another of the spots under the sibling "TeddySpots" - preferably one ahead of
## her, somewhere she will come to. Once she has found it in a second place she notices.

signal moved(spot: String)

@export var enabled := true
@export var spots_path: NodePath = ^"../TeddySpots"
@export var interval := Vector2(45.0, 120.0)

var spot := ""
var sightings: Dictionary = {}       # spot name -> true (seen there, near)
var _spots: Array[Marker3D] = []
var _ctx: EventContext
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _noticed := false


func _ready() -> void:
	_rng.randomize()
	_ctx = EventContext.new(self)
	var holder := get_node_or_null(spots_path)
	if holder:
		for c in holder.get_children():
			if c is Marker3D:
				_spots.append(c)
	if not _spots.is_empty():
		_place(_spots[0])
	_t = _rng.randf_range(interval.x, interval.y)


func _process(delta: float) -> void:
	var p := ChildrensWing.player(get_tree())
	if p == null:
		return
	var eye := _ctx.eye()
	var here := global_position + Vector3(0, 0.15, 0)
	if here.distance_to(eye) < 6.0 and _ctx.is_seen(PackedVector3Array([here]), -6.0):
		if not sightings.has(spot):
			sightings[spot] = true
			if sightings.size() >= 2 and not _noticed:
				_noticed = true
				var m := Monologue.of(get_tree())
				if m:
					m.cue("cw:teddy")
	if not enabled or not (ChildrensWing.contains(p.global_position) or p.global_position.x < -5.5):
		return
	_t -= delta
	if _t <= 0.0:
		_t = _rng.randf_range(interval.x, interval.y)
		relocate()


## Moves the bear to an unseen spot away from Claire (returns false when it cannot now).
func relocate(force := false) -> bool:
	var eye := _ctx.eye()
	var here := global_position + Vector3(0, 0.15, 0)
	if not force and (here.distance_to(eye) < 4.0 or _ctx.is_seen(PackedVector3Array([here]), 10.0)):
		return false
	var options: Array[Marker3D] = []
	for s in _spots:
		if String(s.name) == spot:
			continue
		var at := s.global_position + Vector3(0, 0.15, 0)
		var d := at.distance_to(eye)
		if d < 4.0 or d > 13.0:
			continue
		if not force and _ctx.is_seen(PackedVector3Array([at]), 10.0):
			continue
		options.append(s)
	if options.is_empty():
		return false
	_place(options[_rng.randi() % options.size()])
	return true


func _place(m: Marker3D) -> void:
	global_transform = m.global_transform
	spot = String(m.name)
	moved.emit(spot)
