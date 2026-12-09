extends MemoryModule
## M002 "The Spider Room" (R002; arachnophobia). A small, ordinary, slightly neglected flat:
## a hall, a bathroom, a kitchen and a bedroom, and a low cupboard off the kitchen with a
## padlock on it. Something has been put away in that cupboard; the key is somewhere in the
## flat. (The spiders come from the ward's creature system - the same surface-crawling
## spiders as the sink encounter - here driven by this memory's own escalation.)
##
## Escalation, by what Claire does (and a little by time):
##   0  a few overlooked spiders sitting in corners and on the walls;
##   1  the cupboard is locked: spiders climb out of the drains, more on walls and
##      ceilings, skittering inside the walls;
##   2  searching: they come out from under furniture; more in every room;
##   3  the cupboard open: thick with them; the tin is at the back. Reaching in for it is
##      the last thing she does.
## No damage, no combat; they move irregularly and never in patterns. Walking out of the
## flat with the tin passes the memory; walking out without it abandons it.
## Settings: items, grant, recovered (Arrays), density (multiplier).

const CEIL := 2.6
const MAX_ALIVE := 95

var stage := 0
var has_key := false
var has_tin := false

var _director: CreatureDirector
var _rng := RandomNumberGenerator.new()
var _density := 1.0
var _searched := 0
var _faces: Dictionary = {}        # room -> Array of faces {o, u, v, n}
var _under: Array = []             # floor points under furniture
var _drains: Array = []            # [drain point, wall dir, rim y, outer y, inner half-extent]
var _nest: Array = []              # faces inside the cupboard
var _nest_alive: Array[Creature] = []
var _wanderers: Array[Creature] = []
var _climbers: Array[Creature] = []
var _refill := 2.0
var _drain_timer := 3.0
var _t := 0.0
var _cupboard_door: Node3D
var _cupboard_light: OmniLight3D
var _tin: Node3D
var _exit: MemoryPortal
var _kitchen_bulb: OmniLight3D
var _wall_loops: Array = []
var _reaching := false


func _on_begin() -> void:
	_rng.randomize()
	_density = float(context.setting("density", 1.0))
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, 0, 5.1)
	add_child(entry)
	MemoryKit.environment(self, Color(0.5, 0.46, 0.4), 0.16, 0.008)
	_director = CreatureDirector.new()
	_director.name = "Creatures"
	_director.max_spiders = 0
	_director.max_roaches = 0
	add_child(_director)
	_build()
	_exit = MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 5.84)), Vector2(0.86, 2.05))
	_exit.set_intensity(0.35)
	_exit.start_hum()
	_exit.entered.connect(_leave)
	loop_2d("amb_room_tone", -6.0, 2.0)
	loop_sound("drip", Vector3(-3.4, 0.3, 3.3), {"gain_db": -8.0})
	# stage 0: a handful of overlooked spiders, sitting still more than moving
	for i in 5:
		var room: String = ["hall", "kitchen", "bathroom", "bedroom", "kitchen"][i]
		var c := _spawn_on(room, false)
		if c:
			c.speed *= 0.4
	if context.previous_outcome != "":
		thought("The flat again. It's only spiders. Only spiders.", 4.0)
	else:
		get_tree().create_timer(2.0).timeout.connect(func():
			if is_inside_tree():
				thought("Somebody's flat. Somebody kept it tidy, once.", 3.5))


# ---------------------------------------------------------------- building

