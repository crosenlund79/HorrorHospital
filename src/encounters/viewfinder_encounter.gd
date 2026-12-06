class_name ViewfinderEncounter
extends Encounter
## Operation 006 (B2, B3): what the camera's finder shows. While Claire looks through it,
## now and then a mannequin inside the small frame moves, barely: the head turns a few
## degrees, a hand or a shoulder shifts, sometimes with the faintest creak of a joint.
## Nothing of it happens to the naked eye, and the camera stays usable afterwards.
##
## The first such glimpse (of a grown mannequin) arms a single scare: when the camera is
## next lowered, that mannequin is already standing nose to nose with her (nothing walks
## or appears on screen: it is simply there as the finder leaves the eye). A moment to
## take it in, then it falls to dust and ash like the Carnival Window's figure, silently
## but for the crumbling itself. The mannequin itself turns up again later in another
## room (it is the same one: no copy is left anywhere). Once per session.

@export var twitch_interval := Vector2(2.6, 6.5)
@export var first_twitch_delay := Vector2(1.3, 2.8)
## Mannequins within this range and this half-angle of the finder's centre can move.
@export var view_range := 10.0
@export var finder_cone_deg := 14.0
@export var creak_chance := 0.55
## The scare: gap from the eye to the figure's nose (m), how long it stands there before
## it crumbles, the crumbling, and how far away the mannequin must be put back.
@export var face_gap := 0.12
@export var hold_seconds := 1.5
@export var disintegrate_seconds := 1.7
@export var ash_wind := Vector3(0.0, 0.2, 0.0)
@export var restore_distance := 7.0
## At least this much clear floor is needed in front of her for the figure to stand there.
@export var clearance := 0.6

var armed: Node3D = null
var done := false
var twitches := 0
var _cam: AntiqueCamera
var _next := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	once = true
	_rng.randomize()
	_hook.call_deferred()


func _hook() -> void:
	_cam = AntiqueCamera.of(get_tree())
	if _cam:
		_cam.viewing_changed.connect(_on_viewing)


func _on_viewing(on: bool) -> void:
	if on:
		_next = _rng.randf_range(first_twitch_delay.x, first_twitch_delay.y)
	elif armed != null and not done and not running and _can_scare():
		start()


func _process(delta: float) -> void:
	if _cam == null or not _cam.viewing or _cam.view_amount() < 0.95 or running:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = _rng.randf_range(twitch_interval.x, twitch_interval.y)
	var m := pick_in_finder()
	if m:
		twitch(m)


## The unoccluded mannequin nearest the finder's centre, or null.
func pick_in_finder() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var space := get_world_3d().direct_space_state
	var fwd := -cam.global_basis.z
	var best: Node3D = null
	var best_a := deg_to_rad(finder_cone_deg)
	for n in get_tree().get_nodes_in_group(&"mannequins"):
		var m := n as Mannequin
		if m == null or not m.is_visible_in_tree() or m.is_broken() or m.scripted and not m.fixture:
			continue
		var head := (m.rig.joints["Head"] as Node3D).global_position
		var d := head - cam.global_position
		if d.length() > view_range:
			continue
		var a := fwd.angle_to(d)
		if a > best_a:
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, HospitalRoom.WORLD_LAYER)
		var ex: Array[RID] = [m.body.get_rid()]
		var p := ctx.player()
		if p:
			ex.append(p.get_rid())
		q.exclude = ex
		if not space.intersect_ray(q).is_empty():
			continue
		best = m
		best_a = a
	return best


