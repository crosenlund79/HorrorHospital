extends MemoryModule
## M004 "The Burn Room" (R002; the Burn Ward grown into a memory of its own). A small
## residential annex at night: a corridor, a day room, an office and, at the end, the room
## where it happened - the figure on the floor under the heavy, filthy fire blanket, as in
## the ward. It begins restrained: scorch marks, blistered paint, a chair burnt down one
## side, a soot line under the ceiling, distant crackling and an orange glow round the
## half-open door at the end. It does not stay restrained.
##
## The puzzle is a reconstruction. The office holds the fire report: how it started, in
## what order. Claire puts it back together with her own hands - lights the paraffin
## heater, lays the typed pages (from the day room, beside the typewriter) across it, and
## closes the door. Each step the fire grows: flames climb the curtains and the bed, smoke
## thickens under the ceiling, the light swings and deepens, the roar swells and, under the
## blanket, someone screams into the wool. Done in the report's order, the fire takes the
## room and then is over: the door opens on ash and the figure, still covered. Done in
## another order, the room refuses it ("That isn't how it happened.") and everything is as
## it was. Nothing says whose pages they were.
##
## Authored fire (shader flames, smoke sheets, flickering lights), no propagation
## simulation; no injuries shown; the figure never uncovered. Settings: items, grant,
## recovered (Arrays).

const FIGURE := "res://assets/models/blanket_figure.glb"
const STEPS := ["heater", "pages", "door"]
const REPORT := "FIRE BRIGADE - REPORT OF FIRE\nOrigin: back bedroom.\nA paraffin heater had been lit some time before.\nTyped sheets of paper were later laid across its top.\nThe door of the room was then closed - the last thing anyone did.\nThe occupant was found on the floor, under a fire blanket."

var stage := 0
var solved := false
var carrying_pages := false

var _done: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _flames: Array = []            # [MeshInstance3D, stage it appears at, full scale]
var _fire_lights: Array = []       # [OmniLight3D, stage, energy]
var _smoke: MeshInstance3D
var _smoke_mat: ShaderMaterial
var _door: Node3D
var _door_open := true    # (it starts ajar: the first use closes it)
var _door_it: MemoryInteractable
var _heater_glow: OmniLight3D
var _heater_it: MemoryInteractable
var _heater_pages: Node3D
var _table_pages: Node3D
var _table_it: MemoryInteractable
var _place_it: MemoryInteractable
var _figure_point := Vector3.ZERO
var _roars: Array[SpatialEmitter] = []
var _crackle: SpatialEmitter
var _scream_t := 20.0
var _exit: MemoryPortal
var _flicker_t := 0.0
var _flame_shader: Shader


func _on_begin() -> void:
	_rng.randomize()
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, 0, 7.1)
	add_child(entry)
	MemoryKit.environment(self, Color(0.42, 0.4, 0.4), 0.13, 0.012)
	_flame_shader = _make_flame_shader()
	_build()
	_exit = MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 7.84)), Vector2(0.88, 2.05))
	_exit.set_intensity(0.35)
	_exit.start_hum()
	_exit.entered.connect(func():
		if solved:
			pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
				"recovered": context.setting("recovered", ["the_fire_report"])})
		else:
			abandon())
	loop_2d("amb_room_tone", -6.0, 2.0)
	_crackle = loop_sound("enc_fire_crackle", Vector3(0.6, 0.6, -3.2), {"gain_db": -10.0, "fade_in": 3.0})
	_apply_stage()
	if context.previous_outcome != "":
		thought("Back here. The report said what happened. Do it the way it happened.", 4.0)
	else:
		get_tree().create_timer(1.6).timeout.connect(func():
			if is_inside_tree():
				thought("Something burnt here. Not long ago.", 3.0))


# ---------------------------------------------------------------- building