func _build() -> void:
	var rooms := {
		"hall": [Vector3(-0.9, 0, 0), Vector3(0.9, CEIL, 6.0), [{"wall": "n", "from": -0.45, "to": 0.45},
			{"wall": "w", "from": 3.0, "to": 3.85}, {"wall": "e", "from": 2.3, "to": 3.15}], "floor_ward"],
		"kitchen": [Vector3(-2.6, 0, -4.4), Vector3(2.6, CEIL, -0.32), [{"wall": "s", "from": -0.45, "to": 0.45},
			{"wall": "e", "from": -3.0, "to": -2.2, "head": 1.22}], "floor_terrazzo"],
		"bathroom": [Vector3(-4.0, 0, 2.0), Vector3(-1.22, CEIL, 5.0), [{"wall": "e", "from": 3.0, "to": 3.85}], "floor_mosaic"],
		"bedroom": [Vector3(1.22, 0, 1.4), Vector3(4.6, CEIL, 5.6), [{"wall": "w", "from": 2.3, "to": 3.15}], "cw_floor_wood"],
		"cupboard": [Vector3(2.92, 0, -3.6), Vector3(4.3, 1.3, -1.6), [{"wall": "w", "from": -3.0, "to": -2.2, "head": 1.22}], "wood_raw"],
	}
	for key in rooms:
		var r: Array = rooms[key]
		var lo: Vector3 = r[0]
		var hi: Vector3 = r[1]
		var wall := "wall_bath" if key == "bathroom" else ("wood_raw" if key == "cupboard" else "wall_paint")
		var root := MemoryKit.room(self, lo, hi, {"wall": wall, "floor": r[3], "ceiling": "ceiling_plaster"}, r[2])
		root.name = key.capitalize()
		MemoryKit.acoustic_all(root, "wood" if key == "cupboard" else ("tile" if key == "bathroom" else "plaster"))
		var faces := _room_faces(lo, hi)
		if key == "cupboard":
			_nest = faces
		else:
			_faces[key] = faces
	# lights: one bulb per room, the kitchen's unreliable
	MemoryKit.lamp(self, Vector3(0, 2.1, 2.6), Color(1.0, 0.8, 0.58), 0.9, 5.0)
	_kitchen_bulb = MemoryKit.lamp(self, Vector3(0, 2.1, -2.3), Color(1.0, 0.82, 0.6), 1.0, 6.0)
	MemoryKit.lamp(self, Vector3(-2.6, 2.1, 3.5), Color(0.9, 0.92, 1.0), 0.8, 4.5)
	MemoryKit.omni(self, Vector3(4.1, 0.9, 1.9), Color(1.0, 0.7, 0.45), 0.55, 4.0)
	_hall_props()
	_bathroom()
	_kitchen()
	_bedroom()
	_cupboard()


func _room_faces(lo: Vector3, hi: Vector3) -> Array:
	var s := hi - lo
	return [
		{"o": Vector3(lo.x, hi.y, lo.z), "u": Vector3(s.x, 0, 0), "v": Vector3(0, 0, s.z), "n": Vector3.DOWN, "kind": "ceiling"},
		{"o": Vector3(lo.x, 0.3, lo.z), "u": Vector3(s.x, 0, 0), "v": Vector3(0, s.y - 0.4, 0), "n": Vector3.BACK, "kind": "wall"},
		{"o": Vector3(lo.x, 0.3, hi.z), "u": Vector3(s.x, 0, 0), "v": Vector3(0, s.y - 0.4, 0), "n": Vector3.FORWARD, "kind": "wall"},
		{"o": Vector3(lo.x, 0.3, lo.z), "u": Vector3(0, 0, s.z), "v": Vector3(0, s.y - 0.4, 0), "n": Vector3.RIGHT, "kind": "wall"},
		{"o": Vector3(hi.x, 0.3, lo.z), "u": Vector3(0, 0, s.z), "v": Vector3(0, s.y - 0.4, 0), "n": Vector3.LEFT, "kind": "wall"},
		{"o": Vector3(lo.x, 0.0, lo.z), "u": Vector3(s.x, 0, 0), "v": Vector3(0, 0, s.z), "n": Vector3.UP, "kind": "floor"},
	]


