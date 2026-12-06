class_name Mannequin
extends Node3D
## Entity 001: a jointed 1950s shop mannequin that only moves when nobody looks at it.
##
## Each physics tick it asks Visibility whether the player sees any part of it directly
## (camera view widened for peripheral vision, walls/doors/furniture block the view) or
## only via a mirror. Directly observed it is frozen, apart from finishing the last small
## fraction of a movement at the instant it comes into view (MannequinBrain decides).
## Unobserved or only reflected, it carries on: resting at a place, rocking stiffly from
## leg to leg along MannequinNav's routes, pivoting on its heels, sitting down rigidly.
## The reflection in a PlanarMirror is the same node rendered by the mirror camera, so
## whatever it does in a mirror is real. Sounds play from its actual joints and feet.

signal anchor_reached(anchor_name: String)
signal caught(settled: bool)

const MODELS := {
	"male": preload("res://assets/models/mannequin_male.glb"),
	"female": preload("res://assets/models/mannequin_female.glb"),
	"child": preload("res://assets/models/mannequin_child.glb"),
}
const GROUP := &"mannequins"

enum State { RESTING, TRAVELLING }

@export var nav_path: NodePath
@export var start_anchor := ""
@export var step_length := 0.5
## Seconds of rest before the first relocation.
@export var first_dwell := Vector2(50.0, 140.0)
@export var player_path: NodePath
@export var debug_log := false
## "male", "female" or "child".
@export var variant := "female"

var model: Node3D
@onready var body: CollisionObject3D = $Body
@onready var steps_emitter: SpatialEmitter = $Sounds/Steps
@onready var creak_emitter: SpatialEmitter = $Sounds/Creak
@onready var friction_emitter: SpatialEmitter = $Sounds/Friction
@onready var settle_emitter: SpatialEmitter = $Sounds/Settle

var brain := MannequinBrain.new()
var rig := MannequinRig.new()
var nav: MannequinNav
var state: int = State.RESTING
var pose: Dictionary = {}
var yaw := 0.0
var current: MannequinMotion
var queue: Array[MannequinMotion] = []
var seen_direct := false
var seen_mirror := false
var settling := false
var anchor: Dictionary = {}
var dwell := 0.0
## Seconds that must pass after one mannequin starts relocating before another may
## (shared by all mannequins; Operation 005).
const MIN_GAP_BETWEEN_MOVES := Vector2(30.0, 75.0)
static var _stagger_until_ms := 0


## Lets the next relocation start without waiting for the shared gap (tests).
static func reset_stagger() -> void:
	_stagger_until_ms = 0

var _settle_speed := 1.0
var _target: Dictionary = {}
var _path := PackedVector3Array()
var _path_i := 0
var _split := 0.0               # >0: left foot ahead of the hip by split/2, right behind
var _seated := false
var _walk_base: Dictionary = {}
var _player: Node3D
var _prev_forward := Vector3.ZERO
var _turn_margin := 0.0
var _exclude: Array[RID] = []
var _primed := false