func _build() -> void:
	var rooms := [
		["Corridor", Vector3(-1.0, 0, 0), Vector3(1.0, 2.8, 8.0), [{"wall": "n", "from": -0.5, "to": 0.5},
			{"wall": "w", "from": 4.6, "to": 5.5}, {"wall": "e", "from": 4.8, "to": 5.7}], "floor_ward", "wall_paint"],
		["DayRoom", Vector3(-5.32, 0, 3.0), Vector3(-1.32, 2.8, 7.4), [{"wall": "e", "from": 4.6, "to": 5.5}], "cw_floor_wood", "wall_paint"],
		["Office", Vector3(1.32, 0, 4.0), Vector3(4.4, 2.8, 7.4), [{"wall": "w", "from": 4.8, "to": 5.7}], "floor_ward", "wall_paint"],
		["BurnRoom", Vector3(-2.6, 0, -5.0), Vector3(2.6, 2.8, -0.32), [{"wall": "s", "from": -0.5, "to": 0.5}], "cw_floor_wood", "wall_paint"],
	]
	for r in rooms:
		var root := MemoryKit.room(self, r[1], r[2], {"wall": r[5], "floor": r[4], "ceiling": "ceiling_plaster"}, r[3])
		root.name = r[0]
		MemoryKit.acoustic_all(root, "plaster")
	var soot := MemoryKit.flat(Color(0.05, 0.04, 0.035), 1.0)
	var char_ := MemoryKit.flat(Color(0.07, 0.06, 0.05), 1.0)
	# corridor: a soot band under the ceiling, blistered patches, burn marks near the end
	MemoryKit.box(self, Vector3(-0.99, 2.62, 2.0), Vector3(0.01, 0.36, 4.0), soot, false)
	MemoryKit.box(self, Vector3(0.99, 2.62, 2.0), Vector3(0.01, 0.36, 4.0), soot, false)
	for e in [[Vector3(-0.985, 1.4, 0.8), Vector3(0.01, 1.1, 0.7)], [Vector3(0.985, 0.9, 1.6), Vector3(0.01, 0.8, 0.5)],
			[Vector3(0.2, 0.002, 0.9), Vector3(0.9, 0.004, 0.7)], [Vector3(-0.3, 0.002, 2.4), Vector3(0.5, 0.004, 0.4)]]:
		MemoryKit.box(self, e[0], e[1], char_, false, false)
	MemoryKit.lamp(self, Vector3(0, 2.2, 5.6), Color(1.0, 0.8, 0.56), 0.5, 4.5)
	MemoryKit.prop(self, "res://assets/models/extinguisher.glb", Vector3(0.88, 0.0, 6.3), -PI * 0.5, 0.6)
	# the day room: the typewriter table and its pages; a chair burnt down one side
	MemoryKit.box(self, Vector3(-3.6, 0.72, 5.8), Vector3(1.1, 0.04, 0.7), "wood_varnish")
	MemoryKit.collider(self, Vector3(-3.6, 0.36, 5.8), Vector3(1.1, 0.72, 0.7))
	for lx in [-4.1, -3.1]:
		for lz in [5.5, 6.1]:
			MemoryKit.box(self, Vector3(lx, 0.35, lz), Vector3(0.04, 0.7, 0.04), "wood_varnish", false)
	var tw_body := MemoryKit.box(self, Vector3(-3.75, 0.8, 5.85), Vector3(0.42, 0.12, 0.34), MemoryKit.flat(Color(0.08, 0.08, 0.09), 0.4, 0.3))
	MemoryKit.cylinder(self, Vector3(-3.75, 0.88, 5.98), 0.025, 0.44, MemoryKit.flat(Color(0.06, 0.06, 0.06), 0.5)).rotation.z = PI * 0.5
	_table_pages = Node3D.new()
	_table_pages.position = Vector3(-3.3, 0.745, 5.75)
	add_child(_table_pages)
	for k in 4:
		var pg := MemoryKit.box(_table_pages, Vector3(k * 0.01, k * 0.003, k * 0.008), Vector3(0.21, 0.002, 0.29), "paper_old", false)
		pg.rotation.y = _rng.randf_range(-0.1, 0.1)
	_table_it = MemoryKit.usable(self, Vector3(-3.3, 0.8, 5.75), Vector3(0.5, 0.3, 0.5), "Take the typed pages", [tw_body])
	_table_it.used.connect(_take_pages)
	MemoryKit.prop(self, "res://assets/models/chair_wood.glb", Vector3(-4.6, 0, 4.0), 0.6, 0.9, true)
	MemoryKit.box(self, Vector3(-4.6, 0.5, 4.0), Vector3(0.05, 0.7, 0.4), char_, false, false)
	MemoryKit.box(self, Vector3(-5.31, 2.4, 5.0), Vector3(0.01, 0.7, 4.0), soot, false)
	MemoryKit.lamp(self, Vector3(-3.3, 2.1, 5.2), Color(1.0, 0.78, 0.55), 0.55, 4.5)
	# the office: the report on the desk
	MemoryKit.box(self, Vector3(3.6, 0.74, 6.6), Vector3(1.2, 0.04, 0.6), "wood_varnish")
	MemoryKit.collider(self, Vector3(3.6, 0.37, 6.6), Vector3(1.2, 0.74, 0.6))
	MemoryKit.prop(self, "res://assets/models/filing_cabinet.glb", Vector3(4.0, 0, 4.4), PI, 1.3, true)
	var rep := MemoryKit.box(self, Vector3(3.5, 0.765, 6.55), Vector3(0.22, 0.006, 0.3), "manila")
	var it := MemoryKit.usable(self, Vector3(3.5, 0.8, 6.55), Vector3(0.5, 0.3, 0.5), "Read the report", [rep])
	it.used.connect(func(_by):
		play_sound("tmp_pickup_paper", Vector3(3.5, 0.8, 6.55))
		thought(REPORT, 9.0))
	MemoryKit.lamp(self, Vector3(3.0, 2.1, 5.7), Color(1.0, 0.85, 0.62), 0.6, 4.5)
	_build_burn_room()