func _hall_props() -> void:
	MemoryKit.box(self, Vector3(-0.65, 0.4, 1.4), Vector3(0.36, 0.8, 0.7), "wood_varnish")
	MemoryKit.box(self, Vector3(0.82, 1.6, 4.4), Vector3(0.05, 0.05, 0.9), "wood_varnish", false)
	var coat := MemoryKit.box(self, Vector3(0.74, 1.15, 4.3), Vector3(0.14, 0.8, 0.4), MemoryKit.flat(Color(0.2, 0.18, 0.16), 1.0), false)
	coat.rotation.z = 0.05
	MemoryKit.box(self, Vector3(0, 0.003, 3.0), Vector3(1.0, 0.006, 2.4), MemoryKit.flat(Color(0.28, 0.12, 0.1), 1.0), false)


func _bathroom() -> void:
	# the bath: bottom and four sides (a hollow basin spiders can climb out of)
	var x0 := -3.95
	var x1 := -3.2
	var z0 := 2.05
	var z1 := 3.75
	var enamel := MemoryKit.mat("enamel_white")
	MemoryKit.box(self, Vector3((x0 + x1) * 0.5, 0.075, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.15, z1 - z0), enamel)
	for w in [[Vector3(x0 + 0.03, 0.35, (z0 + z1) * 0.5), Vector3(0.06, 0.4, z1 - z0)],
			[Vector3(x1 - 0.03, 0.35, (z0 + z1) * 0.5), Vector3(0.06, 0.4, z1 - z0)],
			[Vector3((x0 + x1) * 0.5, 0.35, z0 + 0.03), Vector3(x1 - x0, 0.4, 0.06)],
			[Vector3((x0 + x1) * 0.5, 0.35, z1 - 0.03), Vector3(x1 - x0, 0.4, 0.06)]]:
		MemoryKit.box(self, w[0], w[1], enamel)
	var drain := Vector3(-3.575, 0.152, 3.5)
	MemoryKit.cylinder(self, drain + Vector3(0, 0.001, 0), 0.025, 0.004, MemoryKit.flat(Color(0.05, 0.05, 0.05), 0.4, 0.8))
	_drains.append([drain, Vector3.RIGHT, 0.55, 0.0, x1 - 0.06 - drain.x])
	loop_sound("enc_drain_gurgle", drain, {"gain_db": -10.0})
	# the sink and its mirror cabinet (a place to search)
	MemoryKit.box(self, Vector3(-2.4, 0.4, 2.2), Vector3(0.14, 0.8, 0.14), enamel)
	MemoryKit.box(self, Vector3(-2.4, 0.82, 2.25), Vector3(0.5, 0.08, 0.4), enamel)
	var cab := MemoryKit.box(self, Vector3(-2.4, 1.55, 2.09), Vector3(0.5, 0.6, 0.16), MemoryKit.flat(Color(0.75, 0.75, 0.72), 0.3, 0.2))
	_search_spot(Vector3(-2.4, 1.55, 2.3), Vector3(0.6, 0.7, 0.5), "Open the mirror cabinet", [cab],
		"Toothbrush. A comb. Hair in the comb.")
	MemoryKit.box(self, Vector3(-1.6, 0.25, 4.6), Vector3(0.4, 0.5, 0.5), enamel)


