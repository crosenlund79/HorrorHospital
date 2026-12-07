class_name Temptation
extends Node3D
## Operation 011 (C004): the Temptation. Small, believable things of Claire's lie about
## the hospital (see [Collectible]); taking one steadies her ([Sanity]). Most simply lie
## where they are. Now and then one rolls away as she comes near, through a doorway or
## further along the corridor, and waits if she falls behind. Nearly always it just
## comes to rest and can be taken. The first few pursuits are always harmless; after
## that, at [code]scare_chance[/code] (about one in ten), the place it leads her to has
## something waiting ([TemptationScare]). Every object is still worth having.
##
## Placement: on the floor beside the hospital's walkable route points (the mannequins'
## route graph), checked against walls with rays, and in the basement; never in sight of
## Claire after the start, never close to her. More appear over time while few are left.
##
## Every number is in [member cfg] (defaults [constant DEFAULTS]), adjustable in the F10
## developer tools and saved to [constant Sanity.CONFIG_PATH] (section "temptation").

const GROUP := &"temptation"
const DEFAULTS := {
	"enabled": true,
	"reward_pills": 12.0,
	"reward_pen": 6.0,
	"reward_page": 8.0,
	"stationary_count": 6,        # aimed-for number lying about
	"mover_count": 1,             # movers at once
	"mover_share": 0.35,          # chance that a new object is a mover
	"respawn_after": 140.0,       # seconds between new objects while below the count
	"trigger_distance": 3.2,      # a mover sets off when Claire is this close and sees it
	"roll_speed": 1.3,
	"wait_distance": 7.0,         # a mover stops when she is this far behind
	"resume_distance": 4.0,
	"scare_chance": 0.1,          # per pursuit, after the safe ones
	"safe_pursuits": 3,
}
## Where a mover sets off from and where it leads (route waypoints), the room it ends
## in, that room's doors and bulb.
const PURSUITS := [
	{"id": "room_a", "from": "C4", "to": "A1", "room": "RoomA", "doorway": "DRoomA", "doors": ["RoomA"], "bulb": "BulbRoomA"},
	{"id": "ward", "from": "C1", "to": "W0", "room": "Ward", "doorway": "DWard", "doors": ["WardL", "WardR"], "bulb": "BulbWard0"},
	{"id": "room_b", "from": "C5", "to": "B1", "room": "RoomB", "doorway": "DRoomB", "doors": ["RoomB"], "bulb": "BulbRoomB"},
	{"id": "nurses", "from": "C2", "to": "N1", "room": "Nurses", "doorway": "DNurse", "doors": [], "bulb": "BulbNurses"},
	{"id": "bathroom", "from": "C3", "to": "Ba2", "room": "Bathroom", "doorway": "DBath", "doors": ["Bath"], "bulb": "BulbBathroom"},
	# Operation 012: the children's ward
	{"id": "cw_dorm", "from": "K1", "to": "Sl0", "room": "CWDorm", "doorway": "DDorm", "doors": ["CWDormL", "CWDormR"], "bulb": "BulbCWDorm0"},
	{"id": "cw_play", "from": "K6", "to": "Pl1", "room": "CWPlay", "doorway": "DPlay", "doors": ["CWPlay"], "bulb": "BulbCWPlay"},
	{"id": "cw_side2", "from": "K3", "to": "S2", "room": "CWSide2", "doorway": "DSide2", "doors": ["CWSide2"], "bulb": "BulbCWSide2"},
	{"id": "cw_store", "from": "K7", "to": "St0", "room": "CWStore", "doorway": "DStore", "doors": ["CWStore"], "bulb": "BulbCWStore"},
	{"id": "corridor", "from": "C6", "to": "C0", "room": "", "doors": [], "bulb": "BulbCorridor0"},
]
const BASEMENT_SPOTS := [Vector3(-3.4, -14.4, 3.2), Vector3(-10.6, -14.4, 2.6), Vector3(4.3, -14.4, 0.3),
	Vector3(-7.0, -14.4, -0.4), Vector3(1.5, -14.4, -1.0)]
const KIND_WEIGHTS := {"pills": 4.0, "page": 3.5, "pen": 2.5}

var cfg := DEFAULTS.duplicate()
var pursuits_done := 0
var collected_count := 0
## Developer tools: the next mover's pursuit ends in a scare.
var force_scare_next := false

var _first_kind: Dictionary = {}
var _respawn_t := 0.0
var _started := false
var _rng := RandomNumberGenerator.new()
var _scare: TemptationScare


