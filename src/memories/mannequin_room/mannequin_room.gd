extends MemoryModule
## M003 "The Mannequin Room" (R002). A dressmaker's workroom after hours: three aisles
## between tall cloth screens, a cutting desk at the back under a long fitting mirror, and
## mannequins everywhere - adult and child, all the same beige - standing, reaching,
## bowing their heads. The order book on the desk says which three must be turned away
## before the fitting: the lady in the blue scarf, the gentleman with his hand raised, the
## little one holding out her hands. Turning those three to face away passes the memory
## (walk out afterwards).
##
## The room changes while Claire works, and only where she is not looking: poses shift,
## heads turn towards her, figures stand in places she has already passed, a few come a
## little closer; the fitting mirror shows what her own eyes don't; a head comes loose
## somewhere behind her. Settling creaks and the odd footstep where nothing is. Most of
## them never move at all. The three she has turned stay turned - nothing ever undoes a
## correct action. A wrong one she turns may quietly turn back to watch her.
## Settings: items, grant, recovered (Arrays), pace (event-rate multiplier).

const MANNEQUIN := preload("res://src/entity/mannequin.tscn")
const LO := Vector3(-5.0, 0.0, -7.0)
const HI := Vector3(5.0, 3.0, 5.0)
const DRIFT_POSES := ["stand", "stand_head_down", "stand_head_tilt", "stand_arms_out"]
const CARD := "\"Before the fitting, turn them away. They must not watch.\n  The lady in the blue scarf.\n  The gentleman with his hand raised.\n  The little one holding out her hands.\""

var turned := 0
var stage := 0
var solved := false

var _rng := RandomNumberGenerator.new()
var _slots: Array[Vector3] = []
var _occupant: Dictionary = {}     # slot index -> Mannequin
var _slot_of: Dictionary = {}      # Mannequin -> slot index
var _clues: Array = []             # Mannequins that must be turned
var _drifters: Array = []          # Mannequins that may move
var _wrong: Dictionary = {}        # Mannequin -> seconds unseen since turned
var _locked: Dictionary = {}       # Mannequin -> true (turned clue; never moves again)
var _visited: Dictionary = {}      # slot index -> true (Claire has been near it)
var _event := 12.0
var _scan := 0.0
var _visit_t := 0.0
var _head_done := false
var _pace := 1.0
var _exit: MemoryPortal
var _lamps: Array[OmniLight3D] = []


func _on_begin() -> void:
	_rng.randomize()
	_pace = float(context.setting("pace", 1.0))
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, 0, 4.1)
	add_child(entry)
	MemoryKit.environment(self, Color(0.5, 0.46, 0.42), 0.17, 0.008)
	var root := MemoryKit.room(self, LO, HI, {"wall": "wall_paint", "floor": "cw_floor_wood", "ceiling": "ceiling_plaster"})
	MemoryKit.acoustic_all(root, "plaster")
	_build_screens()
	_build_back()
	for z in [2.5, -1.2, -5.0]:
		_lamps.append(MemoryKit.lamp(self, Vector3(0, 2.4, z), Color(1.0, 0.84, 0.64), 1.0, 7.5))
	_lamps.append(MemoryKit.lamp(self, Vector3(-3.4, 2.4, -1.0), Color(1.0, 0.8, 0.6), 0.6, 5.0))
	_lamps.append(MemoryKit.lamp(self, Vector3(3.4, 2.4, -1.0), Color(1.0, 0.8, 0.6), 0.6, 5.0))
	_exit = MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, HI.z - 0.16)), Vector2(0.9, 2.05))
	_exit.set_intensity(0.35)
	_exit.start_hum()
	_exit.entered.connect(func():
		if solved:
			pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
				"recovered": context.setting("recovered", ["fitting_room"])})
		else:
			abandon())
	loop_2d("amb_room_tone", -5.0, 2.0)
	_build_slots()
	_populate()
	if context.previous_outcome != "":
		thought("The workroom. Read the book again. Don't count them.", 4.0)
	else:
		get_tree().create_timer(1.5).timeout.connect(func():
			if is_inside_tree():
				thought("So many of them. Someone was going to dress all of these.", 3.5))


# ---------------------------------------------------------------- building