func _kitchen() -> void:
	# counter and sink along the north wall
	var top := MemoryKit.mat("slate")
	MemoryKit.box(self, Vector3(-0.9, 0.44, -4.1), Vector3(2.6, 0.88, 0.6), "wood_varnish")
	MemoryKit.box(self, Vector3(-0.9, 0.9, -4.1), Vector3(2.7, 0.04, 0.64), top)
	# the sink: a hollow basin set into the counter
	var enamel := MemoryKit.mat("ceramic_aged")
	var cx := 0.0
	var cz := -4.1
	MemoryKit.box(self, Vector3(cx, 0.73, cz), Vector3(0.62, 0.04, 0.46), enamel)
	for w in [[Vector3(cx - 0.29, 0.83, cz), Vector3(0.04, 0.2, 0.46)], [Vector3(cx + 0.29, 0.83, cz), Vector3(0.04, 0.2, 0.46)],
			[Vector3(cx, 0.83, cz - 0.21), Vector3(0.62, 0.2, 0.04)], [Vector3(cx, 0.83, cz + 0.21), Vector3(0.62, 0.2, 0.04)]]:
		MemoryKit.box(self, w[0], w[1], enamel)
	var drain := Vector3(cx, 0.752, cz)
	MemoryKit.cylinder(self, drain + Vector3(0, 0.001, 0), 0.022, 0.004, MemoryKit.flat(Color(0.05, 0.05, 0.05), 0.4, 0.8))
	_drains.append([drain, Vector3.BACK, 0.93, 0.92, 0.17])
	MemoryKit.cylinder(self, Vector3(cx, 1.05, cz - 0.25), 0.012, 0.3, "chrome_tarnished")
	# a table and two chairs
	MemoryKit.box(self, Vector3(-0.6, 0.74, -2.0), Vector3(1.1, 0.04, 0.75), "wood_varnish")
	for lx in [-1.1, -0.1]:
		for lz in [-2.3, -1.7]:
			MemoryKit.box(self, Vector3(lx, 0.36, lz), Vector3(0.04, 0.72, 0.04), "wood_varnish", false)
	MemoryKit.collider(self, Vector3(-0.6, 0.38, -2.0), Vector3(1.1, 0.76, 0.75))
	_under.append(Vector3(-0.6, 0.0, -2.0))
	for cz2 in [-2.75, -1.25]:
		MemoryKit.box(self, Vector3(-0.6, 0.45, cz2), Vector3(0.42, 0.05, 0.42), "wood_varnish")
	# a dresser with drawers (a place to search)
	var dr := MemoryKit.box(self, Vector3(-2.3, 0.45, -1.4), Vector3(0.5, 0.9, 1.1), "wood_varnish")
	_search_spot(Vector3(-2.0, 0.75, -1.4), Vector3(0.5, 0.4, 1.0), "Search the dresser drawers", [dr],
		"String. Candle ends. Receipts gone soft with damp.")
	_under.append(Vector3(-2.3, 0.0, -0.75))
	# the cupboard door frame, on the east wall
	MemoryKit.box(self, Vector3(2.55, 1.27, -2.6), Vector3(0.06, 0.06, 0.95), "wood_varnish", false)


func _bedroom() -> void:
	# an iron bed with a gap under it (somewhere for them to come from)
	var frame := MemoryKit.mat("iron_paint")
	MemoryKit.box(self, Vector3(3.6, 0.5, 4.3), Vector3(1.05, 0.18, 1.95), "mattress_ticking", false)
	MemoryKit.collider(self, Vector3(3.6, 0.5, 4.3), Vector3(1.05, 0.2, 1.95))
	for lx in [3.1, 4.1]:
		for lz in [3.35, 5.25]:
			MemoryKit.box(self, Vector3(lx, 0.3, lz), Vector3(0.04, 0.6, 0.04), frame, false)
	MemoryKit.box(self, Vector3(3.6, 0.75, 5.32), Vector3(1.05, 0.5, 0.04), frame, false)
	MemoryKit.box(self, Vector3(3.6, 0.62, 4.6), Vector3(1.0, 0.06, 1.3), MemoryKit.mat("cw_blanket"), false)
	_under.append(Vector3(3.6, 0.0, 4.3))
	_under.append(Vector3(3.35, 0.0, 3.8))
	# bedside table with a drawer (a place to search)
	var bt := MemoryKit.box(self, Vector3(2.85, 0.3, 5.2), Vector3(0.45, 0.6, 0.4), "wood_varnish")
	_search_spot(Vector3(2.85, 0.5, 5.0), Vector3(0.5, 0.35, 0.5), "Open the bedside drawer", [bt],
		"Hairpins. A dead watch. Nothing else.")
	# a wardrobe
	MemoryKit.box(self, Vector3(1.6, 1.0, 1.75), Vector3(0.7, 2.0, 0.6), "wood_varnish")
	_under.append(Vector3(1.6, 0.0, 2.15))


