extends Node3D
## Operation 012: toys that are not where they were. Now and then, while Claire is in the
## wing, one toy she cannot see (and is not near) is moved a little: a chair turned to face
## where she stands, a doll turned towards the door, blocks pushed across the floor, a train
## moved to the doorway. Toys on furniture only turn. Silent, except sometimes a faint scrape
## from a room she is not in. The rocking horse rocks by itself while she is out of the
## playroom and within earshot, still swinging when she comes to look.

signal toy_moved(toy: Node3D)

@export var enabled := true
@export var toys: Array[NodePath] = []
@export var horse_path: NodePath
@export var interval := Vector2(25.0, 70.0)
@export var horse_interval := Vector2(150.0, 320.0)
## Turned to face the player when moved (chairs, dolls).
const FACERS := ["PlayChair0", "PlayChair2", "DormDoll", "PlayShelfDoll", "Side1Chair", "StoreDoll"]

var _rng := RandomNumberGenerator.new()
var _ctx: EventContext
var _home: Dictionary = {}       # Node3D -> Transform3D
var _t := 0.0
var _horse_t := 0.0
var _nodes: Array[Node3D] = []
var _horse: Node3D


func _ready() -> void:
	_rng.randomize()
	_ctx = EventContext.new(self)
	for p in toys:
		var n := get_node_or_null(p) as Node3D
		if n:
			_nodes.append(n)
			_home[n] = n.global_transform
	_horse = get_node_or_null(horse_path) as Node3D
	_t = _rng.randf_range(interval.x, interval.y)
	_horse_t = _rng.randf_range(90.0, 200.0)


func _process(delta: float) -> void:
	if not enabled or not ChildrensWing.player_inside(get_tree()):
		return
	_t -= delta
	_horse_t -= delta
	if _t <= 0.0:
		_t = _rng.randf_range(interval.x, interval.y)
		shuffle_one()
	if _horse_t <= 0.0:
		_horse_t = _rng.randf_range(horse_interval.x, horse_interval.y)
		rock_horse()


## Moves one unseen toy (returns it, or null when none could be moved unseen).
func shuffle_one(force := false) -> Node3D:
	var eye := _ctx.eye()
	var pool := _nodes.duplicate()
	pool.shuffle()
	for n: Node3D in pool:
		var at := n.global_position + Vector3(0, 0.15, 0)
		if not force and (at.distance_to(eye) < 3.0 or _ctx.is_seen(PackedVector3Array([at]), 10.0)):
			continue
		_move(n, eye)
		toy_moved.emit(n)
		if at.distance_to(eye) > 6.0 and _rng.randf() < 0.35:
			_ctx.sound("cw_toy_scrape", at, {"gain_db": -6.0})
		return n
	return null


func _move(n: Node3D, eye: Vector3) -> void:
	var home: Transform3D = _home[n]
	var raised := home.origin.y > 0.05
	var xf := n.global_transform
	if _rng.randf() < 0.2:
		n.global_transform = home              # back where it was, as if nothing happened
		return
	if not raised:
		var r := 0.2 if String(n.name) in FACERS else 0.45
		var off := Vector3(_rng.randf_range(-r, r), 0.0, _rng.randf_range(-r, r))
		xf.origin = home.origin + off
	var yaw: float
	if String(n.name) in FACERS:
		var d := eye - xf.origin
		yaw = atan2(d.x, d.z)                  # the toys face +Z
		var cur := xf.basis.get_euler().y
		# chairs face the player with their seat (they were built facing +Z too)
		xf.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.UP, -cur) * xf.basis
	else:
		xf.basis = Basis(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * xf.basis
	n.global_transform = xf


func rock_horse(degrees := -1.0) -> void:
	if _horse == null or not _horse.has_method("rock"):
		return
	var at := _horse.global_position + Vector3(0, 0.6, 0)
	var d := at.distance_to(_ctx.eye())
	if degrees < 0.0 and (d > 14.0 or d < 3.5 or _ctx.is_seen(PackedVector3Array([at]), 10.0)):
		return
	_horse.call("rock", degrees if degrees > 0.0 else _rng.randf_range(5.0, 8.0))