func _build_screens() -> void:
	var cloth := MemoryKit.mat("curtain_cloth")
	var frame := MemoryKit.mat("wood_varnish")
	for x in [-1.7, 1.7]:
		MemoryKit.box(self, Vector3(x, 1.05, -1.0), Vector3(0.06, 2.1, 6.0), cloth)
		MemoryKit.box(self, Vector3(x, 2.12, -1.0), Vector3(0.1, 0.05, 6.1), frame, false)
		for z in [-4.0, -1.0, 2.0]:
			MemoryKit.box(self, Vector3(x, 1.06, z), Vector3(0.08, 2.12, 0.08), frame, false)
	# bolts of cloth on low tables along the walls
	for e in [[Vector3(-4.6, 0.45, 2.0), Color(0.3, 0.32, 0.4)], [Vector3(4.6, 0.45, 2.6), Color(0.42, 0.3, 0.25)],
			[Vector3(4.6, 0.45, -4.2), Color(0.25, 0.3, 0.26)]]:
		MemoryKit.box(self, e[0], Vector3(0.6, 0.9, 1.4), frame)
		for k in 3:
			var b := MemoryKit.cylinder(self, e[0] + Vector3(0, 0.55, -0.4 + k * 0.4), 0.12, 0.55, MemoryKit.flat(e[1] * (0.8 + 0.15 * k), 1.0))
			b.rotation.z = PI * 0.5


func _build_back() -> void:
	# the cutting desk with the order book, under the fitting mirror
	var desk := MemoryKit.box(self, Vector3(0, 0.76, -6.2), Vector3(1.8, 0.05, 0.8), "wood_varnish")
	MemoryKit.collider(self, Vector3(0, 0.4, -6.2), Vector3(1.8, 0.8, 0.8))
	for lx in [-0.85, 0.85]:
		for lz in [-6.55, -5.85]:
			MemoryKit.box(self, Vector3(lx, 0.37, lz), Vector3(0.05, 0.74, 0.05), "wood_varnish", false)
	var book := MemoryKit.box(self, Vector3(0.2, 0.8, -6.1), Vector3(0.36, 0.03, 0.26), MemoryKit.flat(Color(0.3, 0.12, 0.1), 0.8))
	MemoryKit.box(self, Vector3(0.2, 0.817, -6.1), Vector3(0.33, 0.004, 0.24), "paper_old", false)
	MemoryKit.box(self, Vector3(-0.5, 0.79, -6.0), Vector3(0.25, 0.01, 0.06), "brass", false)  # shears
	var it := MemoryKit.usable(self, Vector3(0.2, 0.85, -6.0), Vector3(0.6, 0.3, 0.5), "Read the order book", [book])
	it.used.connect(func(_by):
		play_sound("tmp_pickup_paper", Vector3(0.2, 0.85, -6.1))
		thought(CARD, 8.0))
	# the order card pinned beside the mirror (so it can be read again from the room)
	var card := MemoryKit.box(self, Vector3(-1.25, 1.55, LO.z + 0.02), Vector3(0.5, 0.36, 0.01), "paper_old", false)
	card.name = "OrderCard"
	MemoryKit.label(self, "TURN AWAY BEFORE THE FITTING\n\nthe lady - blue scarf\nthe gentleman - hand raised\nthe little one - hands held out",
		Vector3(-1.25, 1.55, LO.z + 0.03), 0.0, 0.0009, Color(0.12, 0.1, 0.09), 48)
	# the long fitting mirror: it sees what Claire doesn't
	var frame := MemoryKit.box(self, Vector3(0, 1.45, LO.z + 0.03), Vector3(1.25, 2.1, 0.04), "wood_varnish", false)
	frame.name = "MirrorFrame"
	var mirror := PlanarMirror.new()
	mirror.size = Vector2(1.1, 1.95)
	mirror.name = "FittingMirror"
	mirror.position = Vector3(0, 1.45, LO.z + 0.06)
	add_child(mirror)