## The cupboard: low, dark, a padlocked door; the tin at the back.
func _cupboard() -> void:
	_cupboard_door = Node3D.new()
	_cupboard_door.position = Vector3(2.62, 0, -3.0)
	add_child(_cupboard_door)
	var door := MemoryKit.box(_cupboard_door, Vector3(-0.02, 0.6, 0.4), Vector3(0.04, 1.2, 0.8), "door_paint")
	var lock := MemoryKit.box(_cupboard_door, Vector3(-0.06, 0.7, 0.72), Vector3(0.03, 0.07, 0.05), "brass", false)
	lock.name = "Padlock"
	var it := MemoryKit.usable(_cupboard_door, Vector3(-0.15, 0.7, 0.4), Vector3(0.3, 0.6, 0.8), "Open the cupboard", [door, lock])
	it.used.connect(func(_by): _try_cupboard(it, lock))
	_cupboard_light = MemoryKit.omni(self, Vector3(3.9, 1.1, -2.2), Color(1.0, 0.72, 0.45), 0.0, 2.4)
	_tin = Node3D.new()
	_tin.position = Vector3(4.05, 0.0, -2.9)
	add_child(_tin)
	var t := MemoryKit.cylinder(_tin, Vector3(0, 0.05, 0), 0.09, 0.1, MemoryKit.flat(Color(0.5, 0.12, 0.08), 0.5, 0.6))
	MemoryKit.cylinder(_tin, Vector3(0, 0.105, 0), 0.092, 0.012, "brass")
	var take := MemoryKit.usable(self, Vector3(2.75, 0.6, -2.6), Vector3(0.5, 1.0, 0.8), "Reach in for the tin", [t])
	take.enabled = false
	take.name = "ReachIn"
	take.used.connect(func(_by): _reach_in(take))


func _search_spot(at: Vector3, size: Vector3, prompt: String, meshes: Array, found_nothing: String) -> void:
	var it := MemoryKit.usable(self, at, size, prompt, meshes)
	it.used.connect(func(_by):
		it.enabled = false
		_searched += 1
		play_sound("tmp_pickup_paper", at)
		if _searched >= 3 and not has_key:
			has_key = true
			play_sound("player_hand_contact", at)
			thought("A small key, under everything. It's warm.", 3.5)
		else:
			thought(found_nothing, 3.0)
		# whatever is opened, something was living behind it
		for i in 4 + _searched * 2:
			var c := _make(Vector3(at.x + _rng.randf_range(-0.3, 0.3), 0.002, at.z + _rng.randf_range(-0.3, 0.3)),
				Vector3.UP, Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)))
			if c:
				c.speed *= 1.6
		_set_stage(maxi(stage, 2)))


func _try_cupboard(it: MemoryInteractable, lock: Node3D) -> void:
	if stage >= 3:
		return
	if not has_key:
		play_sound("door_locked", _cupboard_door.global_position + Vector3(0, 0.7, 0.4))
		thought("Padlocked. The key's somewhere in the flat.", 3.0)
		_set_stage(maxi(stage, 1))
		return
	it.enabled = false
	play_sound("mem_lock_click", lock.global_position)
	lock.visible = false
	_set_stage(3)
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	play_sound("door_creak_slow", _cupboard_door.global_position + Vector3(0, 0.6, 0.4))
	var tw := _cupboard_door.create_tween()
	tw.tween_property(_cupboard_door, "rotation:y", deg_to_rad(-100.0), 1.6).set_trans(Tween.TRANS_SINE)
	for c in _cupboard_door.find_children("*", "StaticBody3D", true, false):
		(c as StaticBody3D).collision_layer = 0
	_cupboard_light.create_tween().tween_property(_cupboard_light, "light_energy", 0.55, 1.2)
	var reach := get_node_or_null("ReachIn") as MemoryInteractable
	if reach:
		reach.enabled = true
	await get_tree().create_timer(1.4).timeout
	if is_inside_tree():
		thought("Oh no. No, no, no.", 2.5)


# ---------------------------------------------------------------- escalation

