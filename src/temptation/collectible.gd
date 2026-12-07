class_name Collectible
extends Node3D
## Operation 011 (C004): something worth picking up. Taking it steadies Claire a little
## (restores sanity, see [Sanity]); there is no inventory, it is simply used up.
##
## Kinds: a small amber bottle of sedatives with a few tablets rattling inside ("pills"),
## her own black fountain pen ("pen"), a typewritten page of her manuscript ("page").
##
## A mover ([member route] set) lies on its side on the floor. When Claire comes close and
## sees it, it rolls away along its route (the hospital's walkable route graph), into a
## room or further down the corridor, and waits if she falls behind. Wherever it stops it
## can be taken like any other. Rolling is kinematic: it turns about its own long axis
## exactly as far as it travels.

signal collected(c: Collectible)
signal rested(c: Collectible)

enum State { IDLE, ROLLING, WAITING, RESTING }
const KINDS := ["pills", "pen", "page"]
const GROUP := &"collectibles"
const PROMPTS := {"pills": "Take the pills", "pen": "Take the pen", "page": "Take the page"}
## Rolling radius of each kind (m).
const RADIUS := {"pills": 0.021, "pen": 0.0068, "page": 0.0}
const PAGE_SHADER := preload("res://src/temptation/typed_page.gdshader")

@export_enum("pills", "pen", "page") var kind := "pills"
## Mover: the path it rolls along when Claire approaches (world, at floor level).
var route := PackedVector3Array()
var state := State.IDLE
## Set by [Temptation]: what happens at the end of this pursuit.
var scare := false
var pursuit_id := ""
## > 0: rolls at this speed instead of the configured one (a snatch).
var speed_override := 0.0

var _ctx: EventContext
var _dist := 0.0          # along the route
var _speed := 0.0
var _seg := 0
var _spin := 0.0
var _dir := Vector3.FORWARD
var _loop: SpatialEmitter
var _model: Node3D
var _rng := RandomNumberGenerator.new()


static func make(p_kind: String) -> Collectible:
	var c := Collectible.new()
	c.kind = p_kind
	c.name = "Collectible_" + p_kind
	return c


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	_ctx = EventContext.new(self)
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	match kind:
		"pills":
			_build_pills()
		"pen":
			_build_pen()
		_:
			_build_page()
	var zone := Vector3(0.2, 0.12, 0.2) if kind != "page" else Vector3(0.3, 0.06, 0.36)
	Interactor.make_zone(self, zone, Vector3(0, zone.y * 0.5, 0))
	if is_mover():
		_lie_down(_flat_dir(route[1] - route[0]) if route.size() > 1 else Vector3.FORWARD)


func is_mover() -> bool:
	return route.size() >= 2 and kind != "page"


func interaction_prompt() -> String:
	return PROMPTS.get(kind, "Take")


func interact(_by: Node) -> void:
	collect()


func collect() -> void:
	if not is_inside_tree():
		return
	var t := Temptation.of(get_tree())
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("tmp_pickup_" + kind, global_position + Vector3.UP * 0.05)
	_stop_loop()
	collected.emit(self)
	if t:
		t.on_collected(self)
	queue_free()


# ---------------------------------------------------------------- models

func _build_pills() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.42, 0.17, 0.035, 0.62)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic_specular = 0.75
	glass.rim_enabled = true
	glass.rim = 0.35
	_add_cyl(0.021, 0.021, 0.07, Vector3(0, 0.035, 0), glass, 18)
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.86, 0.84, 0.78)
	cap.roughness = 0.45
	_add_cyl(0.0215, 0.0215, 0.016, Vector3(0, 0.078, 0), cap, 18)
	_add_cyl(0.0165, 0.0165, 0.004, Vector3(0, 0.0705, 0), glass, 14)
	var label := StandardMaterial3D.new()
	label.albedo_color = Color(0.82, 0.78, 0.66)
	label.roughness = 0.85
	_add_cyl(0.0213, 0.0213, 0.034, Vector3(0, 0.033, 0), label, 18)
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color(0.45, 0.08, 0.07)
	stripe.roughness = 0.8
	_add_cyl(0.02135, 0.02135, 0.006, Vector3(0, 0.044, 0), stripe, 18)
	# a few tablets inside
	var tab := StandardMaterial3D.new()
	tab.albedo_color = Color(0.92, 0.9, 0.86)
	tab.roughness = 0.6
	for i in 5:
		var s := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.0045
		m.bottom_radius = 0.0045
		m.height = 0.003
		m.radial_segments = 10
		m.rings = 1
		s.mesh = m
		s.material_override = tab
		s.position = Vector3(_rng.randf_range(-0.01, 0.01), 0.004 + i * 0.0035, _rng.randf_range(-0.01, 0.01))
		s.rotation = Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
		_model.add_child(s)


