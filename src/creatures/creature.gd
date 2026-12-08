class_name Creature
extends MeshInstance3D
## One spider or cockroach crawling on a surface (floor, wall, furniture, porcelain): it
## keeps itself on the surface with short rays, animates its legs in the vertex shader in
## step with the distance covered, pauses now and then, and slips away out of sight (into
## a crack or under something) when it reaches its goal, runs off the surface, or the
## player comes close or looks straight at it from nearby.

signal gone(c: Creature)

enum Kind { SPIDER, ROACH }

const STRIDE_LEN := {Kind.SPIDER: 0.016, Kind.ROACH: 0.012}

var kind: int = Kind.ROACH
var speed := 0.12
var normal := Vector3.UP
var dir := Vector3.FORWARD
var goal := Vector3.INF
var flee_radius := 1.5
var max_life := 45.0
## Scripted creatures (the sink swarm) follow [member path] instead of wandering.
var path := PackedVector3Array()
var path_normals := PackedVector3Array()
var quiet := false

var _phase := 0.0
var _gait := 0.0
var _pause := 0.0
var _fleeing := false
var _leaving := 0.0
var _life := 0.0
var _wander_t := 0.0
var _path_i := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_phase = _rng.randf() * TAU
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter("tint", Vector3(0.09, 0.07, 0.055) if kind == Kind.SPIDER else Vector3(0.2, 0.1, 0.045))
	_orient()


func _physics_process(delta: float) -> void:
	_life += delta
	if _leaving > 0.0:
		_leaving -= delta
		scale = Vector3.ONE * maxf(0.01, _leaving / 0.18)
		_step_on(delta, speed * 0.6)
		if _leaving <= 0.0:
			gone.emit(self)
			queue_free()
		return
	if not path.is_empty():
		_follow_path(delta)
		return
	if not _fleeing and _should_flee():
		_flee()
	if _pause > 0.0:
		_pause -= delta
		_gait = move_toward(_gait, 0.0, delta * 8.0)
		set_instance_shader_parameter("gait_amount", _gait)
		return
	if not _fleeing and _rng.randf() < delta * (0.35 if kind == Kind.SPIDER else 0.18):
		_pause = _rng.randf_range(0.3, 2.5 if kind == Kind.SPIDER else 1.0)
		return
	# wander: gentle turning, or steer towards the goal
	_wander_t += delta
	var want := dir
	if goal != Vector3.INF and not _fleeing:
		want = (goal - global_position)
		want -= normal * want.dot(normal)
		if want.length() < 0.06:
			hide_away()
			return
		want = want.normalized()
	var wig := sin(_wander_t * 7.0) * 0.35 + _rng.randf_range(-0.2, 0.2)
	want = want.rotated(normal, wig * delta * (6.0 if kind == Kind.ROACH else 3.0))
	dir = dir.slerp(want, clampf(delta * 6.0, 0.0, 1.0)).normalized()
	_step_on(delta, speed * (2.3 if _fleeing else 1.0))
	if _life > max_life and not _seen():
		hide_away()


func _follow_path(delta: float) -> void:
	if _path_i >= path.size():
		hide_away()
		return
	var target := path[_path_i]
	var to := target - global_position
	var stepd := speed * delta
	if to.length() <= stepd:
		global_position = target
		if _path_i < path_normals.size():
			normal = path_normals[_path_i]
		_path_i += 1
	else:
		dir = to.normalized()
		global_position += dir * stepd
		if _path_i < path_normals.size():
			normal = normal.slerp(path_normals[_path_i], clampf(delta * 10.0, 0.0, 1.0)).normalized()
	_advance_gait(stepd, delta)
	_orient()


## Moves along the surface; leaves when the surface ends or something blocks the way.
func _step_on(delta: float, v: float) -> void:
	var space := get_world_3d().direct_space_state
	var d := v * delta
	var ahead := global_position + normal * 0.006
	var q := PhysicsRayQueryParameters3D.create(ahead, ahead + dir * (d + 0.02), HospitalRoom.WORLD_LAYER)
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and _leaving <= 0.0:
		var near_goal := goal != Vector3.INF and global_position.distance_to(goal) < 0.35
		if _fleeing or near_goal or kind == Kind.ROACH and _rng.randf() < 0.5:
			hide_away()   # slips under / behind the obstacle
		else:
			dir = dir.rotated(normal, _rng.randf_range(1.2, 2.4) * (1.0 if _rng.randf() < 0.5 else -1.0))
		return
	var np := global_position + dir * d
	var down := PhysicsRayQueryParameters3D.create(np + normal * 0.03, np - normal * 0.05, HospitalRoom.WORLD_LAYER)
	var g := space.intersect_ray(down)
	if g.is_empty():
		if _leaving <= 0.0:
			hide_away()   # over an edge: gone round it
		return
	if (g["normal"] as Vector3).dot(normal) < -0.5:
		if _leaving <= 0.0:
			hide_away()   # the underside of something (Op012 hide spots under cots): not a floor
		return
	global_position = (g["position"] as Vector3) + (g["normal"] as Vector3) * 0.0015
	normal = normal.slerp((g["normal"] as Vector3).normalized(), 0.5).normalized()
	dir = (dir - normal * dir.dot(normal)).normalized()
	_advance_gait(d, delta)
	_orient()
	if not quiet and _rng.randf() < delta * (0.12 if kind == Kind.SPIDER else 0.25):
		_skitter()


func _advance_gait(dist: float, delta: float) -> void:
	_phase += dist / float(STRIDE_LEN[kind]) * TAU * 0.5
	_gait = move_toward(_gait, 1.0, delta * 8.0)
	set_instance_shader_parameter("gait_phase", _phase)
	set_instance_shader_parameter("gait_amount", _gait)


func _orient() -> void:
	var up := normal.normalized()
	var fwd := (dir - up * dir.dot(up))
	if fwd.length() < 0.001:
		fwd = up.cross(Vector3.RIGHT) if absf(up.x) < 0.9 else up.cross(Vector3.BACK)
	fwd = fwd.normalized()
	var right := up.cross(fwd).normalized()
	global_basis = Basis(right, up, fwd).scaled(scale) if scale != Vector3.ONE else Basis(right, up, fwd)


func _should_flee() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := global_position - cam.global_position
	var d := to.length()
	if d < flee_radius:
		return true
	return d < flee_radius * 2.0 and rad_to_deg((-cam.global_basis.z).angle_to(to)) < 10.0


func _seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := global_position - cam.global_position
	return to.length() < 6.0 and rad_to_deg((-cam.global_basis.z).angle_to(to)) < 50.0


func _flee() -> void:
	_fleeing = true
	_pause = 0.0
	var cam := get_viewport().get_camera_3d()
	var away := global_position - cam.global_position
	away -= normal * away.dot(normal)
	if away.length() > 0.001:
		dir = away.normalized().rotated(normal, _rng.randf_range(-0.6, 0.6))
	_skitter()


func _skitter() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad == null:
		return
	if kind == Kind.SPIDER:
		ad.play_at("spider_skitter", global_position)
	elif _rng.randf() < 0.06:
		ad.play_at("roach_flutter", global_position)
	else:
		ad.play_at("roach_skitter", global_position)


## Slips out of sight (shrinks into a crack / under something over a moment) and frees itself.
func hide_away() -> void:
	if _leaving > 0.0:
		return
	_leaving = 0.18