func _build_burn_room() -> void:
	var char_ := MemoryKit.flat(Color(0.06, 0.05, 0.045), 1.0)
	# the door, half open, orange light round it
	_door = Node3D.new()
	_door.position = Vector3(-0.5, 0, -0.24)
	add_child(_door)
	var leaf := MemoryKit.box(_door, Vector3(0.5, 1.05, 0), Vector3(1.0, 2.1, 0.05), "door_paint")
	MemoryKit.box(_door, Vector3(0.88, 1.0, 0.04), Vector3(0.03, 0.03, 0.08), "brass", false)
	_door.rotation.y = deg_to_rad(-35.0)
	_door_it = MemoryKit.usable(_door, Vector3(0.5, 1.05, 0), Vector3(1.0, 1.6, 0.4), "Close the door", [leaf])
	_door_it.used.connect(_use_door)
	# the figure, on the floor by the bed, under the fire blanket
	var fig := MemoryKit.prop(self, FIGURE, Vector3(-0.2, 0.0, -3.0), PI * 0.5)
	if fig:
		_figure_point = fig.global_transform * Vector3(0.52, 0.16, 0.04)
	else:
		_figure_point = Vector3(-0.2, 0.2, -3.0)
	MemoryKit.collider(self, Vector3(-0.2, 0.15, -3.0), Vector3(0.7, 0.3, 1.8))
	# the bed (iron frame, scorched mattress), a wardrobe, the window and its curtains
	var iron := MemoryKit.mat("iron_paint")
	MemoryKit.box(self, Vector3(-1.7, 0.48, -3.4), Vector3(1.0, 0.16, 1.95), "mattress_ticking")
	MemoryKit.box(self, Vector3(-1.55, 0.565, -3.2), Vector3(0.55, 0.01, 0.9), char_, false, false)
	MemoryKit.collider(self, Vector3(-1.7, 0.3, -3.4), Vector3(1.0, 0.6, 1.95))
	for lx in [-2.18, -1.22]:
		for lz in [-4.35, -2.45]:
			MemoryKit.box(self, Vector3(lx, 0.3, lz), Vector3(0.04, 0.6, 0.04), iron, false)
	MemoryKit.box(self, Vector3(-1.7, 0.8, -4.38), Vector3(1.0, 0.6, 0.04), iron, false)
	MemoryKit.box(self, Vector3(2.2, 1.0, -4.5), Vector3(0.7, 2.0, 0.55), "wood_varnish")
	MemoryKit.box(self, Vector3(1.86, 1.2, -4.5), Vector3(0.01, 1.4, 0.5), char_, false, false)
	MemoryKit.box(self, Vector3(0.2, 1.6, -4.99), Vector3(1.2, 1.1, 0.02), MemoryKit.flat(Color(0.02, 0.02, 0.03), 0.1, 0.0), false)
	for x in [-0.55, 0.95]:
		MemoryKit.box(self, Vector3(x, 1.5, -4.93), Vector3(0.5, 1.9, 0.03), "curtain_cloth", false)
	# the paraffin heater (its knob, its top where the pages go)
	var heater := Node3D.new()
	heater.position = Vector3(1.4, 0, -2.6)
	add_child(heater)
	var body := MemoryKit.cylinder(heater, Vector3(0, 0.3, 0), 0.17, 0.6, MemoryKit.flat(Color(0.18, 0.2, 0.18), 0.6, 0.4))
	MemoryKit.cylinder(heater, Vector3(0, 0.62, 0), 0.19, 0.04, "chrome_tarnished")
	MemoryKit.collider(heater, Vector3(0, 0.32, 0), Vector3(0.38, 0.64, 0.38))
	var knob := MemoryKit.cylinder(heater, Vector3(0, 0.15, 0.18), 0.03, 0.03, "brass")
	knob.rotation.x = PI * 0.5
	_heater_glow = MemoryKit.omni(heater, Vector3(0, 0.45, 0), Color(1.0, 0.45, 0.15), 0.0, 2.2, false)
	_heater_it = MemoryKit.usable(heater, Vector3(0, 0.35, 0.1), Vector3(0.45, 0.6, 0.45), "Light the heater", [body, knob])
	_heater_it.used.connect(_use_heater)
	_heater_pages = Node3D.new()
	_heater_pages.position = Vector3(0, 0.645, 0)
	_heater_pages.visible = false
	heater.add_child(_heater_pages)
	for k in 3:
		var pg := MemoryKit.box(_heater_pages, Vector3(k * 0.02 - 0.02, k * 0.003, k * 0.01), Vector3(0.21, 0.002, 0.29), "paper_old", false)
		pg.rotation.y = _rng.randf_range(-0.4, 0.4)
	_place_it = MemoryKit.usable(heater, Vector3(0, 0.7, 0), Vector3(0.45, 0.25, 0.45), "Lay the pages on the heater", [body])
	_place_it.enabled = false
	_place_it.used.connect(_place_pages)
	# scorch round the window and the bed already; more as it burns
	for e in [[Vector3(0.2, 2.2, -4.98), Vector3(1.8, 1.0, 0.01)], [Vector3(-1.7, 0.002, -2.0), Vector3(1.4, 0.004, 0.9)],
			[Vector3(-2.59, 1.6, -3.4), Vector3(0.01, 1.6, 1.6)]]:
		MemoryKit.box(self, e[0], e[1], char_, false, false)
	# the fire itself: flames by the stage they appear at
	var flames := [
		[Vector3(0.95, 0.75, -4.85), Vector2(0.35, 0.6), 0], [Vector3(-1.9, 0.62, -4.1), Vector2(0.25, 0.4), 0],
		[Vector3(0.95, 1.4, -4.85), Vector2(0.5, 1.0), 1], [Vector3(-0.55, 1.0, -4.85), Vector2(0.45, 0.9), 1],
		[Vector3(-1.4, 0.75, -3.6), Vector2(0.5, 0.7), 1], [Vector3(1.4, 0.95, -2.6), Vector2(0.4, 0.7), 2],
		[Vector3(-0.55, 1.9, -4.85), Vector2(0.6, 1.2), 2], [Vector3(2.2, 1.6, -4.2), Vector2(0.6, 1.3), 2],
		[Vector3(-2.0, 0.9, -2.8), Vector2(0.6, 0.9), 2], [Vector3(0.2, 2.4, -4.85), Vector2(1.2, 0.8), 3],
		[Vector3(-1.7, 1.2, -3.4), Vector2(1.0, 1.4), 3], [Vector3(2.2, 2.3, -4.0), Vector2(0.8, 1.0), 3],
		[Vector3(1.0, 0.5, -3.6), Vector2(0.7, 0.9), 3], [Vector3(-2.3, 1.6, -1.2), Vector2(0.6, 1.4), 3],
	]
	for f in flames:
		_flames.append([_flame(f[0], f[1]), f[2], f[1]])
	for l in [[Vector3(0.3, 1.2, -4.2), 0, 0.9], [Vector3(-1.5, 1.0, -3.2), 1, 1.3], [Vector3(1.6, 1.3, -3.0), 2, 1.6],
			[Vector3(0.0, 2.0, -2.5), 3, 2.6]]:
		var ol := MemoryKit.omni(self, l[0], Color(1.0, 0.5, 0.2), 0.0, 6.5, l[1] <= 1)
		_fire_lights.append([ol, l[1], l[2]])
	# smoke: a sheet under the ceiling that thickens and sinks
	_smoke = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.4, 4.8)
	pm.flip_faces = true
	_smoke.mesh = pm
	_smoke.position = Vector3(0, 2.6, -2.6)
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = _make_smoke_shader()
	_smoke_mat.set_shader_parameter("density", 0.15)
	_smoke.material_override = _smoke_mat
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)