func _set_stage(s: int) -> void:
	if s <= stage:
		return
	stage = s
	match s:
		1:
			# skittering inside the walls; the drains wake up
			for at in [Vector3(-1.0, 1.4, 4.4), Vector3(1.0, 0.6, 1.0), Vector3(-2.75, 2.0, -3.0)]:
				_wall_loops.append(loop_sound("m2_skitter_mass", at, {"gain_db": -6.0, "fade_in": 3.0}))
			_drain_timer = 0.5
		2:
			for at in [Vector3(1.3, 0.3, 4.8), Vector3(-1.3, 1.0, 1.0)]:
				_wall_loops.append(loop_sound("m2_skitter_mass", at, {"gain_db": -3.0, "fade_in": 2.0}))
			for i in 6:
				var u: Vector3 = _under.pick_random()
				_make(u + Vector3(_rng.randf_range(-0.2, 0.2), 0.002, _rng.randf_range(-0.2, 0.2)), Vector3.UP,
					Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)))
		3:
			loop_sound("m2_skitter_mass", Vector3(3.6, 0.6, -2.6), {"gain_db": 4.0, "fade_in": 1.5})
			loop_sound("enc_spiders_porcelain", Vector3(3.8, 0.3, -2.9), {"gain_db": -2.0, "fade_in": 1.5})
			for i in int(40 * _density):
				_spawn_nest()


## Target populations per stage (rooms) and spawning out of sight.
func _physics_process(delta: float) -> void:
	if is_finished():
		return
	_t += delta
	if stage == 0 and _t > 50.0:
		_set_stage(1)
	_wanderers = _wanderers.filter(func(c): return is_instance_valid(c))
	_nest_alive = _nest_alive.filter(func(c): return is_instance_valid(c))
	# drain climbers become wanderers once out of the basin
	for c in _climbers:
		if is_instance_valid(c) and c._path_i >= c.path.size() - 1:
			c.path = PackedVector3Array()
			c.path_normals = PackedVector3Array()
			c.quiet = false
	_climbers = _climbers.filter(func(c): return is_instance_valid(c) and not c.path.is_empty())
	var want := int([5, 16, 30, 34][stage] * _density)
	_refill -= delta
	if _refill <= 0.0 and _wanderers.size() < want and _alive() < MAX_ALIVE:
		_refill = _rng.randf_range(0.6, 2.2) / maxf(1.0, stage)
		var rooms := ["hall", "kitchen", "bathroom", "bedroom"]
		_spawn_on(rooms.pick_random(), true)
	if stage >= 1:
		_drain_timer -= delta
		if _drain_timer <= 0.0:
			_drain_timer = _rng.randf_range(2.5, 7.0) / (1.0 if stage < 2 else 1.6)
			_from_drain(_drains.pick_random())
	if stage >= 3 and _nest_alive.size() < int(36 * _density) and _alive() < MAX_ALIVE and not has_tin:
		_spawn_nest()
	if _kitchen_bulb and stage >= 1 and _rng.randf() < delta * 0.25:
		var tw := _kitchen_bulb.create_tween()
		tw.tween_property(_kitchen_bulb, "light_energy", 0.25, 0.05)
		tw.tween_property(_kitchen_bulb, "light_energy", 1.0, 0.12)
		play_sound("light_flicker", _kitchen_bulb.global_position, {"gain_db": -8.0})


func _alive() -> int:
	return _director.get_child_count()


func _make(pos: Vector3, normal: Vector3, dir: Vector3) -> Creature:
	if _alive() >= MAX_ALIVE:
		return null
	var c := _director.make(Creature.Kind.SPIDER, pos, normal, dir)
	if c == null:
		return null
	c.scale = Vector3.ONE * _rng.randf_range(0.85, 1.9)
	c.max_life = _rng.randf_range(35.0, 80.0)
	_wanderers.append(c)
	return c


