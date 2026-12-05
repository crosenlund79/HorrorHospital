class_name RollingHead
extends Node
## Drives a detached mannequin head (its parent RigidBody3D) towards the player, along the
## mannequin route graph through corridors and doorways. It is pushed only by rolling
## torque plus a weak steering force, so the egg-shaped shell genuinely rolls, wobbles and
## bounces; within [member settle_radius] of the player it is left to roll out and settle.
## Sounds: a rolling loop that follows speed, impacts on hard contacts, a final settle.

signal settled(head: RigidBody3D)

@export var torque := 0.55
@export var steer_force := 3.0
@export var max_speed := 1.35
@export var settle_radius := 1.6
## Seconds after which it gives up (blocked by a closed door, say) and settles.
@export var give_up_after := 45.0
## Seconds of plain physics (falling, bouncing, with impact sounds) before it starts rolling.
@export var start_delay := 0.0

var rb: RigidBody3D
var nav: MannequinNav
var player: Node3D
var _route := PackedVector3Array()
var _i := 0
var _replan := 0.0
var _settling := false
var _still := 0.0
var _age := 0.0
var _roll: SpatialEmitter
var _hit_cooldown := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	rb = get_parent() as RigidBody3D
	if rb == null:
		queue_free()
		return
	rb.contact_monitor = true
	rb.max_contacts_reported = 4
	rb.body_entered.connect(_on_hit)
	nav = get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	player = get_tree().get_first_node_in_group(&"player") as Node3D
	settle_radius *= _rng.randf_range(0.8, 1.25)
	var ad := AudioDirector.of(get_tree())
	if ad:
		_roll = ad.loop_at("mq_head_roll", rb, {"fade_in": 0.2})
		if _roll:
			_roll.set_volume(-60.0)


func _physics_process(delta: float) -> void:
	if rb == null or player == null:
		return
	_age += delta
	_hit_cooldown -= delta
	var pos := rb.global_position
	var speed := rb.linear_velocity.length()
	_update_roll_sound(speed)
	if _age < start_delay:
		return
	var to_player := _flat(player.global_position - pos)
	if not _settling and (to_player.length() < settle_radius or _age > give_up_after):
		_settling = true
	if _settling:
		rb.angular_damp = move_toward(rb.angular_damp, 2.5, delta * 0.8)
		rb.linear_damp = move_toward(rb.linear_damp, 0.8, delta * 0.3)
		_still = _still + delta if speed < 0.04 and rb.angular_velocity.length() < 0.2 else 0.0
		if _still > 1.0:
			_finish()
		return
	_replan -= delta
	if _replan <= 0.0:
		_plan(pos)
	var goal := player.global_position
	while _i < _route.size() and _flat(_route[_i] - pos).length() < 0.45:
		_i += 1
	if _i < _route.size() and not _clear(pos, player.global_position):
		goal = _route[_i]
	var d := _flat(goal - pos)
	if d.length() < 0.01:
		return
	var dir := Vector3(d.x, 0, d.y).normalized()
	var along := rb.linear_velocity.dot(dir)
	if along < max_speed:
		rb.apply_torque(Vector3.UP.cross(dir) * torque * rb.mass / 2.2)
	# a weak steering push across the direction of travel keeps it on course in corridors
	var flat_v := Vector3(rb.linear_velocity.x, 0, rb.linear_velocity.z)
	var lateral := flat_v - dir * flat_v.dot(dir)
	rb.apply_central_force((-lateral * 2.0 + dir * 0.6) * steer_force * rb.mass / 2.2)


func _plan(pos: Vector3) -> void:
	_replan = 1.0
	_route = PackedVector3Array()
	_i = 0
	if nav == null:
		return
	var a := _nearest_open(pos)
	var b := _nearest_open(player.global_position)
	if a == "" or b == "":
		return
	_route = nav.route(a, b)
	# drop leading points that lie behind (the head is usually already past its nearest one)
	while _route.size() > 1 and _flat(_route[1] - pos).length() < _flat(_route[0] - _route[1]).length() \
			and _clear(pos, _route[1]):
		_route.remove_at(0)


func _nearest_open(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for n in nav.waypoints:
		if nav.is_blocked(n):
			continue
		var d := (nav.waypoints[n] as Vector3).distance_squared_to(p)
		if d < best_d and _clear(p, nav.waypoints[n]):
			best_d = d
			best = n
	return best if best != "" else nav.nearest_waypoint(p)


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, 0.12, a.z), Vector3(b.x, 0.12, b.z), HospitalRoom.WORLD_LAYER)
	q.exclude = [rb.get_rid()]
	if player is CollisionObject3D:
		q.exclude.append((player as CollisionObject3D).get_rid())
	return rb.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _on_hit(other: Node) -> void:
	if _hit_cooldown > 0.0:
		return
	var v := rb.linear_velocity.length()
	if v < 0.5:
		return
	_hit_cooldown = 0.18
	var ad := AudioDirector.of(get_tree())
	if ad:
		var gain := clampf(linear_to_db(clampf(v / 3.0, 0.05, 1.5)), -18.0, 4.0)
		ad.play_at("mq_head_impact", rb.global_position, {"gain_db": gain})


func _update_roll_sound(speed: float) -> void:
	if _roll == null or not is_instance_valid(_roll):
		return
	var spin := rb.angular_velocity.length()
	var k := clampf(minf(speed / 1.2, spin / 12.0), 0.0, 1.0)
	_roll.set_volume(AudioDirector.level("mq_head_roll")[0] + linear_to_db(maxf(k, 0.001)))
	_roll.pitch_scale = 0.85 + 0.3 * k


func _finish() -> void:
	set_physics_process(false)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.release(_roll, 0.3)
		ad.play_at("mq_head_settle", rb.global_position)
	_roll = null
	settled.emit(rb)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