func _ready() -> void:
	add_to_group(GROUP)
	model = (MODELS.get(variant, MODELS["female"]) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	move_child(model, 0)
	if not rig.bind(model):
		set_physics_process(false)
		return
	nav = get_node_or_null(nav_path) as MannequinNav
	_player = get_node_or_null(player_path) as Node3D
	_walk_base = MannequinPoses.get_pose("stand")
	steps_emitter.set_sounds(PackedStringArray(["mannequin_step"]))
	creak_emitter.set_sounds(PackedStringArray(["mannequin_creak"]))
	friction_emitter.set_sounds(PackedStringArray(["mannequin_friction"]))
	settle_emitter.set_sounds(PackedStringArray(["mannequin_settle"]))
	var cap := (body.get_node("Shape") as CollisionShape3D)
	cap.shape = cap.shape.duplicate()
	(cap.shape as CapsuleShape3D).height *= rig.leg_scale
	cap.position.y *= rig.leg_scale
	step_length *= rig.leg_scale
	_exclude = [body.get_rid()]
	if _player is CollisionObject3D:
		_exclude.append((_player as CollisionObject3D).get_rid())
	pose = MannequinPoses.get_pose("stand")
	if nav != null:
		if nav.anchors.is_empty():
			nav.rebuild()
		var i := nav.anchor_index(start_anchor)
		if i < 0 and not nav.anchors.is_empty():
			i = brain.rng.randi_range(0, nav.anchors.size() - 1)
		if i >= 0:
			_place_at_anchor(nav.anchors[i])
	dwell = brain.rng.randf_range(first_dwell.x, first_dwell.y)
	_apply()


func _place_at_anchor(a: Dictionary) -> void:
	anchor = a
	global_position = a["position"]
	yaw = a["yaw"]
	pose = MannequinPoses.varied(MannequinPoses.get_pose(a["pose"]), brain.rng, 6.0)
	_seated = a["pose"] == "sit"
	_split = 0.0
	brain.remember(a["name"])


# --------------------------------------------------------------------------- per tick

func _physics_process(delta: float) -> void:
	if scripted:
		_scripted_tick(delta)
		return
	brain.elapsed += delta
	var was_seen := seen_direct
	_update_observation(delta)
	if seen_direct:
		if not was_seen:
			_on_enter_view()
		if settling and current != null:
			if current.advance(delta, _settle_speed):
				_finish_current()
				settling = false
		_apply()
		return
	settling = false
	if current == null:
		_next_motion(delta)
	elif current.parked and state == State.RESTING:
		_rest(delta)
	if current != null and not current.parked:
		if current.advance(delta):
			_finish_current()
	_apply()


func _apply() -> void:
	var p := pose
	var pos := global_position
	var y := yaw
	if current != null:
		p = current.pose_now()
		pos = current.pos_now()
		y = current.yaw_now()
	rig.apply(p)
	global_transform = Transform3D(Basis(Vector3.UP, y), pos)


func _finish_current() -> void:
	var m := current
	current = null
	pose = m.to_pose
	global_position = m.to_pos
	yaw = m.to_yaw
	if m.parked:
		_primed = false
	_cue(m.end_cue)


func _start(m: MannequinMotion) -> void:
	current = m
	_cue(m.start_cue)


# --------------------------------------------------------------------------- observation

func _update_observation(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		seen_direct = false
		seen_mirror = false
		return
	var fwd := -cam.global_basis.z
	if _prev_forward != Vector3.ZERO and delta > 0.0:
		var rate := _prev_forward.angle_to(fwd) / delta
		var want := minf(rate * Visibility.TURN_LOOKAHEAD_S, deg_to_rad(Visibility.MAX_TURN_MARGIN_DEG))
		_turn_margin = maxf(want, _turn_margin - delta * deg_to_rad(60.0))
	_prev_forward = fwd
	var size := get_viewport().get_visible_rect().size
	var half := Visibility.half_fov(cam, size.x / maxf(size.y, 1.0))
	var margin := deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG) + _turn_margin
	var space := get_world_3d().direct_space_state
	var pts := rig.sample_points()
	seen_direct = Visibility.any_directly_seen(space, cam.global_transform, half, margin, pts, _exclude)
	seen_mirror = false
	if not seen_direct:
		for mirror in get_tree().get_nodes_in_group(&"mirrors"):
			if mirror.has_method("get_plane") and Visibility.any_seen_in_mirror(space, cam.global_transform,
					half, margin, pts, mirror.get_plane(), _exclude):
				seen_mirror = true
				break


func _on_enter_view() -> void:
	if current == null:
		caught.emit(false)
		return
	var extent := current.remaining_extent()
	if brain.should_settle(current.remaining(), extent, current.parked):
		var d := brain.settle_duration(current.remaining(), current.duration)
		_settle_speed = current.remaining() * current.duration / d
		settling = true
		if current.end_cue == "" and brain.rng.randf() < 0.55:
			current.end_cue = "creak" if extent.x > 6.0 else "friction"
		_log("caught: settles over %.2f s (%s)" % [d, current.tag])
		caught.emit(true)
	else:
		_log("caught: frozen (%s)" % current.tag)
		caught.emit(false)


## True if a standing figure at `p` would be directly visible to the player now.
func _anchor_visible(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var size := get_viewport().get_visible_rect().size
	var half := Visibility.half_fov(cam, size.x / maxf(size.y, 1.0))
	var pts := PackedVector3Array([p + Vector3(0, 0.3, 0), p + Vector3(0, 1.0, 0), p + Vector3(0, 1.6, 0)])
	return Visibility.any_directly_seen(get_world_3d().direct_space_state, cam.global_transform, half,
			deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG + 6.0), pts, _exclude)


# --------------------------------------------------------------------------- behaviour

func _next_motion(delta: float) -> void:
	if not queue.is_empty():
		_start(queue.pop_front())
		return
	match state:
		State.RESTING:
			_rest(delta)
		State.TRAVELLING:
			_travel()


func _rest(delta: float) -> void:
	dwell -= delta * (3.0 if seen_mirror else 1.0)
	if dwell <= 0.0 and nav != null and not seen_mirror:
		var now := Time.get_ticks_msec()
		if now < _stagger_until_ms:
			# another mannequin moved recently: wait an irregular while longer
			dwell = brain.rng.randf_range(10.0, 35.0)
		elif brain.stays_anyway():
			dwell = brain.dwell_time() * 0.5
		elif _begin_relocation():
			_stagger_until_ms = now + int(brain.rng.randf_range(MIN_GAP_BETWEEN_MOVES.x, MIN_GAP_BETWEEN_MOVES.y) * 1000.0)
			return
	elif dwell <= 0.0 and nav != null and _begin_relocation():
		return
	if current != null:
		# parked, waiting to be caught; seen in a mirror it simply finishes
		if seen_mirror:
			current.parked = false
		return
	if seen_mirror:
		if brain.rng.randf() < brain.mirror_perform_rate() * delta:
			_mirror_performance()
	elif not _primed and brain.rng.randf() < brain.prime_rate() * delta:
		_prime()


func _begin_relocation() -> bool:
	var cands: Array = []
	for a in nav.anchors:
		var c: Dictionary = a.duplicate()
		# taken by (or the destination of) another mannequin counts as unavailable
		c["visible"] = _anchor_taken(a["name"]) or _anchor_visible(a["position"])
		cands.append(c)
	var player_pos := _player_position()
	var i := brain.choose_anchor(cands, anchor.get("name", ""), player_pos)
	if i < 0:
		dwell = 3.0
		return false
	var target: Dictionary = nav.anchors[i]
	var start_wp: String = anchor.get("via", "") if not anchor.is_empty() else nav.nearest_waypoint(global_position)
	if start_wp == "":
		start_wp = nav.nearest_waypoint(global_position)
	var pts := nav.path_to_anchor(start_wp, target, player_pos, 1.4)
	if pts.is_empty():
		dwell = 4.0
		return false
	if current != null and current.parked:
		# unobserved: the held movement simply completes on the way
		current.parked = false
		_primed = false
		queue.push_front(current)
		current = null
	_target = target
	_path = pts
	_path_i = 0
	state = State.TRAVELLING
	_log("relocating to %s" % target["name"])
	_queue_departure()
	return true


func _queue_departure() -> void:
	var base := _walk_base
	var p0 := _queued_end_pose()
	var y0 := _queued_end_yaw()
	if _seated:
		var a_pos: Vector3 = anchor.get("approach", global_position)
		var half := MannequinPoses.blend(p0, base, 0.55)
		half[MannequinPoses.DROP] = 0.12
		var here := _queued_end_pos()
		_push(p0, half, here, here.lerp(a_pos, 0.4), y0, y0, 0.7, MannequinMotion.Ease.SNAP, "creak")
		_push(half, base, here.lerp(a_pos, 0.4), a_pos, y0, y0, 0.6, MannequinMotion.Ease.SMOOTH, "settle")
		_seated = false
	else:
		var here2 := _queued_end_pos()
		_push(p0, base, here2, here2, y0, y0, brain.rng.randf_range(0.5, 0.9),
				MannequinMotion.Ease.SNAP, "creak" if brain.rng.randf() < 0.5 else "")
	anchor = {}


func _travel() -> void:
	var here := _queued_end_pos()
	while _path_i < _path.size() and _flat(here).distance_to(_flat(_path[_path_i])) < 0.12:
		_path_i += 1
	if _path_i >= _path.size():
		_arrive()
		return
	var goal := _path[_path_i]
	var to_goal := _flat(goal) - _flat(here)
	var heading := atan2(to_goal.x, to_goal.y)
	var turn := angle_difference(yaw, heading)
	var last := _path_i == _path.size() - 1
	var dist := to_goal.length()
	if absf(turn) > deg_to_rad(28.0):
		if absf(_split) > 0.01:
			_queue_step(0.0, minf(absf(_split) * 0.5, dist), yaw)  # close the feet first
		else:
			_queue_pivot(yaw + clampf(turn, -deg_to_rad(42.0), deg_to_rad(42.0)))
		return
	var stride := step_length * brain.rng.randf_range(0.85, 1.05)
	var next_split := stride
	var advance := (absf(_split) + next_split) * 0.5
	if advance >= dist - 0.05:
		if last:
			# close the stance exactly on the spot
			next_split = maxf(0.0, 2.0 * dist - absf(_split))
			if next_split > stride:
				next_split = stride
			advance = (absf(_split) + next_split) * 0.5
			if dist <= absf(_split) * 0.5 + 0.06:
				next_split = 0.0
				advance = minf(dist, absf(_split) * 0.5)
		else:
			advance = dist
			next_split = clampf(2.0 * advance - absf(_split), 0.1, stride)
	if not _step_clear(here, here + Vector3(sin(heading), 0, cos(heading)) * advance):
		_abort_travel()
		return
	_queue_step(next_split, advance, heading)


func _queue_step(next_split: float, advance: float, heading: float) -> void:
	var p0 := _queued_end_pose()
	var pos0 := _queued_end_pos()
	var y0 := _queued_end_yaw()
	var left_swings := _split < 0.0 or (_split == 0.0 and brain.rng.randf() < 0.5)
	var signed_next := next_split if left_swings else -next_split
	# rock onto the stance leg (rigidly, the whole figure tilts), swing, plant
	var rock := brain.rng.randf_range(4.0, 7.0) * (-1.0 if left_swings else 1.0)
	var lift := 0.018
	var a := _gait_pose(_split, rock, lift)
	var b := _gait_pose(signed_next, rock * 0.4, lift * 0.5)
	var c := _gait_pose(signed_next, 0.0, 0.0)
	var pos1 := pos0 + Vector3(sin(heading), 0, cos(heading)) * advance
	_push(p0, a, pos0, pos0, y0, y0, brain.rng.randf_range(0.12, 0.2), MannequinMotion.Ease.SNAP,
			"creak" if brain.rng.randf() < 0.12 else "", "rock")
	var swing_t := lerpf(0.22, 0.4, clampf(advance / step_length, 0.0, 1.0)) * brain.rng.randf_range(0.9, 1.15)
	_push(a, b, pos0, pos1, y0, heading if absf(angle_difference(y0, heading)) < 0.5 else y0, swing_t,
			MannequinMotion.Ease.SMOOTH, "friction" if brain.rng.randf() < 0.18 else "", "swing")
	_push(b, c, pos1, pos1, queue.back().to_yaw, queue.back().to_yaw, brain.rng.randf_range(0.08, 0.12),
			MannequinMotion.Ease.SNAP, "step" if brain.rng.randf() < 0.62 else "", "plant")
	if brain.rng.randf() < 0.25:
		_pause(brain.rng.randf_range(0.1, 0.6))
	_split = signed_next


func _queue_pivot(to_yaw: float) -> void:
	var p0 := _queued_end_pose()
	var pos := _queued_end_pos()
	var y0 := _queued_end_yaw()
	var r := brain.rng.randf_range(2.0, 4.0) * (1.0 if brain.rng.randf() < 0.5 else -1.0)
	var a := _gait_pose(0.0, r, 0.01)
	var mid := lerp_angle(y0, to_yaw, 0.85)
	_push(p0, a, pos, pos, y0, y0, 0.14, MannequinMotion.Ease.SNAP, "", "pivot-rock")
	_push(a, a, pos, pos, y0, mid, brain.rng.randf_range(0.28, 0.42), MannequinMotion.Ease.SNAP,
			"friction" if brain.rng.randf() < 0.4 else "", "pivot")
	_push(a, _gait_pose(0.0, 0.0, 0.0), pos, pos, mid, to_yaw, 0.12, MannequinMotion.Ease.SNAP,
			"step" if brain.rng.randf() < 0.3 else "", "pivot-settle")
	if brain.rng.randf() < 0.5:
		_pause(brain.rng.randf_range(0.15, 0.8))


func _arrive() -> void:
	var a := _target
	var here := _queued_end_pos()
	var y0 := _queued_end_yaw()
	if absf(_split) > 0.01:
		_queue_step(0.0, absf(_split) * 0.25, y0)
		return
	var turn := angle_difference(y0, a["yaw"])
	if absf(turn) > deg_to_rad(8.0):
		_queue_pivot(y0 + clampf(turn, -deg_to_rad(42.0), deg_to_rad(42.0)))
		return
	var target_pose := MannequinPoses.varied(MannequinPoses.get_pose(a["pose"]), brain.rng, 6.0)
	var p0 := _queued_end_pose()
	if a["pose"] == "sit":
		var mid := MannequinPoses.blend(p0, target_pose, 0.5)
		mid[MannequinPoses.DROP] = 0.1
		_push(p0, mid, here, here.lerp(a["position"], 0.6), y0, a["yaw"], 0.65, MannequinMotion.Ease.SNAP, "creak", "sit")
		_push(mid, target_pose, here.lerp(a["position"], 0.6), a["position"], a["yaw"], a["yaw"], 0.4,
				MannequinMotion.Ease.SNAP, "settle", "sit")
		_seated = true
	else:
		_push(p0, target_pose, here, here, y0, a["yaw"], brain.rng.randf_range(0.8, 1.5), MannequinMotion.Ease.SNAP,
				"creak" if brain.rng.randf() < 0.5 else "", "compose")
	anchor = a
	brain.remember(a["name"])
	state = State.RESTING
	dwell = brain.dwell_time()
	_log("arrived at %s" % a["name"])
	anchor_reached.emit(a["name"])


func _abort_travel() -> void:
	# The player is in the way: stop where it stands and choose again later.
	_log("travel aborted: player in the way")
	state = State.RESTING
	anchor = {"name": "", "via": nav.nearest_waypoint(_queued_end_pos()), "position": _queued_end_pos(),
			"yaw": _queued_end_yaw(), "pose": "stand", "approach": _queued_end_pos()}
	dwell = brain.rng.randf_range(4.0, 12.0)


func _step_clear(_from: Vector3, to: Vector3) -> bool:
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self and _flat(to).distance_to(_flat((other as Node3D).global_position)) < 0.55:
			return false
	var p := _player_position()
	if p == Vector3.INF:
		return true
	return _flat(to).distance_to(_flat(p)) > 0.85


func _anchor_taken(anchor_name: String) -> bool:
	for other in get_tree().get_nodes_in_group(GROUP):
		if other == self:
			continue
		if String(other.anchor.get("name", "")) == anchor_name or String(other._target.get("name", "")) == anchor_name:
			return true
	return false


## A movement that will be finished only when the player looks: started unobserved and
## held part-way.
func _prime() -> void:
	var base := pose
	var from := base.duplicate()
	var to := base.duplicate()
	var r := brain.rng
	var kind := r.randi_range(0, 4)
	var tag := ""
	match kind:
		0:  # head finishing its rotation
			var turn := r.randf_range(18.0, 34.0) * (1.0 if r.randf() < 0.5 else -1.0)
			to = MannequinPoses.add(base, {"Head": Vector3(r.randf_range(-6, 6), turn, r.randf_range(-5, 5))})
			tag = "head"
		1:  # an arm dropping
			var side := "_L" if r.randf() < 0.5 else "_R"
			from = MannequinPoses.add(base, {"UpperArm" + side: Vector3(-r.randf_range(14, 26), 0, 0),
					"Forearm" + side: Vector3(-r.randf_range(6, 16), 0, 0)})
			tag = "arm"
		2:  # a foot settling
			if _seated:
				return
			var side2 := "_L" if r.randf() < 0.5 else "_R"
			from = MannequinPoses.add(base, {"Thigh" + side2: Vector3(-r.randf_range(6, 11), 0, 0),
					"Foot" + side2: Vector3(-r.randf_range(4, 8), 0, 0), MannequinPoses.DROP: -0.012})
			tag = "foot"
		3:  # the body settling into position
			from = MannequinPoses.add(base, {"Torso": Vector3(r.randf_range(-3, 3), r.randf_range(-6, 6), r.randf_range(2, 4)),
					"Pelvis": Vector3(0, 0, r.randf_range(-3, 3))})
			tag = "body"
		_:  # head tilting back upright
			from = MannequinPoses.add(base, {"Head": Vector3(r.randf_range(8, 14), 0, r.randf_range(-16, 16))})
			tag = "tilt"
	var f := r.randf_range(0.6, 0.82)
	var held := MannequinPoses.blend(from, to, f)
	var pos := global_position
	_push(base, held, pos, pos, yaw, yaw, r.randf_range(0.5, 0.9), MannequinMotion.Ease.SMOOTH, "", "prime-" + tag)
	var m := MannequinMotion.make(from, to, pos, pos, yaw, yaw, r.randf_range(0.6, 1.0), MannequinMotion.Ease.SNAP)
	m.progress = f
	m.parked = true
	m.tag = "primed-" + tag
	m.end_cue = "creak" if r.randf() < 0.4 else ""
	queue.append(m)
	_primed = true


## A small, real movement while the player only sees the reflection.
func _mirror_performance() -> void:
	var r := brain.rng
	var base := pose
	var pos := global_position
	var kind := r.randi_range(0, 3)
	if _seated and kind == 2:
		kind = 0
	match kind:
		0:  # the head turns towards the player's position
			var cam := get_viewport().get_camera_3d()
			var want := 0.0
			if cam != null:
				var to_cam := cam.global_position - global_position
				want = rad_to_deg(angle_difference(yaw, atan2(to_cam.x, to_cam.z)))
			var head_y := clampf(want, -70.0, 70.0)
			var target := base.duplicate()
			target["Head"] = Vector3(r.randf_range(-4, 6), head_y * 0.75, r.randf_range(-8, 8))
			target["Neck"] = Vector3(0, head_y * 0.25, 0)
			_push(base, target, pos, pos, yaw, yaw, r.randf_range(0.5, 1.0), MannequinMotion.Ease.SNAP,
					"creak" if r.randf() < 0.6 else "", "mirror-head")
		1:  # an arm lifts stiffly and drops again
			var side := "_L" if r.randf() < 0.5 else "_R"
			var lifted := MannequinPoses.add(base, {"UpperArm" + side: Vector3(-r.randf_range(25, 50), 0, 0),
					"Forearm" + side: Vector3(-r.randf_range(10, 30), 0, 0)})
			_push(base, lifted, pos, pos, yaw, yaw, r.randf_range(0.5, 0.8), MannequinMotion.Ease.SNAP, "creak", "mirror-arm")
			_pause(r.randf_range(0.3, 1.2))
			_push(lifted, base, pos, pos, yaw, yaw, r.randf_range(0.35, 0.6), MannequinMotion.Ease.SNAP,
					"friction" if r.randf() < 0.5 else "", "mirror-arm")
		2:  # a quarter turn on its heels towards the player
			var cam2 := get_viewport().get_camera_3d()
			if cam2 == null:
				return
			var to_cam2 := cam2.global_position - global_position
			var face := atan2(to_cam2.x, to_cam2.z)
			var turn := clampf(angle_difference(yaw, face), -deg_to_rad(35.0), deg_to_rad(35.0))
			var standing := MannequinPoses.add(base, {})
			_push(base, _gait_pose(0.0, 0.0, 0.0), pos, pos, yaw, yaw, 0.35, MannequinMotion.Ease.SNAP, "", "mirror-turn")
			_queue_pivot(yaw + turn)
			_push(_gait_pose(0.0, 0.0, 0.0), standing, pos, pos, yaw + turn, yaw + turn, 0.5,
					MannequinMotion.Ease.SNAP, "", "mirror-turn")
			anchor = anchor.duplicate()
			anchor["yaw"] = yaw + turn
		_:  # the torso shifts and the head drops
			var target2 := MannequinPoses.add(base, {"Torso": Vector3(r.randf_range(2, 6), r.randf_range(-8, 8), 0),
					"Head": Vector3(r.randf_range(6, 16), 0, r.randf_range(-10, 10))})
			_push(base, target2, pos, pos, yaw, yaw, r.randf_range(0.6, 1.1), MannequinMotion.Ease.SMOOTH,
					"friction" if r.randf() < 0.5 else "", "mirror-lean")


# --------------------------------------------------------------------------- scripted control
# Encounters take a mannequin out of its ordinary behaviour (set_scripted), place and pose it,
# move single parts, detach its head or let it collapse as a ragdoll. Once released, or
# when broken and nobody has seen any of its pieces for a while, it puts itself back
# together somewhere unseen and carries on.

const RAGDOLL_LAYER := 1 << 5
## Seconds nothing of a broken mannequin may be seen before it reassembles.
const RESTORE_UNSEEN_S := 25.0
const RESTORE_MIN_DISTANCE := 5.0
const SEGMENT_MASS := {
	"Pelvis": 6.0, "Torso": 9.0, "Neck": 0.8, "Head": 2.2, "UpperArm_L": 1.6, "UpperArm_R": 1.6,
	"Forearm_L": 1.1, "Forearm_R": 1.1, "Hand_L": 0.4, "Hand_R": 0.4, "Thigh_L": 3.5, "Thigh_R": 3.5,
	"Shin_L": 2.2, "Shin_R": 2.2, "Foot_L": 0.7, "Foot_R": 0.7,
}
## Joint limits (degrees: swing, twist) at the pivot of each child segment.
const RAGDOLL_LIMITS := {
	"Torso": Vector2(25, 15), "Neck": Vector2(30, 20), "Head": Vector2(35, 30),
	"UpperArm_L": Vector2(80, 40), "UpperArm_R": Vector2(80, 40), "Forearm_L": Vector2(70, 10),
	"Forearm_R": Vector2(70, 10), "Hand_L": Vector2(40, 15), "Hand_R": Vector2(40, 15),
	"Thigh_L": Vector2(55, 20), "Thigh_R": Vector2(55, 20), "Shin_L": Vector2(70, 5), "Shin_R": Vector2(70, 5),
	"Foot_L": Vector2(25, 8), "Foot_R": Vector2(25, 8),
}

var scripted := false
var collapsed := false
var head_body: RigidBody3D
var _rag: Dictionary = {}            # joint -> RigidBody3D
var _rag_root: Node3D
var _script_from: Dictionary = {}
var _script_to: Dictionary = {}
var _script_t := 1.0
var _script_len := 0.0
var _part_tweens: Dictionary = {}    # joint -> [from, to, t, len]
var _unseen_for := 0.0
var _restore_check := 0.0
## When false, a broken mannequin stays broken (until restore() is called).
var auto_restore := true
## Operation 006: a fixture stays where a script placed it for good (the crumpled figure in
## the nurses' station): it never roams, and encounters that pick mannequins leave it out.
var fixture := false
var _nudge_tw: Tween


## Operation 006 (the camera): turns [param joint] by a few degrees, [param delta_deg] on top
## of its current angle, over [param seconds], without leaving the current behaviour. Only
## while it is at rest (not moving or settling). Returns false when it cannot.
func nudge(joint: String, delta_deg: Vector3, seconds := 0.2) -> bool:
	if collapsed or head_body != null or current != null or settling or not queue.is_empty():
		return false
	var from := MannequinPoses.joint_angles(pose, joint)
	var to := from + delta_deg
	if _nudge_tw:
		_nudge_tw.kill()
	_nudge_tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_nudge_tw.tween_method(_nudge_set.bind(joint), from, to, maxf(seconds, 0.02))
	return true


func _nudge_set(v: Vector3, joint: String) -> void:
	if current == null and not collapsed:
		pose[joint] = v
		_apply()


func is_broken() -> bool:
	return collapsed or head_body != null


## Takes the mannequin out of (or back into) its ordinary behaviour. While scripted it holds
## still unless an encounter poses it.
func set_scripted(on: bool) -> void:
	if on == scripted:
		return
	scripted = on
	if on:
		# freeze whatever it was doing in its current pose
		if current != null:
			pose = current.pose_now()
			global_position = current.pos_now()
			yaw = current.yaw_now()
		current = null
		queue.clear()
		state = State.RESTING
		settling = false
		_script_t = 1.0
	elif not is_broken() and not fixture:
		_resume_after_script()


## Puts the mannequin at [param pos] facing [param yaw_rad] in a library pose, instantly.
func place_scripted(pos: Vector3, yaw_rad: float, pose_name := "stand") -> void:
	set_scripted(true)
	global_position = pos
	yaw = yaw_rad
	pose = MannequinPoses.get_pose(pose_name)
	_seated = pose_name == "sit"
	_split = 0.0
	_script_t = 1.0
	anchor = {"name": "", "via": nav.nearest_waypoint(pos) if nav else "", "position": pos, "yaw": yaw_rad,
			"pose": pose_name, "approach": pos}
	_apply()


## Blends to a library pose (or a pose Dictionary) over [param seconds] (0 = at once).
func pose_scripted(pose_name: Variant, seconds := 0.0) -> void:
	set_scripted(true)
	var to: Dictionary = pose_name if pose_name is Dictionary else MannequinPoses.get_pose(String(pose_name))
	if seconds <= 0.0:
		pose = to
		_script_t = 1.0
		_apply()
		return
	_script_from = pose.duplicate()
	_script_to = to
	_script_t = 0.0
	_script_len = seconds


## Rotates one joint to [param euler_deg] over [param seconds], independently of the rest.
func move_part(joint: String, euler_deg: Vector3, seconds := 0.6) -> void:
	set_scripted(true)
	_part_tweens[joint] = [MannequinPoses.joint_angles(pose, joint), euler_deg, 0.0, maxf(seconds, 0.01)]


func _scripted_tick(delta: float) -> void:
	if collapsed:
		_restore_tick(delta)
		return
	if _script_t < 1.0:
		_script_t = minf(1.0, _script_t + delta / maxf(_script_len, 0.01))
		var e := _script_t * _script_t * (3.0 - 2.0 * _script_t)
		pose = MannequinPoses.blend(_script_from, _script_to, e)
	for j in _part_tweens.keys():
		var tw: Array = _part_tweens[j]
		tw[2] = minf(1.0, float(tw[2]) + delta / float(tw[3]))
		var k := float(tw[2])
		pose[j] = (tw[0] as Vector3).lerp(tw[1], k * k * (3.0 - 2.0 * k))
		if k >= 1.0:
			_part_tweens.erase(j)
	_apply()
	if head_body != null:
		_restore_tick(delta)


## Detaches the head as a free rigid body (an egg-shaped shell that rolls and wobbles).
## [param velocity] (m/s) is given to it. Returns the body; calling it again returns the same one.
func detach_head(velocity := Vector3.ZERO) -> RigidBody3D:
	if head_body != null:
		return head_body
	set_scripted(true)
	var h := rig.joints["Head"] as MeshInstance3D
	head_body = _make_part_body("Head", h, get_parent())
	head_body.continuous_cd = true
	head_body.angular_damp = 0.25
	head_body.linear_damp = 0.05
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.32
	pm.rough = true
	head_body.physics_material_override = pm
	h.visible = false
	rig.head_detached = true
	head_body.linear_velocity = velocity
	head_body.angular_velocity = Vector3(brain.rng.randf_range(-1, 1), brain.rng.randf_range(-0.4, 0.4),
			brain.rng.randf_range(-1, 1)) * 3.0
	_unseen_for = 0.0
	return head_body


## Lets the whole figure fall as a jointed ragdoll; [param push] is a velocity (m/s) given
## to every part. It comes to rest and is then frozen in place.
func collapse(push := Vector3.ZERO) -> void:
	if collapsed:
		return
	set_scripted(true)
	_apply()
	collapsed = true
	body.collision_layer = 0
	_rag_root = Node3D.new()
	_rag_root.name = "%s_Ragdoll" % name
	get_parent().add_child(_rag_root)
	for j in MannequinPoses.JOINTS:
		if j == "Head" and head_body != null:
			continue
		var rb := _make_part_body(j, rig.joints[j] as MeshInstance3D, _rag_root)
		rb.linear_velocity = push * brain.rng.randf_range(0.85, 1.15)
		_rag[j] = rb
	for j in _rag:
		var parent_j := _parent_joint(j)
		if parent_j == "" or not _rag.has(parent_j):
			continue
		var jt := ConeTwistJoint3D.new()
		var lim: Vector2 = RAGDOLL_LIMITS.get(j, Vector2(30, 15))
		jt.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(lim.x))
		jt.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(lim.y))
		_rag_root.add_child(jt)
		jt.global_transform = (rig.joints[j] as Node3D).global_transform
		jt.node_a = jt.get_path_to(_rag[parent_j])
		jt.node_b = jt.get_path_to(_rag[j])
	model.visible = false
	_unseen_for = 0.0
	_freeze_when_still()