## A spider on a wall, ceiling or floor of [param room]; out of sight unless [param anywhere] is false.
func _spawn_on(room: String, hidden: bool) -> Creature:
	var faces: Array = _faces.get(room, [])
	if faces.is_empty():
		return null
	var cam := get_viewport().get_camera_3d()
	for attempt in 8:
		var f: Dictionary = faces[_rng.randi_range(0, faces.size() - 1)]
		if f["kind"] == "floor" and stage < 2:
			continue
		var pos: Vector3 = f["o"] + f["u"] * _rng.randf_range(0.08, 0.92) + f["v"] * _rng.randf_range(0.08, 0.92)
		var n: Vector3 = f["n"]
		pos += n * 0.0015
		if hidden and cam and _in_view(cam, pos):
			continue
		var d: Vector3 = (f["u"] as Vector3).normalized().rotated(n, _rng.randf_range(-PI, PI))
		return _make(pos, n, d)
	return null


func _spawn_nest() -> void:
	if _nest.is_empty() or _alive() >= MAX_ALIVE:
		return
	var f: Dictionary = _nest[_rng.randi_range(0, _nest.size() - 1)]
	var pos: Vector3 = f["o"] + f["u"] * _rng.randf_range(0.06, 0.94) + f["v"] * _rng.randf_range(0.06, 0.94)
	if f["kind"] == "wall":
		pos.y = clampf(pos.y, 0.05, 1.25)
	var n: Vector3 = f["n"]
	var c := _director.make(Creature.Kind.SPIDER, pos + n * 0.0015, n, (f["u"] as Vector3).normalized().rotated(n, _rng.randf_range(-PI, PI)))
	if c == null:
		return
	c.flee_radius = 0.0
	c.max_life = 400.0
	c.speed = _rng.randf_range(0.03, 0.11)
	c.scale = Vector3.ONE * _rng.randf_range(1.0, 2.4)
	c.quiet = _rng.randf() < 0.7
	_nest_alive.append(c)


## A spider climbing out of a drain: up the basin's inside, over the rim, down the outside.
func _from_drain(d: Array) -> void:
	if _alive() >= MAX_ALIVE:
		return
	var drain: Vector3 = d[0]
	var wall: Vector3 = d[1]
	var rim: float = d[2]
	var out_y: float = d[3]
	var reach: float = d[4]
	var side := wall.cross(Vector3.UP).normalized() * _rng.randf_range(-0.12, 0.12)
	var inner := drain + wall * (reach - 0.005) + side
	var pts := PackedVector3Array([drain + Vector3(0, 0.003, 0), Vector3(inner.x, drain.y + 0.003, inner.z),
		Vector3(inner.x, rim - 0.01, inner.z), Vector3(inner.x, rim + 0.003, inner.z) + wall * 0.03,
		Vector3(inner.x, rim + 0.003, inner.z) + wall * 0.07, Vector3(inner.x, out_y + 0.003, inner.z) + wall * (0.12 if out_y > 0.5 else 0.08)])
	var nrm := PackedVector3Array([Vector3.UP, Vector3.UP, -wall, Vector3.UP, Vector3.UP, Vector3.UP])
	if out_y < 0.5:
		pts[5] = Vector3(inner.x, rim - 0.05, inner.z) + wall * 0.065
		nrm[5] = wall
		pts.append(Vector3(inner.x, 0.002, inner.z) + wall * 0.25)
		nrm.append(Vector3.UP)
	var c := _director.make(Creature.Kind.SPIDER, pts[0], Vector3.UP, pts[1] - pts[0])
	if c == null:
		return
	c.path = pts
	c.path_normals = nrm
	c.quiet = true
	c.speed = _rng.randf_range(0.06, 0.12)
	c.scale = Vector3.ONE * _rng.randf_range(0.8, 1.6)
	_climbers.append(c)
	if _rng.randf() < 0.6:
		play_sound("enc_drain_scratch", drain, {"gain_db": -6.0})


static func _in_view(cam: Camera3D, p: Vector3) -> bool:
	var to := p - cam.global_position
	return to.length() < 7.0 and (-cam.global_basis.z).angle_to(to) < deg_to_rad(48.0)


# ---------------------------------------------------------------- the last thing