func _build_pen() -> void:
	var resin := StandardMaterial3D.new()
	resin.albedo_color = Color(0.02, 0.02, 0.022)
	resin.roughness = 0.18
	resin.metallic_specular = 0.7
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.78, 0.6, 0.3)
	gold.metallic = 1.0
	gold.roughness = 0.3
	# the pen lies along local Y here; standing it up is the caller's business
	_add_cyl(0.0068, 0.0062, 0.068, Vector3(0, 0.034, 0), resin, 16)              # cap
	_add_cyl(0.0062, 0.0055, 0.06, Vector3(0, -0.03, 0), resin, 16)               # barrel
	_add_cyl(0.007, 0.007, 0.004, Vector3(0, 0.002, 0), gold, 16)                 # band
	_add_cyl(0.0035, 0.0058, 0.006, Vector3(0, 0.071, 0), resin, 12)               # cap top
	_add_cyl(0.002, 0.0035, 0.008, Vector3(0, -0.064, 0), resin, 10)              # end
	var clip := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.0025, 0.045, 0.0012)
	clip.mesh = b
	clip.material_override = gold
	clip.position = Vector3(0, 0.045, 0.0078)
	_model.add_child(clip)
	if not is_mover():
		_lie_down(Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU))


func _build_page() -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.21, 0.297)
	q.subdivide_depth = 6
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = PAGE_SHADER
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	m.material_override = mat
	m.position.y = 0.002
	m.rotation.y = _rng.randf() * TAU
	_model.add_child(m)


func _add_cyl(top: float, bottom: float, h: float, at: Vector3, mat: Material, segs: int) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat
	mi.position = at
	_model.add_child(mi)


## Lies the model on its side, its long axis across [param dir] (so it rolls along it).
func _lie_down(dir: Vector3) -> void:
	_dir = dir
	_apply_roll()


func _apply_roll() -> void:
	var r := float(RADIUS.get(kind, 0.02))
	var axis := Vector3.UP.cross(_dir).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	var y := axis
	var x := _dir
	var z := x.cross(y).normalized()
	var frame := Basis(x, y, z)
	_model.basis = frame * Basis(Vector3.UP, _spin)
	# centre the long axis at the rolling radius (the pills' bottle stands on its base
	# when upright, so it is centred along its length when lying)
	var along := 0.042 if kind == "pills" else 0.0
	_model.position = Vector3(0, r, 0) - y * along


# ---------------------------------------------------------------- rolling

func _physics_process(delta: float) -> void:
	if not is_mover() or state == State.RESTING:
		return
	var p := _ctx.player()
	if p == null:
		return
	var t := Temptation.of(get_tree())
	var cfg: Dictionary = t.cfg if t else Temptation.DEFAULTS
	var near := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	match state:
		State.IDLE:
			if near < float(cfg["trigger_distance"]) and _ctx.is_seen(PackedVector3Array([global_position + Vector3.UP * 0.03]), 0.0):
				if t:
					route = t.current_route(self)
					_dist = 0.0
				if route.size() < 2:
					state = State.RESTING     # its way is shut: it simply stays
					return
				state = State.ROLLING
				_start_loop()
		State.WAITING:
			if near < float(cfg["resume_distance"]):
				state = State.ROLLING
				_start_loop()
		State.ROLLING:
			var top := speed_override if speed_override > 0.0 else float(cfg["roll_speed"])
			var behind := near > float(cfg["wait_distance"])
			_speed = move_toward(_speed, 0.0 if behind else top, delta * (1.6 if behind else 2.2))
			_advance(_speed * delta)
			if _loop and is_instance_valid(_loop):
				_loop.set_volume(float(AudioDirector.level("tmp_roll_" + kind)[0]) + linear_to_db(clampf(_speed / maxf(top, 0.1), 0.05, 1.0)))
			if behind and _speed <= 0.01:
				state = State.WAITING
				_stop_loop()


func _advance(step: float) -> void:
	var total := _route_length()
	_dist = minf(_dist + step, total)
	var at := _point_at(_dist)
	var want := _flat_dir(_point_at(minf(_dist + 0.25, total)) - at)
	if want.length() > 0.5:
		_dir = _dir.slerp(want, clampf(step * 6.0, 0.0, 1.0)).normalized()
	_spin += step / maxf(float(RADIUS.get(kind, 0.02)), 0.003)
	global_position = at
	_apply_roll()
	if _dist >= total - 0.001:
		state = State.RESTING
		_speed = 0.0
		_stop_loop()
		rested.emit(self)


func _route_length() -> float:
	var l := 0.0
	for i in range(1, route.size()):
		l += route[i - 1].distance_to(route[i])
	return l


func _point_at(d: float) -> Vector3:
	var left := d
	for i in range(1, route.size()):
		var seg := route[i - 1].distance_to(route[i])
		if left <= seg:
			return route[i - 1].lerp(route[i], left / maxf(seg, 0.0001))
		left -= seg
	return route[-1]


static func _flat_dir(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.0001 else Vector3.ZERO


func _start_loop() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad and _loop == null:
		_loop = ad.loop_at("tmp_roll_" + kind, self, {"fade_in": 0.15})


func _stop_loop() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad and _loop:
		ad.release(_loop, 0.25)
	_loop = null


func _exit_tree() -> void:
	_stop_loop()


## Rolls off fast along [param path] and is gone once out of sight (a scare).
func flee(path: PackedVector3Array) -> void:
	route = path
	_dist = 0.0
	scare = false
	state = State.ROLLING
	speed_override = 2.6
	_speed = 2.4
	_start_loop()
	await rested
	_stop_loop()
	await _ctx.wait_unseen(PackedVector3Array([global_position + Vector3.UP * 0.03]), 30.0)
	queue_free()