func _freeze_when_still() -> void:
	await get_tree().create_timer(2.5).timeout
	var t := 0.0
	while collapsed and t < 6.0:
		var moving := false
		for rb in _rag.values():
			if is_instance_valid(rb) and (rb as RigidBody3D).linear_velocity.length() > 0.08:
				moving = true
		if not moving:
			break
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	for rb in _rag.values():
		if is_instance_valid(rb):
			(rb as RigidBody3D).freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			(rb as RigidBody3D).freeze = true


## The body segment a finger belongs to (its nearest ancestor that is a rig joint).
func _owning_joint(n: Node) -> Node:
	var p := n.get_parent()
	while p != null and not rig.joints.values().has(p):
		p = p.get_parent()
	return p


func _parent_joint(j: String) -> String:
	var n := rig.joints[j] as Node3D
	var p := n.get_parent()
	return String(p.name) if p and rig.joints.has(String(p.name)) else ""


## A rigid body that looks exactly like one segment (its fingers included) where it is now.
func _make_part_body(j: String, seg: MeshInstance3D, parent: Node) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "%s_%s" % [name, j]
	rb.collision_layer = RAGDOLL_LAYER
	rb.collision_mask = HospitalRoom.WORLD_LAYER | RAGDOLL_LAYER
	rb.mass = float(SEGMENT_MASS.get(j, 1.0)) * pow(rig.leg_scale, 3.0)
	parent.add_child(rb)
	rb.global_transform = seg.global_transform
	var copy := MeshInstance3D.new()
	copy.mesh = seg.mesh
	rb.add_child(copy)
	for f in rig.fingers.values():
		if _owning_joint(f) == seg:
			var fc := MeshInstance3D.new()
			fc.mesh = (f as MeshInstance3D).mesh
			rb.add_child(fc)
			fc.transform = seg.global_transform.affine_inverse() * (f as Node3D).global_transform
	var cs := CollisionShape3D.new()
	var aabb := seg.mesh.get_aabb()
	if j == "Head":
		cs.shape = seg.mesh.create_convex_shape(true, true)
	elif j in ["Pelvis", "Torso", "Foot_L", "Foot_R", "Hand_L", "Hand_R"]:
		var box := BoxShape3D.new()
		box.size = aabb.size * 0.92
		cs.shape = box
		cs.position = aabb.get_center()
	else:
		var cap := CapsuleShape3D.new()
		cap.radius = maxf(0.01, minf(aabb.size.x, aabb.size.z) * 0.45)
		cap.height = maxf(cap.radius * 2.0 + 0.01, aabb.size.y * 0.95)
		cs.shape = cap
		cs.position = aabb.get_center()
	rb.add_child(cs)
	return rb