func _reach_in(it: MemoryInteractable) -> void:
	if _reaching or has_tin:
		return
	_reaching = true
	it.enabled = false
	var p := player()
	if p == null:
		return
	hold_player(true)
	p.lock_look_at(_tin.global_position + Vector3(0, 0.08, 0), 0.9)
	var rest := p.head.position
	var fwd := Basis(Vector3.UP, p.get_yaw()) * Vector3(0, 0, -1)
	var tw := create_tween()
	tw.tween_property(p.head, "position", rest + Vector3(0, -0.72, 0) + fwd * 0.3, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var breath := loop_2d("claire_breathing_heavy", -4.0, 0.8)
	var mass := loop_2d("m2_skitter_mass", -6.0, 1.2)
	await tw.finished
	if not is_inside_tree():
		return
	# they pour towards the light of the opening, over the sill and round her
	for i in int(22 * _density):
		var from := Vector3(_rng.randf_range(3.3, 4.2), 0.002, _rng.randf_range(-3.4, -1.8))
		var c := _director.make(Creature.Kind.SPIDER, from, Vector3.UP, Vector3(-1, 0, _rng.randf_range(-0.4, 0.4)))
		if c:
			c.flee_radius = 0.0
			c.speed = _rng.randf_range(0.18, 0.34)
			c.goal = Vector3(2.62, 0.002, _rng.randf_range(-2.95, -2.25))
			c.scale = Vector3.ONE * _rng.randf_range(0.9, 2.0)
			c.quiet = _rng.randf() < 0.5
	for i in 6:
		_make(Vector3(2.4, _rng.randf_range(0.3, 1.1), _rng.randf_range(-3.15, -2.05)), Vector3.LEFT, Vector3(0, _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)))
	thought("Don't think. Reach.", 2.2)
	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree():
		return
	has_tin = true
	_tin.visible = false
	play_sound("mem_chime", p.head.global_position + fwd * 0.5)
	play_sound("player_hand_contact", _tin.global_position)
	var back := create_tween()
	back.tween_property(p.head, "position", rest, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade_2d(mass, -60.0, 4.0)
	fade_2d(breath, -12.0, 5.0)
	await back.finished
	if not is_inside_tree():
		return
	p.release_look(0.5)
	hold_player(false)
	_reaching = false
	# the nest settles back into the dark; the way out is brighter
	for c in _nest_alive:
		if is_instance_valid(c) and _rng.randf() < 0.6:
			c.hide_away()
	_cupboard_light.create_tween().tween_property(_cupboard_light, "light_energy", 0.1, 3.0)
	_exit.set_intensity(1.0)
	thought("A tin. Something rattles inside it. I'm not opening it here.", 4.0)


func _leave() -> void:
	if has_tin:
		pass_memory({"items": context.setting("items", ["red_tin"]), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", [])})
	else:
		abandon()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		has_tin = true
		_leave()
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Stage 1: drains and walls", "Stage 2: under the furniture", "Give the key",
		"Stage 3: open the cupboard", "Reach in"])


func dev_trigger(phase_name: String) -> void:
	match phase_name:
		"Stage 1: drains and walls":
			_set_stage(1)
		"Stage 2: under the furniture":
			_set_stage(2)
		"Give the key":
			has_key = true
		"Stage 3: open the cupboard":
			has_key = true
			for n in find_children("*", "MemoryInteractable", true, false):
				if (n as MemoryInteractable).prompt == "Open the cupboard":
					_try_cupboard(n, _cupboard_door.get_node("Padlock") if _cupboard_door.has_node("Padlock") else _cupboard_door)
		"Reach in":
			if stage < 3:
				dev_trigger("Stage 3: open the cupboard")
				await get_tree().create_timer(2.0).timeout
			var p := player()
			var it := get_node_or_null("ReachIn") as MemoryInteractable
			if p and it:
				p.global_position = Vector3(2.0, 0.0, -2.6)
				p.set_yaw(-PI * 0.5)
				_reach_in(it)