## A tiny movement of one joint of [param m]; the first of a grown roaming mannequin arms
## the scare.
func twitch(m: Node3D) -> bool:
	var mq := m as Mannequin
	var r := _rng.randf()
	var joint := "Head"
	var delta := Vector3(_rng.randf_range(-3.5, 3.5), _rng.randf_range(-6.0, 6.0), _rng.randf_range(-3.0, 3.0))
	if r > 0.75:
		joint = "UpperArm_L" if _rng.randf() < 0.5 else "UpperArm_R"
		delta = Vector3(_rng.randf_range(-3.0, 3.0), 0.0, _rng.randf_range(-2.5, 2.5))
	elif r > 0.45:
		joint = "Hand_L" if _rng.randf() < 0.5 else "Hand_R"
		delta = Vector3(_rng.randf_range(-9.0, 9.0), 0.0, _rng.randf_range(-5.0, 5.0))
	if not mq.nudge(joint, delta, _rng.randf_range(0.12, 0.32)):
		return false
	twitches += 1
	if _rng.randf() < creak_chance:
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_at("mannequin_subtle_joint_creak", (mq.rig.joints[joint] as Node3D).global_position)
	if armed == null and not done and not mq.fixture and mq.variant != "child":
		armed = mq
	return true


func _can_scare() -> bool:
	var ad := AudioDirector.of(get_tree())
	if ad and ad.is_encounter_active():
		return false
	var p := ctx.player()
	var cam := get_viewport().get_camera_3d()
	if p == null or cam == null or not bool(p.get("movement_enabled")):
		return false
	# room to stand in front of her (no wall, door or bed in the way)
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var space := get_world_3d().direct_space_state
	for h in [0.3, 1.0, 1.55]:
		var from := p.global_position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * clearance, HospitalRoom.WORLD_LAYER)
		q.exclude = [p.get_rid()]
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func run() -> void:
	var m := armed as Mannequin
	var p := ctx.player()
	var cam := get_viewport().get_camera_3d()
	if m == null or p == null or cam == null:
		done = true
		return
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var figure := CarnivalScareFigure.new()
	figure.name = "ViewfinderFigure"
	get_tree().current_scene.add_child(figure)
	figure.build(m.variant, false)
	# standing upright, its face to hers; the head tipped to meet her eyes
	var b := Basis.looking_at(fwd, Vector3.UP)
	figure.lying = b
	figure.target = b
	figure.set_progress(1.0)
	var eye := cam.global_position
	var nose := figure.nose_tip_local()
	var tilt := clampf(rad_to_deg(atan2((p.global_position.y + nose.y) - eye.y, 0.25)), -18.0, 18.0)
	figure.set_neck(tilt)
	nose = figure.nose_tip_local()
	var pivot := eye + fwd * face_gap - b * nose
	pivot.y = p.global_position.y
	figure.global_position = pivot
	# the ward's own mannequin is this one: it leaves its place unseen, under the finder
	var home := m.global_position
	ctx.relocate(m, home + Vector3(0, -40.0, 0), rad_to_deg(m.yaw), "stand")
	m.visible = false
	figure.visible = true
	ctx.layer("claire_gasp", {"delay": 0.35, "gain_db": -6.0})
	await ctx.wait(hold_seconds)
	ctx.sound("carnival_mannequin_disintegration", figure.global_position + b * figure.head_centre_local() * 0.6,
			{"from": 0.17})
	figure.disintegrate(disintegrate_seconds, ash_wind - fwd * 0.25)
	done = true
	armed = null
	await ctx.wait(disintegrate_seconds + 1.0)
	_return_later(m, home)


## Puts [param m] back into the hospital in another room, far from her and unseen.
func _return_later(m: Mannequin, home: Vector3) -> void:
	while is_instance_valid(m):
		await ctx.wait(1.5)
		var p := ctx.player()
		if p == null or m.nav == null:
			continue
		var choices: Array = []
		for a in m.nav.anchors:
			var pos: Vector3 = a["position"]
			if pos.distance_to(p.global_position) < restore_distance or pos.distance_to(home) < 4.0:
				continue
			if m._anchor_taken(String(a["name"])):
				continue
			if ctx.is_seen(PackedVector3Array([pos + Vector3(0, 1.4, 0), pos + Vector3(0, 0.6, 0)])):
				continue
			choices.append(a)
		if choices.is_empty():
			continue
		var a: Dictionary = choices[_rng.randi_range(0, choices.size() - 1)]
		ctx.relocate(m, a["position"], rad_to_deg(float(a["yaw"])), String(a["pose"]))
		m.visible = true
		ctx.override(m, false)
		return