## Puts the mannequin back together at an unseen resting place and lets it carry on.
func restore() -> void:
	for rb in _rag.values():
		if is_instance_valid(rb):
			rb.queue_free()
	_rag.clear()
	if is_instance_valid(_rag_root):
		_rag_root.queue_free()
	if is_instance_valid(head_body):
		head_body.queue_free()
	head_body = null
	collapsed = false
	rig.head_detached = false
	(rig.joints["Head"] as Node3D).visible = true
	model.visible = true
	body.collision_layer = HospitalRoom.WORLD_LAYER
	_part_tweens.clear()
	scripted = false
	_resume_after_script(true)


func _resume_after_script(relocate := false) -> void:
	_script_t = 1.0
	state = State.RESTING
	if relocate and nav != null:
		var best := -1
		var p := _player_position()
		var order := range(nav.anchors.size())
		order.shuffle()
		for i in order:
			var a: Dictionary = nav.anchors[i]
			if _anchor_taken(a["name"]) or _anchor_visible(a["position"]):
				continue
			if p != Vector3.INF and _flat(a["position"]).distance_to(_flat(p)) < RESTORE_MIN_DISTANCE:
				continue
			best = i
			break
		if best >= 0:
			_place_at_anchor(nav.anchors[best])
	elif anchor.get("name", "") == "" and nav != null:
		anchor["via"] = nav.nearest_waypoint(global_position)
	dwell = brain.dwell_time()
	_apply()