static func of(tree: SceneTree) -> Temptation:
	return tree.get_first_node_in_group(GROUP) as Temptation if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	load_settings()
	_scare = TemptationScare.new()
	_scare.name = "TemptationScare"
	add_child(_scare)
	_respawn_t = float(cfg["respawn_after"]) * 0.5


func items() -> Array:
	return get_tree().get_nodes_in_group(Collectible.GROUP)


func movers() -> Array:
	return items().filter(func(c): return (c as Collectible).is_mover() and c.state != Collectible.State.RESTING)


func status_text() -> String:
	var n := items().size()
	return "%d lying about (%d rolling objects) · %d taken · %d pursuits · next in %.0f s" % [
		n, movers().size(), collected_count, pursuits_done, maxf(_respawn_t, 0.0)]


func _physics_process(delta: float) -> void:
	if not bool(cfg["enabled"]):
		return
	var p := _player()
	if p == null:
		return
	if not _started:
		_started = true
		_initial_spread()
		return
	_respawn_t -= delta
	if _respawn_t <= 0.0:
		_respawn_t = float(cfg["respawn_after"]) * _rng.randf_range(0.7, 1.3)
		if items().size() < int(cfg["stationary_count"]):
			if movers().size() < int(cfg["mover_count"]) and _rng.randf() < float(cfg["mover_share"]):
				spawn_mover(false, false)
			else:
				spawn_stationary("", false)


func _initial_spread() -> void:
	var want := int(cfg["stationary_count"])
	for i in want:
		spawn_stationary("", true)
	if int(cfg["mover_count"]) > 0:
		spawn_mover(false, true)


# ---------------------------------------------------------------- placement

func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _nav() -> MannequinNav:
	return get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav


func _pick_kind(movers_only := false) -> String:
	var total := 0.0
	for k in KIND_WEIGHTS:
		if movers_only and k == "page":
			continue
		total += KIND_WEIGHTS[k]
	var r := _rng.randf() * total
	for k in KIND_WEIGHTS:
		if movers_only and k == "page":
			continue
		r -= KIND_WEIGHTS[k]
		if r <= 0.0:
			return k
	return "pills"


## A floor spot near a route point (or a basement spot): clear of walls and furniture
## (rays), not in Claire's sight and not near her unless [param anywhere].
func _find_spot(anywhere: bool) -> Vector3:
	var nav := _nav()
	var p := _player()
	var bases: Array = []
	if nav:
		for n: String in nav.waypoints:
			if not n.begins_with("D"):
				bases.append(nav.waypoints[n])
	bases.append_array(BASEMENT_SPOTS)
	bases.shuffle()
	var ctx := EventContext.new(self)
	for b: Vector3 in bases:
		for attempt in 3:
			var off := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.25, 0.7)
			var at := _clear_floor(b, b + off)
			if at == Vector3.INF:
				continue
			if _near_item(at, 1.5):
				continue
			if not anywhere and p:
				if p.global_position.distance_to(at) < 6.0:
					continue
				if ctx.is_seen(PackedVector3Array([at + Vector3.UP * 0.05]), 8.0):
					continue
			return at
	return Vector3.INF


func _near_item(at: Vector3, r: float) -> bool:
	for c in items():
		if (c as Node3D).global_position.distance_to(at) < r:
			return true
	return false


## The floor at [param to] if nothing stands between [param from] and it (and nothing
## low stands on that spot); INF otherwise.
func _clear_floor(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var mask := HospitalRoom.WORLD_LAYER
	for h in [0.08, 0.5]:
		var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * h, to + Vector3.UP * h, mask)
		if not space.intersect_ray(q).is_empty():
			return Vector3.INF
	var down := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.6, to + Vector3.DOWN * 0.4, mask)
	var hit := space.intersect_ray(down)
	if hit.is_empty():
		return Vector3.INF
	var at: Vector3 = hit["position"]
	if at.y > from.y + 0.05:     # landed on something (a bed frame, debris): keep to the floor
		return Vector3.INF
	return at


func _level_parent(at: Vector3) -> Node3D:
	var root := owner if owner else get_parent()
	var n := root.get_node_or_null("Basement" if at.y < -3.0 else "Room") as Node3D
	return n if n else root as Node3D


func _add(c: Collectible, at: Vector3) -> void:
	_level_parent(at).add_child(c)
	c.global_position = at