func _build_slots() -> void:
	for p in [Vector3(-3.3, 0, 1.2), Vector3(-3.3, 0, -0.3), Vector3(-3.3, 0, -1.8), Vector3(-3.3, 0, -3.3),
			Vector3(-4.35, 0, 0.4), Vector3(-4.35, 0, -2.6), Vector3(-0.85, 0, 0.8), Vector3(0.85, 0, -1.2),
			Vector3(-0.85, 0, -3.0), Vector3(3.3, 0, 1.0), Vector3(3.3, 0, -0.5), Vector3(3.3, 0, -2.0),
			Vector3(3.3, 0, -3.4), Vector3(4.35, 0, -1.2), Vector3(-3.6, 0, 3.3), Vector3(-2.2, 0, 3.6),
			Vector3(2.4, 0, 3.6), Vector3(3.8, 0, 3.2), Vector3(-3.6, 0, -5.6), Vector3(-2.1, 0, -5.4),
			Vector3(2.0, 0, -5.4), Vector3(3.6, 0, -5.7), Vector3(-1.2, 0, -4.6), Vector3(1.3, 0, 1.6)]:
		_slots.append(p)


func _populate() -> void:
	# [slot, variant, pose, clue]
	var cast := [
		[2, "female", "stand", "scarf"], [10, "male", "stand_reach", "hand"], [18, "child", "child_reach", "child"],
		[0, "male", "stand_head_down", ""], [5, "female", "stand_arms_out", ""], [6, "child", "stand", ""],
		[8, "female", "stand_head_tilt", ""], [11, "female", "stand", ""], [13, "child", "stand_head_down", ""],
		[14, "male", "stand", ""], [16, "female", "stand_head_down", ""], [20, "male", "stand_head_tilt", ""],
		[21, "female", "stand", ""], [12, "child", "stand_head_tilt", ""], [4, "male", "stand_arms_out", ""],
	]
	var i := 0
	for c in cast:
		var m := MANNEQUIN.instantiate() as Mannequin
		m.variant = c[1]
		m.name = "Mannequin%d" % i
		add_child(m)
		var slot: int = c[0]
		var at: Vector3 = _slots[slot]
		m.place_scripted(at, _face(at, Vector3(0, 0, 4.0)) + _rng.randf_range(-0.6, 0.6), c[2])
		_occupant[slot] = m
		_slot_of[m] = slot
		var clue: String = c[3]
		m.set_meta("clue", clue)
		if clue == "scarf":
			var scarf := MemoryKit.box(m, Vector3(0, 1.4, 0.02), Vector3(0.3, 0.09, 0.24), MemoryKit.flat(Color(0.12, 0.25, 0.6), 0.9), false)
			scarf.name = "Scarf"
			var tail := MemoryKit.box(m, Vector3(0.08, 1.2, 0.12), Vector3(0.07, 0.32, 0.02), MemoryKit.flat(Color(0.12, 0.25, 0.6), 0.9), false)
			tail.rotation.z = 0.15
		if clue != "":
			_clues.append(m)
		elif i % 2 == 1 or c[1] == "child":
			_drifters.append(m)
		var it := MemoryKit.usable(m, Vector3(0, 1.0, 0), Vector3(0.6, 1.8, 0.6), "Turn it around", [])
		it.name = "Turn"
		it.used.connect(_turn.bind(m, it))
		i += 1