## Reassembles once nothing of the broken figure has been seen for a while.
func _restore_tick(delta: float) -> void:
	if not auto_restore:
		return
	_restore_check -= delta
	if _restore_check > 0.0:
		return
	_restore_check = 0.5
	var pts := PackedVector3Array()
	if collapsed:
		for rb in _rag.values():
			if is_instance_valid(rb):
				pts.append((rb as Node3D).global_position)
	else:
		pts = rig.sample_points()
	if is_instance_valid(head_body):
		pts.append(head_body.global_position)
	var cam := get_viewport().get_camera_3d()
	var seen := false
	if cam != null:
		var half := Visibility.half_fov(cam, get_viewport().get_visible_rect().size.aspect())
		var margin := deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG + 10.0)
		var ex: Array[RID] = [body.get_rid()]
		if _player is CollisionObject3D:
			ex.append((_player as CollisionObject3D).get_rid())
		seen = Visibility.any_directly_seen(get_world_3d().direct_space_state, cam.global_transform, half, margin, pts, ex)
		if not seen:
			for mirror in get_tree().get_nodes_in_group(&"mirrors"):
				if mirror.has_method("get_plane") and Visibility.any_seen_in_mirror(get_world_3d().direct_space_state,
						cam.global_transform, half, margin, pts, mirror.get_plane(), ex):
					seen = true
					break
	var near := false
	var pp := _player_position()
	if pp != Vector3.INF:
		for q in pts:
			if _flat(q).distance_to(_flat(pp)) < RESTORE_MIN_DISTANCE * 0.6:
				near = true
	if seen or near:
		_unseen_for = 0.0
		return
	_unseen_for += 0.5
	if _unseen_for >= RESTORE_UNSEEN_S:
		_log("reassembled")
		restore()


