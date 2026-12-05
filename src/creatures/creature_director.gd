class_name CreatureDirector
extends Node3D
## Ward life: a few ordinary spiders and cockroaches at a time. Every so often one appears
## out of sight of the player - a cockroach from under furniture or a door, a spider on a
## wall - crosses some floor or wall and slips away again. Population and processing are
## capped: each creature is a single mesh with shader-driven legs and two short rays a tick.

const MODELS := preload("res://assets/models/creatures.glb")

@export var max_spiders := 3
@export var max_roaches := 3
@export var spawn_interval := Vector2(7.0, 26.0)
## Floor hiding places (under beds, cabinets, carts, door gaps): cockroaches come from and
## go to these.
@export var hide_spots := PackedVector3Array()
@export var min_player_distance := 2.4
@export var max_player_distance := 9.0

var _meshes := {}
var _alive := {Creature.Kind.SPIDER: 0, Creature.Kind.ROACH: 0}
var _timer := 4.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"creature_director")
	_rng.randomize()
	var src := MODELS.instantiate()
	for n in ["Spider", "Roach"]:
		var mi := src.find_child(n, true, false) as MeshInstance3D
		if mi:
			_meshes[n] = mi.mesh
	src.free()
	_timer = _rng.randf_range(3.0, 10.0)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = _rng.randf_range(spawn_interval.x, spawn_interval.y)
	var want_spider := _rng.randf() < 0.5
	if want_spider and _alive[Creature.Kind.SPIDER] < max_spiders:
		spawn_spider()
	elif _alive[Creature.Kind.ROACH] < max_roaches:
		spawn_roach()


## Creates a creature (also used by encounters). Returns it, or null without a mesh.
func make(kind: int, pos: Vector3, normal: Vector3, dir: Vector3, parent: Node = null) -> Creature:
	var mesh: Mesh = _meshes.get("Spider" if kind == Creature.Kind.SPIDER else "Roach")
	if mesh == null:
		return null
	var c := Creature.new()
	c.kind = kind
	c.mesh = mesh
	c.normal = normal.normalized()
	c.dir = dir.normalized()
	c.speed = _rng.randf_range(0.07, 0.14) if kind == Creature.Kind.SPIDER else _rng.randf_range(0.18, 0.32)
	c.flee_radius = 1.3 if kind == Creature.Kind.SPIDER else 1.7
	(parent if parent else self).add_child(c)
	c.global_position = pos
	_alive[kind] += 1
	c.gone.connect(func(_c): _alive[kind] -= 1)
	return c


func spawn_roach() -> void:
	var p := _player_pos()
	if hide_spots.size() < 2 or p == Vector3.INF:
		return
	var idx := range(hide_spots.size())
	idx.shuffle()
	for i in idx:
		var a: Vector3 = hide_spots[i]
		var d := _flat(a - p).length()
		if d < min_player_distance or d > max_player_distance:
			continue
		for j in idx:
			var b: Vector3 = hide_spots[j]
			var ab := _flat(b - a).length()
			if j == i or ab < 1.2 or ab > 7.0 or not _floor_clear(a, b):
				continue
			var c := make(Creature.Kind.ROACH, a + Vector3(0, 0.002, 0), Vector3.UP, (b - a) * Vector3(1, 0, 1))
			if c:
				c.goal = b
			return


func spawn_spider() -> void:
	var p := _player_pos()
	if p == Vector3.INF:
		return
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var a := _rng.randf() * TAU
		var o := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.0, 2.5)
		o.y = _rng.randf_range(0.35, 2.6)
		var b := _rng.randf() * TAU
		var q := PhysicsRayQueryParameters3D.create(o, o + Vector3(cos(b), 0, sin(b)) * 6.0, HospitalRoom.WORLD_LAYER)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var pos: Vector3 = hit["position"]
		var d := _flat(pos - p).length()
		if absf(n.y) > 0.25 or d < min_player_distance or d > max_player_distance or _in_view(pos):
			continue
		var t := n.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		var dir := (t + Vector3.UP * _rng.randf_range(-0.8, 0.8)).normalized()
		var c := make(Creature.Kind.SPIDER, pos + n * 0.0015, n, dir)
		if c:
			c.max_life = _rng.randf_range(20.0, 50.0)
		return


func _floor_clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.03, 0), b + Vector3(0, 0.03, 0), HospitalRoom.WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _in_view(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := pos - cam.global_position
	return rad_to_deg((-cam.global_basis.z).angle_to(to)) < 55.0


func _player_pos() -> Vector3:
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	return pl.global_position if pl else Vector3.INF


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
