class_name MannequinNav
extends Node3D
## Hand-authored route graph and resting places for the mannequin.
##
## Children are Marker3D nodes:
## - waypoints (metadata `links`: PackedStringArray of other waypoint names; links are
##   two-way and must be walkable in a straight line);
## - anchors (metadata `pose`: a MannequinPoses name, `via`: the waypoint it is reached
##   from). An anchor's position is where the figure stands (or sits) and its basis gives
##   the facing (+Z forward). Seated anchors are approached from 0.25 m in front.

const SIT_APPROACH := 0.25
const GROUP := &"mannequin_nav"

var waypoints: Dictionary = {}   # name -> Vector3
var anchors: Array[Dictionary] = []
var _astar := AStar3D.new()
var _ids: Dictionary = {}        # name -> id
var _names: Dictionary = {}      # id -> name
## Doorway waypoints and the doors through them: name -> {Door: open}. A doorway is
## blocked while every door in it is closed.
var _doors: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	rebuild()


## Called by [Door]: the passage through [param waypoint] is open while any of its doors is.
func set_door_state(waypoint: String, door: Object, open: bool) -> void:
	if not _ids.has(waypoint):
		return
	if not _doors.has(waypoint):
		_doors[waypoint] = {}
	_doors[waypoint][door] = open
	_astar.set_point_disabled(_ids[waypoint], is_blocked(waypoint))


func is_blocked(waypoint: String) -> bool:
	if not _doors.has(waypoint):
		return false
	for d in _doors[waypoint]:
		if _doors[waypoint][d]:
			return false
	return true


func rebuild() -> void:
	waypoints.clear()
	anchors.clear()
	_astar.clear()
	_ids.clear()
	_names.clear()
	for c in get_children():
		var m := c as Marker3D
		if m == null:
			continue
		if m.has_meta("pose"):
			var fwd := m.global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var pose_name := String(m.get_meta("pose"))
			var approach := m.global_position
			if pose_name == "sit":
				approach += fwd * SIT_APPROACH
			anchors.append({
				"name": String(m.name), "position": m.global_position, "yaw": atan2(fwd.x, fwd.z),
				"pose": pose_name, "via": String(m.get_meta("via", "")), "approach": approach,
			})
		else:
			var id := _astar.get_available_point_id()
			_astar.add_point(id, m.global_position)
			_ids[String(m.name)] = id
			_names[id] = String(m.name)
			waypoints[String(m.name)] = m.global_position
	for c in get_children():
		if c is Marker3D and not c.has_meta("pose") and c.has_meta("links"):
			for other in (c.get_meta("links") as PackedStringArray):
				if _ids.has(other):
					_astar.connect_points(_ids[String(c.name)], _ids[other], true)
				else:
					push_warning("MannequinNav: %s links to unknown waypoint %s" % [c.name, other])


func anchor_index(anchor_name: String) -> int:
	for i in range(anchors.size()):
		if anchors[i]["name"] == anchor_name:
			return i
	return -1


func nearest_waypoint(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for n in waypoints:
		var d := (waypoints[n] as Vector3).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = n
	return best


## Waypoint-to-waypoint route as positions. Waypoints within `avoid_radius` of `avoid`
## (the player) are not used unless they are the start or goal. Empty when unreachable.
func route(from_wp: String, to_wp: String, avoid := Vector3.INF, avoid_radius := 0.0) -> PackedVector3Array:
	if not _ids.has(from_wp) or not _ids.has(to_wp):
		return PackedVector3Array()
	if is_blocked(from_wp) or is_blocked(to_wp):
		return PackedVector3Array()
	var disabled: Array[int] = []
	if avoid != Vector3.INF and avoid_radius > 0.0:
		for n in waypoints:
			if n == from_wp or n == to_wp:
				continue
			if _flat(waypoints[n]).distance_to(_flat(avoid)) < avoid_radius and not is_blocked(n):
				_astar.set_point_disabled(_ids[n], true)
				disabled.append(_ids[n])
	var path := _astar.get_point_path(_ids[from_wp], _ids[to_wp])
	for id in disabled:
		_astar.set_point_disabled(id, is_blocked(_names[id]))
	return path


## Full walk from a position to an anchor's approach point (ends at the approach point).
## `start_wp` is the waypoint the walk joins the graph at.
func path_to_anchor(start_wp: String, anchor: Dictionary, avoid := Vector3.INF, avoid_radius := 0.0) -> PackedVector3Array:
	var pts := route(start_wp, anchor["via"], avoid, avoid_radius)
	if pts.is_empty():
		return pts
	pts.append(anchor["approach"])
	return pts


func is_connected_graph() -> bool:
	if waypoints.is_empty():
		return false
	var first: String = waypoints.keys()[0]
	for n in waypoints:
		if _astar.get_id_path(_ids[first], _ids[n]).is_empty() and n != first:
			return false
	return true


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