# --------------------------------------------------------------------------- helpers

func _gait_pose(split: float, rock: float, lift: float) -> Dictionary:
	var p := _walk_base.duplicate()
	var leg := rig.leg_length()
	var a_l := MannequinPoses.leg_angle_for_offset(split * 0.5, leg)
	var a_r := MannequinPoses.leg_angle_for_offset(-split * 0.5, leg)
	p["Pelvis"] = Vector3(0, 0, -rock)
	p["Thigh_L"] = Vector3(a_l, 0, rock)
	p["Thigh_R"] = Vector3(a_r, 0, rock)
	p["Foot_L"] = Vector3(-a_l * 0.6, 0, 0)
	p["Foot_R"] = Vector3(-a_r * 0.6, 0, 0)
	var half_angle := asin(clampf(absf(split) * 0.5 / leg, 0.0, 0.9))
	# rig.apply scales the drop by leg_scale again: express it in base-figure metres
	p[MannequinPoses.DROP] = (leg * (1.0 - cos(half_angle)) - lift) / rig.leg_scale
	return p


func _push(p_from: Dictionary, p_to: Dictionary, pos_a: Vector3, pos_b: Vector3, yaw_a: float, yaw_b: float,
		dur: float, ease_kind: int, end_cue := "", tag := "") -> void:
	var m := MannequinMotion.make(p_from, p_to, pos_a, pos_b, yaw_a, yaw_b, dur, ease_kind)
	m.end_cue = end_cue
	m.tag = tag
	queue.append(m)


