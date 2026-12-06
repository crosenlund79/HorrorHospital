class_name DarknessWatcher
extends Node
## Operation 006 (A4): Claire remarks once on the darkness of the hospital floor. After
## [member reminder_seconds] consecutive seconds without a usable light (the lighter, a
## lit ceiling bulb in sight and in range, or anything in the [code]light_sources[/code]
## group whose [code]is_lit()[/code] is true and that reaches the player), it cues
## [code]darkness_reminder[/code]. A light coming on resets the count and withdraws a line
## still waiting in the monologue's queue; once spoken it never plays again. The car and
## the basement are left out: the basement has its own, quicker lighter hint.

@export var reminder_seconds := 30.0
## Only above this height (the hospital floor; the basement is far below it).
@export var min_floor_y := -3.0
const LINE := "claire_darkness_reminder"
const CUE := "darkness_reminder"

var dark_seconds := 0.0
var done := false
var _queued := false


func _process(delta: float) -> void:
	if done:
		return
	var mono := Monologue.of(get_tree())
	if mono and mono.spoken.has(LINE):
		done = true
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or mono == null or player.global_position.y < min_floor_y:
		return
	if not bool(player.get("movement_enabled")):
		return    # scripted moments (opening, cinematics) do not count
	var el := Elevator.of(get_tree())
	if (el and el.player_inside()) or is_lit_around(player):
		dark_seconds = 0.0
		if _queued:
			mono.withdraw(LINE)
			_queued = false
		return
	dark_seconds += delta
	if dark_seconds >= reminder_seconds and not _queued:
		_queued = true
		mono.cue(CUE)


## True when a usable light reaches [param player].
func is_lit_around(player: Node3D) -> bool:
	for l in player.find_children("*", "Lighter", true, false):
		if (l as Lighter).lit:
			return true
	var eye := player.global_position + Vector3(0, 1.6, 0)
	var space := player.get_world_3d().direct_space_state
	for b in get_tree().get_nodes_in_group(HangingBulb.GROUP):
		var bulb := b as HangingBulb
		if bulb == null or not bulb.is_lit():
			continue
		if _reaches(space, eye, bulb.global_position + Vector3(0, -0.45, 0), bulb.light_range * 0.8, player):
			return true
	for s in get_tree().get_nodes_in_group(&"light_sources"):
		var n := s as Node3D
		if n and n.has_method("is_lit") and n.call("is_lit"):
			var r := float(n.get("light_reach")) if n.get("light_reach") != null else 4.0
			if _reaches(space, eye, n.global_position, r, player):
				return true
	return false


func _reaches(space: PhysicsDirectSpaceState3D, eye: Vector3, at: Vector3, reach: float, player: Node3D) -> bool:
	if eye.distance_to(at) > reach:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, at, HospitalRoom.WORLD_LAYER)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(at) < 0.35
