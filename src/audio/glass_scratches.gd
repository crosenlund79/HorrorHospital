class_name GlassScratches
extends Node3D
## Irregular fingernail scratching on the outside of the window glass.
## Each event moves the emitter to a new point on one of the panes and plays a random
## scratch take; occasionally a short burst of 2-3 nearby scratches. The nails are outside,
## but what reaches the room is the pane itself vibrating, so the emitter sits just inside
## the glass (unfiltered, sharply localisable) rather than behind it.

## Exterior pane rectangles in this node's local space: Rect2(x0, y0, width, height).
@export var panes: Array[Rect2] = []
## Local z of the radiating point relative to the pane (positive = into the room).
@export var surface_z := 0.04
@export var first_delay_range := Vector2(7.0, 14.0)
@export var gap_range := Vector2(9.0, 32.0)
@export var burst_chance := 0.35
@export var emitter_path: NodePath

var _rng := RandomNumberGenerator.new()
var _emitter: SpatialEmitter
var _timer: Timer
var _burst_left := 0
var _last_point := Vector2.ZERO


func _ready() -> void:
	_rng.randomize()
	_emitter = get_node(emitter_path)
	_emitter.set_sounds(PackedStringArray(["scratch_1", "scratch_2", "scratch_3", "scratch_4"]))
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timeout)
	_timer.start(_rng.randf_range(first_delay_range.x, first_delay_range.y))


## Picks a point on a pane (local space). Near the previous point while bursting.
func pick_point(near_previous: bool) -> Vector3:
	if panes.is_empty():
		return Vector3(0.0, 0.0, surface_z)
	var p: Vector2
	if near_previous:
		p = _last_point + Vector2(_rng.randf_range(-0.18, 0.18), _rng.randf_range(-0.15, 0.1))
		p = _clamp_to_panes(p)
	else:
		var r: Rect2 = panes[_rng.randi_range(0, panes.size() - 1)]
		var inset := Vector2(0.04, 0.04)
		p = Vector2(_rng.randf_range(r.position.x + inset.x, r.end.x - inset.x),
				_rng.randf_range(r.position.y + inset.y, r.end.y - inset.y))
	_last_point = p
	return Vector3(p.x, p.y, surface_z)


func _clamp_to_panes(p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for r in panes:
		var c := Vector2(clampf(p.x, r.position.x + 0.03, r.end.x - 0.03), clampf(p.y, r.position.y + 0.03, r.end.y - 0.03))
		var d := c.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = c
	return best


func _on_timeout() -> void:
	var bursting := _burst_left > 0
	_emitter.position = pick_point(bursting)
	_emitter.play()
	if bursting:
		_burst_left -= 1
	elif _rng.randf() < burst_chance:
		_burst_left = _rng.randi_range(1, 2)
	if _burst_left > 0:
		_timer.start(_rng.randf_range(1.2, 3.5))
	else:
		_timer.start(_rng.randf_range(gap_range.x, gap_range.y))