## Places one object that lies still. [param kind] "" = any. [param anywhere]: ignore
## Claire's sight and distance (start of play, developer tools).
func spawn_stationary(kind := "", anywhere := false) -> Collectible:
	var at := _find_spot(anywhere)
	if at == Vector3.INF:
		return null
	var c := Collectible.make(kind if kind != "" else _pick_kind())
	_add(c, at)
	return c


## Places a mover at the start of one of [constant PURSUITS] whose way is open. A
## [param scare] (or [member force_scare_next]) makes its pursuit end in a scare.
## [param nearest]: the pursuit starting nearest Claire, wherever she can see
## (developer tools); otherwise one starting out of her sight and at least 6 m away.
func spawn_mover(scare: bool, nearest: bool) -> Collectible:
	var nav := _nav()
	var p := _player()
	if nav == null or p == null:
		return null
	var options := PURSUITS.duplicate()
	if nearest:
		options.sort_custom(func(a, b): return (nav.waypoints[a["from"]] as Vector3).distance_to(p.global_position) \
			< (nav.waypoints[b["from"]] as Vector3).distance_to(p.global_position))
	else:
		options.shuffle()
	var ctx := EventContext.new(self)
	for pu: Dictionary in options:
		var path := nav.route(pu["from"], pu["to"])
		if path.size() < 2:
			continue
		var start: Vector3 = path[0]
		if not nearest:
			if p.global_position.distance_to(start) < 6.0 or p.global_position.y < -3.0:
				continue
			if ctx.is_seen(PackedVector3Array([start + Vector3.UP * 0.05]), 8.0):
				continue
		var c := Collectible.make(_pick_kind(true))
		c.route = path
		c.pursuit_id = pu["id"]
		c.scare = scare or force_scare_next or (pursuits_done >= int(cfg["safe_pursuits"]) \
			and _rng.randf() < float(cfg["scare_chance"]))
		force_scare_next = false
		c.rested.connect(_on_rested)
		_add(c, start)
		return c
	return null


## Called by a mover setting off: the way ahead, recomputed (a door may have closed);
## empty when it is blocked (the object then simply stays).
func current_route(c: Collectible) -> PackedVector3Array:
	var pu := pursuit(c.pursuit_id)
	var nav := _nav()
	if pu.is_empty() or nav == null:
		return c.route
	var path := nav.route(nav.nearest_waypoint(c.global_position), pu["to"])
	if path.size() < 2:
		return PackedVector3Array()
	path[0] = c.global_position
	return path


static func pursuit(id: String) -> Dictionary:
	for pu: Dictionary in PURSUITS:
		if pu["id"] == id:
			return pu
	return {}


func _on_rested(c: Collectible) -> void:
	pursuits_done += 1
	if c.scare and is_instance_valid(c):
		_scare.begin(c, pursuit(c.pursuit_id), "")


## Developer tools: a scare now, around Claire ([param variant] "" = any that fits).
func force_scare(variant := "") -> bool:
	var p := _player()
	if p == null or _scare.running:
		return false
	var room := RedCandles.room_at(p.global_position)
	var pu := {}
	for x: Dictionary in PURSUITS:
		if x["room"] == room:
			pu = x
	if pu.is_empty():
		pu = PURSUITS[-1]     # the corridor
	var c: Collectible = null
	if variant == "snatch" or variant == "":
		var ahead := p.global_position - p.global_transform.basis.z * 1.8
		var at := _clear_floor(p.global_position, ahead)
		if at != Vector3.INF:
			c = Collectible.make(_pick_kind(true))
			_add(c, at)
	return _scare.begin(c, pu, variant, true)


func on_collected(c: Collectible) -> void:
	collected_count += 1
	Sanity.apply(get_tree(), float(cfg.get("reward_" + c.kind, 6.0)))
	if not _first_kind.has(c.kind):
		_first_kind[c.kind] = true
		var m := Monologue.of(get_tree())
		if m:
			m.cue("temptation:" + c.kind)
	_respawn_t = minf(_respawn_t, float(cfg["respawn_after"]))


# ---------------------------------------------------------------- settings

func save_settings() -> void:
	var c := ConfigFile.new()
	c.load(Sanity.CONFIG_PATH)
	for k in cfg:
		c.set_value("temptation", k, cfg[k])
	c.save(Sanity.CONFIG_PATH)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(Sanity.CONFIG_PATH) != OK:
		return
	for k in DEFAULTS:
		cfg[k] = c.get_value("temptation", k, cfg[k])