func _pause(seconds: float) -> void:
	var p := _queued_end_pose()
	var pos := _queued_end_pos()
	var y := _queued_end_yaw()
	_push(p, p, pos, pos, y, y, seconds, MannequinMotion.Ease.LINEAR, "", "pause")


func _queued_end_pose() -> Dictionary:
	if not queue.is_empty():
		return queue.back().to_pose
	if current != null:
		return current.to_pose
	return pose


func _queued_end_pos() -> Vector3:
	if not queue.is_empty():
		return queue.back().to_pos
	if current != null:
		return current.to_pos
	return global_position


func _queued_end_yaw() -> float:
	if not queue.is_empty():
		return queue.back().to_yaw
	if current != null:
		return current.to_yaw
	return yaw


func _player_position() -> Vector3:
	if _player != null:
		return _player.global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam != null else Vector3.INF


func _cue(cue: String) -> void:
	if cue == "":
		return
	var emitter: SpatialEmitter
	var at := global_position
	match cue:
		"step":
			emitter = steps_emitter
			var foot := "Foot_L" if _split > 0.0 else "Foot_R"
			at = (rig.joints[foot] as Node3D).global_position
			at.y = global_position.y + 0.02
		"creak":
			emitter = creak_emitter
			at = (rig.joints["Pelvis" if brain.rng.randf() < 0.5 else "Torso"] as Node3D).global_position
		"friction":
			emitter = friction_emitter
			at = (rig.joints["Pelvis"] as Node3D).global_position + Vector3(0, -0.3, 0)
		"settle":
			emitter = settle_emitter
			at = (rig.joints["Pelvis"] as Node3D).global_position
		_:
			return
	emitter.global_position = at
	emitter.play()


func _log(msg: String) -> void:
	if debug_log:
		print("[Mannequin %.1f] %s" % [brain.elapsed, msg])


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