static func _face(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(d.x, d.z)


# ---------------------------------------------------------------- turning them

func _turn(_by: Node, m: Mannequin, it: MemoryInteractable) -> void:
	if _locked.has(m) or m.get_meta("busy", false):
		return
	m.set_meta("busy", true)
	play_sound("mannequin_friction", m.global_position + Vector3(0, 0.1, 0))
	var tw := m.create_tween()
	tw.tween_property(m, "yaw", m.yaw + PI, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	m.set_meta("busy", false)
	play_sound("mannequin_settle", m.global_position + Vector3(0, 0.6, 0), {"gain_db": -4.0})
	if String(m.get_meta("clue", "")) != "":
		_locked[m] = true
		_drifters.erase(m)
		it.enabled = false
		turned += 1
		stage = mini(turned, 3)
		_event = minf(_event, _rng.randf_range(4.0, 8.0))
		if turned >= _clues.size():
			_solve()
		elif turned == 1:
			thought("One. It doesn't look any better from behind.", 3.0)
	else:
		if _wrong.has(m):
			_wrong.erase(m)
		else:
			_wrong[m] = 0.0
			if not _drifters.has(m):
				_drifters.append(m)


func _solve() -> void:
	solved = true
	for l in _lamps:
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", l.light_energy * 0.2, 0.12)
		tw.tween_property(l, "light_energy", l.light_energy, 0.6)
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	var p := player()
	# every figure she isn't looking at has turned away too
	for m in _occupant.values():
		if _locked.has(m) or m.rig.head_detached:
			continue
		if not _seen(m, true):
			m.yaw = _face(m.global_position, p.global_position) + PI if p else m.yaw + PI
	for k in 5:
		play_sound("mannequin_settle", (p.global_position if p else Vector3.ZERO) + Vector3(_rng.randf_range(-4, 4), 0.8, _rng.randf_range(-4, 4)),
			{"delay": k * 0.22, "gain_db": -6.0})
	_exit.set_intensity(1.0)
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		thought("They've all turned away. As if they were never looking at me.", 4.0)


# ---------------------------------------------------------------- what happens unseen

func _physics_process(delta: float) -> void:
	if is_finished():
		return
	var p := player()
	if p == null:
		return
	_visit_t -= delta
	if _visit_t <= 0.0:
		_visit_t = 0.5
		for i in _slots.size():
			if _slots[i].distance_to(p.global_position * Vector3(1, 0, 1)) < 2.2:
				_visited[i] = true
	# wrongly turned figures turn back to watch her, once nobody is looking
	for m in _wrong.keys():
		if not is_instance_valid(m):
			_wrong.erase(m)
			continue
		if _seen(m, true):
			_wrong[m] = 0.0
		else:
			_wrong[m] += delta
			if _wrong[m] > 7.0:
				_wrong.erase(m)
				m.yaw = _face(m.global_position, p.global_position)
				play_sound("mannequin_creak", m.global_position + Vector3(0, 1.2, 0), {"gain_db": -6.0})
	if solved:
		return
	_event -= delta * _pace
	if _event > 0.0:
		return
	var gaps := [[16.0, 28.0], [9.0, 17.0], [6.0, 12.0], [99.0, 99.0]]
	_event = _rng.randf_range(gaps[stage][0], gaps[stage][1])
	_happen(p)


func _happen(p: FirstPersonPlayer) -> void:
	var choices := ["shift", "shift", "head_turn", "steps"]
	if stage >= 1:
		choices += ["relocate", "relocate", "face_her", "head_turn"]
	if stage >= 2:
		choices += ["approach", "approach", "steps"]
		if not _head_done:
			choices.append("head")
	_rng.randi()
	var kind: String = choices[_rng.randi_range(0, choices.size() - 1)]
	match kind:
		"steps":
			# footsteps where nothing is (or is there?)
			var behind := p.global_position - Basis(Vector3.UP, p.get_yaw()) * Vector3(0, 0, -1) * _rng.randf_range(2.5, 4.0)
			for k in _rng.randi_range(2, 3):
				play_sound("mannequin_step", behind + Vector3(_rng.randf_range(-0.3, 0.3), 0.05, _rng.randf_range(-0.3, 0.3)),
					{"delay": k * _rng.randf_range(0.45, 0.7), "gain_db": -4.0})
		"shift":
			# a pose changes - slowly enough that the mirror can show it
			var m: Mannequin = _pick_unseen(false)
			if m:
				m.pose_scripted(DRIFT_POSES[_rng.randi_range(0, DRIFT_POSES.size() - 1)], _rng.randf_range(1.8, 3.2))
				if _rng.randf() < 0.6:
					play_sound("mannequin_subtle_joint_creak", m.global_position + Vector3(0, 1.2, 0), {"gain_db": -3.0})
		"head_turn":
			var m: Mannequin = _pick_unseen(false)
			if m:
				var local := m.global_basis.inverse() * (p.global_position - m.global_position)
				var a := clampf(rad_to_deg(atan2(local.x, local.z)), -50.0, 50.0)
				m.move_part("Head", Vector3(0, a, 0), _rng.randf_range(1.0, 2.0))
				play_sound("mannequin_creak", m.global_position + Vector3(0, 1.5, 0), {"gain_db": -8.0})
		"face_her":
			var m: Mannequin = _pick_unseen(true)
			if m:
				m.yaw = _face(m.global_position, p.global_position)
				play_sound("mannequin_settle", m.global_position + Vector3(0, 0.5, 0), {"gain_db": -6.0})
		"relocate":
			# a figure now stands somewhere she has already been
			var m: Mannequin = _pick_unseen(true)
			var s := _free_slot(p, true, false)
			if m and s >= 0:
				_move(m, s, p)
		"approach":
			var m: Mannequin = _pick_unseen(true)
			var s := _free_slot(p, false, true)
			if m and s >= 0:
				_move(m, s, p)
				play_sound("mannequin_step", _slots[s] + Vector3(0, 0.05, 0), {"gain_db": -6.0})
		"head":
			var m: Mannequin = _pick_unseen(true)
			if m:
				_head_done = true
				play_sound("mq_head_detach", m.global_position + Vector3(0, 1.5, 0))
				m.detach_head(Vector3(_rng.randf_range(-0.6, 0.6), 0.4, _rng.randf_range(-0.6, 0.6)))
				_drifters.erase(m)


func _move(m: Mannequin, slot: int, p: FirstPersonPlayer) -> void:
	_occupant.erase(_slot_of[m])
	_occupant[slot] = m
	_slot_of[m] = slot
	var at := _slots[slot]
	var pose: String = DRIFT_POSES[_rng.randi_range(0, DRIFT_POSES.size() - 1)]
	if m.variant == "child" and pose == "stand_arms_out":
		pose = "stand"
	m.place_scripted(at, _face(at, p.global_position) + _rng.randf_range(-0.25, 0.25), pose)
	if _rng.randf() < 0.5:
		play_sound("mannequin_settle", at + Vector3(0, 0.6, 0), {"gain_db": -5.0})


func _pick_unseen(also_mirror: bool) -> Mannequin:
	var pool := _drifters.filter(func(m): return is_instance_valid(m) and not _locked.has(m) \
		and not m.rig.head_detached and not m.get_meta("busy", false) and not _seen(m, also_mirror))
	if pool.is_empty():
		return null
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _free_slot(p: FirstPersonPlayer, visited_only: bool, closer: bool) -> int:
	var cam := get_viewport().get_camera_3d()
	var best := -1
	var cands: Array[int] = []
	for i in _slots.size():
		if _occupant.has(i):
			continue
		var d := _slots[i].distance_to(p.global_position * Vector3(1, 0, 1))
		if d < 2.0:
			continue
		if visited_only and not _visited.has(i):
			continue
		if closer and d > 4.5:
			continue
		if cam and _point_seen(cam, _slots[i] + Vector3(0, 1.0, 0)):
			continue
		cands.append(i)
	if not cands.is_empty():
		best = cands[_rng.randi_range(0, cands.size() - 1)]
	return best


func _seen(m: Mannequin, also_mirror: bool) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var size := get_viewport().get_visible_rect().size
	var half := Visibility.half_fov(cam, size.x / maxf(size.y, 1.0))
	var margin := deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG + 6.0)
	var space := get_world_3d().direct_space_state
	var pts := m.rig.sample_points()
	var ex: Array[RID] = [m.body.get_rid()]
	var p := player()
	if p:
		ex.append(p.get_rid())
	if Visibility.any_directly_seen(space, cam.global_transform, half, margin, pts, ex):
		return true
	if also_mirror:
		for mirror in get_tree().get_nodes_in_group(&"mirrors"):
			if mirror.has_method("get_plane") and Visibility.any_seen_in_mirror(space, cam.global_transform, half, margin,
					pts, mirror.get_plane(), ex):
				return true
	return false


func _point_seen(cam: Camera3D, at: Vector3) -> bool:
	var to := at - cam.global_position
	if to.length() < 0.8:
		return true
	if (-cam.global_basis.z).angle_to(to) > deg_to_rad(55.0):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, at, HospitalRoom.WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- the core's hooks

func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		solved = true
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", ["fitting_room"])})
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Something moves (now)", "Stage 1: relocations", "Stage 2: closer, a head",
		"Turn the next correct figure", "Solve (all turned away)"])


func dev_trigger(phase_name: String) -> void:
	var p := player()
	match phase_name:
		"Something moves (now)":
			if p:
				_happen(p)
		"Stage 1: relocations":
			stage = maxi(stage, 1)
			_event = 1.0
		"Stage 2: closer, a head":
			stage = maxi(stage, 2)
			_event = 1.0
		"Turn the next correct figure":
			for m in _clues:
				if not _locked.has(m):
					_turn(null, m, m.get_node("Turn"))
					break
		"Solve (all turned away)":
			for m in _clues:
				if not _locked.has(m):
					_locked[m] = true
					m.yaw += PI
					turned += 1
			stage = 3
			_solve()