func _flame(at: Vector3, size: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	mi.mesh = q
	mi.position = at - Vector3(0, size.y * 0.15, 0)
	var m := ShaderMaterial.new()
	m.shader = _flame_shader
	m.set_shader_parameter("seed", _rng.randf() * 100.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.01
	mi.visible = false
	add_child(mi)
	return mi


# ---------------------------------------------------------------- the reconstruction

func _use_heater(_by: Node) -> void:
	_heater_it.enabled = false
	play_sound("lighter_strike", _heater_glow.global_position)
	play_sound("enc_fire_ignite", _heater_glow.global_position, {"gain_db": -10.0, "delay": 0.4})
	_heater_glow.create_tween().tween_property(_heater_glow, "light_energy", 0.8, 1.5)
	thought("It catches straight away. Like it was waiting.", 3.0)
	_record("heater")


func _take_pages(_by: Node) -> void:
	_table_it.enabled = false
	_table_pages.visible = false
	carrying_pages = true
	play_sound("tmp_pickup_paper", _table_pages.global_position)
	thought("Typed pages. Somebody's draft - crossed out, written over. Like mine.", 4.0)
	_place_it.enabled = true


func _place_pages(_by: Node) -> void:
	if not carrying_pages:
		return
	carrying_pages = false
	_place_it.enabled = false
	_heater_pages.visible = true
	play_sound("tmp_pickup_paper", _heater_pages.global_position)
	_record("pages")


func _use_door(_by: Node) -> void:
	if _door_open:
		_close_door()
		_record("door")
	else:
		_open_door()


func _close_door() -> void:
	_door_open = false
	_door_it.prompt = "Open the door"
	play_sound("door_close", _door.global_position + Vector3(0.5, 1.0, 0))
	_door.create_tween().tween_property(_door, "rotation:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)


func _open_door() -> void:
	_door_open = true
	_door_it.prompt = "Close the door"
	play_sound("door_open", _door.global_position + Vector3(0.5, 1.0, 0))
	_door.create_tween().tween_property(_door, "rotation:y", deg_to_rad(-100.0), 1.0).set_trans(Tween.TRANS_SINE)


func _record(step: String) -> void:
	if solved or _done.has(step):
		return
	_done.append(step)
	stage = mini(_done.size(), 3)
	_apply_stage()
	if _done.size() < STEPS.size():
		return
	if str(_done) == str(STEPS):
		_burn()
	else:
		_refuse()


## How far the fire has got: flames, light, smoke, sound.
func _apply_stage() -> void:
	for f in _flames:
		var mi: MeshInstance3D = f[0]
		if f[1] <= stage and not mi.visible:
			mi.visible = true
			var tw := mi.create_tween()
			tw.tween_property(mi, "scale", Vector3.ONE, _rng.randf_range(1.5, 3.5)).set_trans(Tween.TRANS_SINE)
		elif f[1] > stage and mi.visible:
			mi.visible = false
			mi.scale = Vector3.ONE * 0.01
	for l in _fire_lights:
		var ol: OmniLight3D = l[0]
		ol.set_meta("base", float(l[2]) if l[1] <= stage else 0.0)
	_smoke_mat.set_shader_parameter("density", [0.18, 0.32, 0.5, 0.72][stage])
	_smoke.create_tween().tween_property(_smoke, "position:y", [2.6, 2.45, 2.25, 2.0][stage], 3.0)
	if _crackle:
		_crackle.fade_to(AudioDirector.level("enc_fire_crackle")[0] - 10.0 + stage * 4.0, 2.0)
	if stage >= 2 and _roars.is_empty():
		for at in [Vector3(0.2, 1.5, -4.6), Vector3(-1.7, 1.0, -3.4)]:
			var e := loop_sound("enc_fire_roar", at, {"fade_in": 3.0, "gain_db": -8.0})
			if e:
				_roars.append(e)
	_scream_t = minf(_scream_t, [30.0, 14.0, 9.0, 6.0][stage])


func _physics_process(delta: float) -> void:
	if is_finished():
		return
	# flickering firelight
	_flicker_t += delta
	for l in _fire_lights:
		var ol: OmniLight3D = l[0]
		var base: float = ol.get_meta("base", 0.0)
		var target := base * (0.72 + 0.28 * sin(_flicker_t * 9.0 + l[1] * 2.1) * sin(_flicker_t * 4.3 + l[1]) + _rng.randf_range(-0.08, 0.08))
		ol.light_energy = lerpf(ol.light_energy, maxf(target, 0.0), minf(delta * 6.0, 1.0))
	# under the blanket, now and then
	if stage >= 1 and not solved:
		_scream_t -= delta
		if _scream_t <= 0.0:
			_scream_t = _rng.randf_range(9.0, 18.0) / float(stage)
			play_sound("enc_scream_muffled", _figure_point, {"gain_db": -6.0 + stage * 2.0})


func _burn() -> void:
	solved = true
	_door_it.enabled = false
	var p := player()
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	# the room takes it: roar, screaming into the wool, light through every gap
	play_sound("enc_fire_ignite", Vector3(0, 1.4, -2.6), {"gain_db": 4.0})
	for at in [Vector3(1.5, 1.2, -3.0), Vector3(0.0, 2.0, -1.0), Vector3(-1.5, 1.4, -4.0)]:
		var e := loop_sound("enc_fire_roar", at, {"fade_in": 1.5, "gain_db": 2.0})
		if e:
			_roars.append(e)
	for t in [0.6, 2.4, 4.6]:
		play_sound("enc_scream_muffled", _figure_point, {"delay": t, "gain_db": 4.0})
	for l in _fire_lights:
		(l[0] as OmniLight3D).set_meta("base", float(l[2]) * 2.2)
	var glow := MemoryKit.omni(self, Vector3(0, 1.0, 0.4), Color(1.0, 0.45, 0.15), 0.0, 5.0, false)
	glow.create_tween().tween_property(glow, "light_energy", 2.0, 2.0)
	if p:
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_2d(AudioDirector.resolve("claire_breathing_heavy"), {"gain_db": -2.0})
	await get_tree().create_timer(7.0).timeout
	if not is_inside_tree():
		return
	# then it is over
	for e in _roars:
		var ad := AudioDirector.of(get_tree())
		if ad and is_instance_valid(e):
			ad.release(e, 4.0)
	_roars.clear()
	glow.create_tween().tween_property(glow, "light_energy", 0.0, 4.0)
	for f in _flames:
		var mi: MeshInstance3D = f[0]
		mi.create_tween().tween_property(mi, "scale", Vector3.ONE * 0.01, _rng.randf_range(2.0, 4.0))
	for l in _fire_lights:
		(l[0] as OmniLight3D).set_meta("base", 0.0)
	_heater_glow.create_tween().tween_property(_heater_glow, "light_energy", 0.12, 4.0)
	_smoke_mat.set_shader_parameter("density", 0.4)
	if _crackle:
		_crackle.fade_to(-30.0, 5.0)
	await get_tree().create_timer(4.5).timeout
	if not is_inside_tree():
		return
	_heater_pages.visible = false
	_open_door()
	_exit.set_intensity(1.0)
	thought("Ash. Just ash. And whoever that is, still under the blanket.", 4.5)
	await get_tree().create_timer(5.0).timeout
	if is_inside_tree():
		thought("I only did what the report said. That's all I did.", 3.5)


func _refuse() -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return
	play_sound("enc_fire_roar", Vector3(0, 1.4, -2.6), {"gain_db": -2.0})
	play_sound("enc_scream_muffled", _figure_point, {"gain_db": 2.0})
	for l in _fire_lights:
		var ol: OmniLight3D = l[0]
		ol.light_energy = 3.0
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree():
		return
	thought("No. That isn't how it happened.", 3.0)
	# everything as it was: heater out, pages back by the typewriter, door ajar
	_done.clear()
	stage = 0
	_heater_glow.light_energy = 0.0
	_heater_it.enabled = true
	_heater_pages.visible = false
	_place_it.enabled = false
	carrying_pages = false
	_table_pages.visible = true
	_table_it.enabled = true
	_door_open = true   # (ajar, as it was: the next use closes it)
	_door.rotation.y = deg_to_rad(-35.0)
	_door_it.prompt = "Close the door"
	for e in _roars:
		var ad := AudioDirector.of(get_tree())
		if ad and is_instance_valid(e):
			ad.release(e, 2.0)
	_roars.clear()
	_apply_stage()


# ---------------------------------------------------------------- the core's hooks

func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		solved = true
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", ["the_fire_report"])})
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Fire stage 1", "Fire stage 2", "Fire stage 3", "Burn (correct order)", "Wrong order (refuse)"])


func dev_trigger(phase_name: String) -> void:
	match phase_name:
		"Fire stage 1", "Fire stage 2", "Fire stage 3":
			stage = int(phase_name.right(1))
			_apply_stage()
		"Burn (correct order)":
			_done.assign(["heater", "pages"])
			_heater_pages.visible = true
			_record("door")
		"Wrong order (refuse)":
			_done.assign(["door", "heater"])
			_record("pages")


# ---------------------------------------------------------------- shaders

static func _make_flame_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; } return v; }
void vertex() {
	// billboard round the vertical axis
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 uv = UV;
	float t = TIME * 1.6 + seed;
	float h = 1.0 - uv.y;
	vec2 q = vec2(uv.x * 3.0, uv.y * 2.0 + t);
	float n = fbm(q + vec2(seed, 0.0));
	float w = 0.5 - abs(uv.x - 0.5 + (n - 0.5) * 0.35 * h);
	float shape = smoothstep(0.0, 0.35, w) * (1.0 - smoothstep(0.35, 1.0, h + (n - 0.5) * 0.5));
	shape *= smoothstep(0.0, 0.08, h);
	float core = smoothstep(0.25, 0.9, shape);
	vec3 c = mix(vec3(0.9, 0.18, 0.02), vec3(1.0, 0.62, 0.18), core);
	c = mix(c, vec3(1.0, 0.92, 0.7), smoothstep(0.75, 1.0, core) * (1.0 - h));
	ALBEDO = c * 2.2 * shape;
	ALPHA = shape;
}
"""
	return s


static func _make_smoke_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float density = 0.2;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.0; a *= 0.5; } return v; }
void fragment() {
	vec2 p = UV * 4.0 + vec2(TIME * 0.05, TIME * 0.03);
	float m = fbm(p + fbm(p * 1.7 - TIME * 0.04));
	ALBEDO = vec3(0.09, 0.085, 0.08);
	ALPHA = clamp(density * (0.55 + m), 0.0, 0.95);
}
"""
	return s
