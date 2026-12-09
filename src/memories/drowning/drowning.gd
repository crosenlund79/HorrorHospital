extends MemoryModule
## M005 "The Drowning" (R002; drowning and claustrophobia). A small concrete pump room at
## the end of a service passage. When Claire is inside, the steel door slams behind her
## and will not open again; a burst pipe starts pouring, the floor drains back up, and the
## water rises - slowly, steadily, with floating junk, ripples, refraction and the room's
## sound closing in as it climbs.
##
## The way out is down: a floor grate in the corner over a flooded culvert. It is bolted;
## the wrench is in the tool locker. Bolts out, grate up, one deep breath, and she goes
## into the dark water: a low culvert, a narrow side passage barely wider than her
## shoulders, then a long ramp climbing until her head breaks the surface in a dry chamber
## above, with the way out.
##
## Water: an authored surface (waves, refraction, murk) rising at a configurable rate, no
## fluid simulation. Under it: a muffled world, an underwater drone, bubbles, her heartbeat,
## a green murk that hides everything a few metres off. No swimming and no oxygen meter: a
## forgiving breath limit (configurable) - past it, the screen goes dark and the memory is
## failed (stress), never a death. Settings: rise_seconds, breath_seconds, items, grant,
## recovered.

const P_LO := Vector3(-2.5, 0.0, -2.5)
const P_HI := Vector3(2.5, 2.6, 2.5)
const HOLE_LO := Vector2(1.1, -2.0)   # x, z
const HOLE_HI := Vector2(2.0, -1.1)
const MAX_LEVEL := 2.6

var level := 0.05
var door_shut := false
var has_wrench := false
var bolts := 4
var grate_open := false
var underwater := false
var surfaced := false

var _rise_seconds := 220.0
var _breath_seconds := 45.0
var _rising := false
var _under_t := 0.0
var _water: MeshInstance3D
var _water_mat: ShaderMaterial
var _overlay: ColorRect
var _overlay_mat: ShaderMaterial
var _env: WorldEnvironment
var _dry_env: Environment
var _wet_env: Environment
var _door: Node3D
var _grate: Node3D
var _grate_it: MemoryInteractable
var _debris: Array = []            # [Node3D, rest y, phase]
var _pour: SpatialEmitter
var _lap_node: Node3D
var _lap: SpatialEmitter
var _breath: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _bubble_t := 2.0
var _said: Dictionary = {}
var _exit: MemoryPortal
var _failing := false
var _rng := RandomNumberGenerator.new()


func _on_begin() -> void:
	_rng.randomize()
	_rise_seconds = float(context.setting("rise_seconds", 220.0))
	_breath_seconds = float(context.setting("breath_seconds", 45.0))
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, 0, 4.4)
	add_child(entry)
	_env = MemoryKit.environment(self, Color(0.4, 0.46, 0.48), 0.14, 0.012)
	_dry_env = _env.environment
	_wet_env = _dry_env.duplicate() as Environment
	_wet_env.fog_enabled = true
	_wet_env.fog_mode = Environment.FOG_MODE_DEPTH
	_wet_env.fog_light_color = Color(0.05, 0.12, 0.11)
	_wet_env.fog_density = 1.0
	_wet_env.fog_depth_begin = 0.3
	_wet_env.fog_depth_end = 6.0
	_wet_env.fog_depth_curve = 0.8
	_wet_env.volumetric_fog_enabled = false
	_wet_env.ambient_light_color = Color(0.2, 0.45, 0.42)
	_build()
	_build_water()
	_build_overlay()
	loop_2d("amb_room_tone", -4.0, 2.0)
	loop_sound("amb_pipe_knocking", Vector3(-2.3, 2.2, 0.0), {"gain_db": -8.0})
	_lap_node = Node3D.new()
	add_child(_lap_node)
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_inside_tree():
			thought("A pump room. Rust, and standing water somewhere." if context.previous_outcome == "" else "The pump room. The wrench is in the locker. The grate. Don't wait.", 3.5))


# ---------------------------------------------------------------- building

func _build() -> void:
	var conc: Material = MemoryKit.concrete()
	# the service passage in
	var hall := MemoryKit.room(self, Vector3(-0.7, 0, 2.82), Vector3(0.7, 2.6, 5.2), {"wall": conc, "floor": "bsm_floor", "ceiling": "bsm_ceiling"},
		[{"wall": "n", "from": -0.5, "to": 0.5}])
	MemoryKit.acoustic_all(hall, "concrete")
	MemoryKit.lamp(self, Vector3(0, 2.2, 4.2), Color(0.9, 0.95, 1.0), 0.5, 4.0)
	# the pump room: walls and ceiling, and a floor with the grate hole cut out of it
	var room := Node3D.new()
	room.name = "PumpRoom"
	add_child(room)
	var t := MemoryKit.WALL_T
	MemoryKit.wall_strip(room, true, P_LO.z - t * 0.5, P_LO.x - t, P_HI.x + t, 0.0, P_HI.y, [], conc)
	MemoryKit.wall_strip(room, true, P_HI.z + t * 0.5, P_LO.x - t, P_HI.x + t, 0.0, P_HI.y, [{"from": -0.5, "to": 0.5, "head": 2.1}], conc)
	MemoryKit.wall_strip(room, false, P_LO.x - t * 0.5, P_LO.z, P_HI.z, 0.0, P_HI.y, [], conc)
	MemoryKit.wall_strip(room, false, P_HI.x + t * 0.5, P_LO.z, P_HI.z, 0.0, P_HI.y, [], conc)
	MemoryKit.box(room, Vector3(0, P_HI.y + 0.1, 0), Vector3(5.4, 0.2, 5.4), "bsm_ceiling")
	var fl := "bsm_floor"
	MemoryKit.box(room, Vector3((P_LO.x - t + HOLE_LO.x) * 0.5, -0.1, 0), Vector3(HOLE_LO.x - P_LO.x + t, 0.2, 5.0 + 2 * t), fl)
	MemoryKit.box(room, Vector3((HOLE_HI.x + P_HI.x + t) * 0.5, -0.1, 0), Vector3(P_HI.x + t - HOLE_HI.x, 0.2, 5.0 + 2 * t), fl)
	MemoryKit.box(room, Vector3((HOLE_LO.x + HOLE_HI.x) * 0.5, -0.1, (HOLE_HI.y + P_HI.z + t) * 0.5), Vector3(HOLE_HI.x - HOLE_LO.x, 0.2, P_HI.z + t - HOLE_HI.y), fl)
	MemoryKit.box(room, Vector3((HOLE_LO.x + HOLE_HI.x) * 0.5, -0.1, (P_LO.z - t + HOLE_LO.y) * 0.5), Vector3(HOLE_HI.x - HOLE_LO.x, 0.2, HOLE_LO.y - P_LO.z + t), fl)
	MemoryKit.acoustic_all(room, "concrete")
	MemoryKit.lamp(self, Vector3(0, 2.2, 0.3), Color(0.92, 0.96, 1.0), 0.8, 6.0)
	_fixtures()
	_door_leaf()
	_culvert()


func _fixtures() -> void:
	var metal := MemoryKit.mat("bsm_pipe")
	# pumps, pipes, a workbench
	MemoryKit.cylinder(self, Vector3(-1.6, 0.45, -1.5), 0.35, 0.9, MemoryKit.flat(Color(0.18, 0.26, 0.22), 0.6, 0.5))
	MemoryKit.collider(self, Vector3(-1.6, 0.45, -1.5), Vector3(0.7, 0.9, 0.7))
	MemoryKit.cylinder(self, Vector3(-1.6, 1.6, -1.5), 0.08, 1.4, metal)
	for z in [-2.3, 2.3]:
		var pipe := MemoryKit.cylinder(self, Vector3(0, 2.35, z), 0.07, 5.0, metal)
		pipe.rotation.z = PI * 0.5
	var inlet := MemoryKit.cylinder(self, Vector3(-2.2, 2.05, 0.6), 0.09, 0.6, metal)
	inlet.rotation.z = PI * 0.5
	MemoryKit.box(self, Vector3(-0.4, 0.45, -2.15), Vector3(1.4, 0.9, 0.6), "wood_raw")
	# the burst pipe's fall of water (a sheet that runs into the rising water)
	var fall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 2.1)
	fall.mesh = q
	fall.position = Vector3(-1.9, 1.0, 0.6)
	fall.rotation.y = PI * 0.5
	var fm := ShaderMaterial.new()
	fm.shader = _fall_shader()
	fall.material_override = fm
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.name = "WaterFall"
	fall.visible = false
	add_child(fall)
	# the tool locker (the wrench)
	var locker := Node3D.new()
	locker.position = Vector3(2.25, 0, 1.2)
	add_child(locker)
	MemoryKit.box(locker, Vector3(0, 0.9, 0), Vector3(0.45, 1.8, 0.6), "iron_paint")
	var ldoor := Node3D.new()
	ldoor.position = Vector3(-0.23, 0, -0.3)
	locker.add_child(ldoor)
	var leaf := MemoryKit.box(ldoor, Vector3(-0.01, 0.9, 0.3), Vector3(0.02, 1.7, 0.58), "iron_paint", false)
	var wrench := MemoryKit.box(locker, Vector3(-0.1, 1.05, 0), Vector3(0.03, 0.3, 0.05), "chrome_tarnished", false)
	var it := MemoryKit.usable(locker, Vector3(-0.35, 1.0, 0), Vector3(0.35, 0.9, 0.6), "Open the tool locker", [leaf])
	it.used.connect(func(_by):
		if it.prompt == "Open the tool locker":
			play_sound("door_open", locker.global_position + Vector3(-0.2, 1.0, 0))
			ldoor.create_tween().tween_property(ldoor, "rotation:y", deg_to_rad(-110.0), 0.6)
			it.prompt = "Take the wrench"
			it.glow_meshes = [wrench]
		else:
			it.enabled = false
			wrench.visible = false
			has_wrench = true
			play_sound("player_hand_contact", wrench.global_position)
			thought("A wrench. Heavy. Good.", 2.5)
			_grate_it.prompt = "Undo the bolts (%d)" % bolts)
	# floating junk (it rises with the water)
	var junk := [[Vector3(-0.8, 0.1, 1.0), Vector3(0.4, 0.3, 0.4), "wood_raw"], [Vector3(0.6, 0.05, -0.6), Vector3(1.2, 0.05, 0.18), "wood_raw"],
		[Vector3(-1.4, 0.05, 0.2), Vector3(0.9, 0.04, 0.12), "wood_raw"], [Vector3(1.2, 0.08, 1.8), Vector3(0.25, 0.16, 0.25), "iron_paint"],
		[Vector3(0.1, 0.04, 1.5), Vector3(0.07, 0.07, 0.24), "bulb_glass"], [Vector3(-0.4, 0.04, -0.9), Vector3(0.3, 0.02, 0.22), "paper_old"]]
	for j in junk:
		var b := MemoryKit.box(self, j[0], j[1], j[2], false)
		b.rotation.y = _rng.randf_range(-PI, PI)
		_debris.append([b, (j[0] as Vector3).y, _rng.randf() * TAU])


func _door_leaf() -> void:
	_door = Node3D.new()
	_door.position = Vector3(-0.5, 0, P_HI.z + 0.04)
	add_child(_door)
	var leaf := MemoryKit.box(_door, Vector3(0.5, 1.05, 0), Vector3(1.0, 2.1, 0.07), "iron_paint")
	MemoryKit.box(_door, Vector3(0.85, 1.0, -0.05), Vector3(0.04, 0.18, 0.04), "chrome_tarnished", false)
	_door.rotation.y = deg_to_rad(-100.0)
	_set_collide(_door, false)
	var it := MemoryKit.usable(_door, Vector3(0.5, 1.05, -0.1), Vector3(1.0, 1.5, 0.3), "Try the door", [leaf])
	it.enabled = false
	it.name = "TryDoor"
	it.used.connect(func(_by):
		play_sound("door_locked", _door.global_position + Vector3(0.6, 1.0, 0))
		play_sound("door_pound", _door.global_position + Vector3(0.6, 1.2, 0), {"delay": 0.5, "gain_db": -6.0})
		thought("It won't move. Something's holding it from the other side.", 3.0))


## Under the floor: a flooded culvert, a narrow side passage, a ramp up into a dry chamber.
func _culvert() -> void:
	var conc: Material = MemoryKit.concrete()
	var root := Node3D.new()
	root.name = "Culvert"
	add_child(root)
	# floor and ceiling of the low runs (A: south from the grate; B: east, narrow)
	MemoryKit.box(root, Vector3(4.65, -2.1, -5.05), Vector3(7.3, 0.2, 8.1), "bsm_floor")
	MemoryKit.box(root, Vector3(1.55, -0.3, -5.75), Vector3(1.1, 0.2, 6.5), "bsm_ceiling")   # A, beyond the room
	MemoryKit.box(root, Vector3(4.65, -0.1, -8.69), Vector3(7.3, 0.2, 0.83), "bsm_ceiling")  # B
	# A's walls
	MemoryKit.box(root, Vector3(1.0, -1.1, -5.05), Vector3(0.2, 1.8, 8.1), conc)
	MemoryKit.box(root, Vector3(2.1, -1.1, -4.69), Vector3(0.2, 1.8, 7.38), conc)
	# B's walls (0.62 wide) - a hanging pipe makes it tighter still
	MemoryKit.box(root, Vector3(4.2, -1.1, -9.1), Vector3(6.4, 1.8, 0.2), conc)
	MemoryKit.box(root, Vector3(5.15, -1.1, -8.28), Vector3(6.3, 1.8, 0.2), conc)
	var pipe := MemoryKit.cylinder(root, Vector3(4.6, -0.42, -8.5), 0.09, 6.0, "bsm_pipe")
	pipe.rotation.z = PI * 0.5
	# C: the ramp, its walls and its sloping ceiling
	var slope := atan2(4.8, 10.0)
	var len_ := sqrt(10.0 * 10.0 + 4.8 * 4.8)
	var rf := MemoryKit.box(root, Vector3.ZERO, Vector3(0.9, 0.2, len_ + 0.4), "bsm_floor")
	rf.position = Vector3(7.8, 0.4 - 0.1, -14.0)
	rf.rotation.x = slope
	var rc := MemoryKit.box(root, Vector3.ZERO, Vector3(0.9, 0.2, len_ + 0.4), "bsm_ceiling")
	rc.position = Vector3(7.8, 0.4 + 2.0, -14.0)
	rc.rotation.x = slope
	MemoryKit.box(root, Vector3(8.4, 1.4, -13.65), Vector3(0.2, 7.0, 10.9), conc)
	MemoryKit.box(root, Vector3(7.2, 1.4, -14.1), Vector3(0.2, 7.0, 10.2), conc)
	MemoryKit.acoustic_all(root, "concrete")
	# dim lamps along the way, and the dry chamber's light ahead
	MemoryKit.omni(self, Vector3(1.55, -0.7, -4.0), Color(0.5, 0.9, 0.8), 0.25, 3.5, false)
	MemoryKit.omni(self, Vector3(4.5, -0.6, -8.7), Color(0.5, 0.9, 0.8), 0.22, 3.5, false)
	MemoryKit.omni(self, Vector3(7.8, 0.6, -12.0), Color(0.6, 0.9, 0.85), 0.25, 4.0, false)
	var cham := MemoryKit.room(self, Vector3(6.2, 2.8, -23.0), Vector3(9.4, 5.2, -19.0), {"wall": conc, "floor": "bsm_floor", "ceiling": "bsm_ceiling"},
		[{"wall": "s", "from": 7.35, "to": 8.25, "head": 2.0}])
	MemoryKit.acoustic_all(cham, "concrete")
	MemoryKit.lamp(self, Vector3(7.8, 4.7, -21.0), Color(1.0, 0.92, 0.78), 1.0, 7.0)
	_exit = MemoryKit.portal(self, Transform3D(Basis.IDENTITY, Vector3(7.8, 2.8, -22.84)), Vector2(0.9, 2.0))
	_exit.set_intensity(0.7)
	_exit.start_hum()
	_exit.entered.connect(func():
		if not is_finished():
			pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
				"recovered": context.setting("recovered", ["the_pump_room"])}))
	# the grate over the hole
	_grate = Node3D.new()
	_grate.position = Vector3((HOLE_LO.x + HOLE_HI.x) * 0.5, 0, (HOLE_LO.y + HOLE_HI.y) * 0.5)
	add_child(_grate)
	var bars := MemoryKit.mat("iron_paint")
	for k in 6:
		MemoryKit.box(_grate, Vector3(-0.4 + k * 0.16, -0.02, 0), Vector3(0.04, 0.04, 0.9), bars, false)
	MemoryKit.box(_grate, Vector3(0, -0.02, -0.42), Vector3(0.9, 0.04, 0.05), bars, false)
	MemoryKit.box(_grate, Vector3(0, -0.02, 0.42), Vector3(0.9, 0.04, 0.05), bars, false)
	MemoryKit.collider(_grate, Vector3(0, -0.02, 0), Vector3(0.92, 0.06, 0.92))
	for c in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		var b := MemoryKit.cylinder(_grate, Vector3(c.x, 0.005, c.y), 0.022, 0.03, "brass")
		b.name = "Bolt"
	_grate_it = MemoryKit.usable(_grate, Vector3(0, 0.15, 0), Vector3(0.9, 0.4, 0.9), "Lift the grate", [])
	_grate_it.used.connect(_use_grate)


func _build_water() -> void:
	_water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14.0, 32.0)
	pm.subdivide_width = 48
	pm.subdivide_depth = 96
	_water.mesh = pm
	_water.position = Vector3(3.5, level, -9.0)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = _water_shader()
	_water.material_override = _water_mat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.name = "Water"
	add_child(_water)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = _under_shader()
	_overlay.material = _overlay_mat
	_overlay.visible = false
	layer.add_child(_overlay)


# ---------------------------------------------------------------- what happens

func _physics_process(delta: float) -> void:
	if is_finished():
		return
	var p := player()
	if p == null:
		return
	var feet := p.global_position.y
	if not door_shut and p.global_position.z < 1.5 and p.global_position.z > P_LO.z:
		_slam()
	if _rising and level < MAX_LEVEL:
		level = minf(MAX_LEVEL, level + MAX_LEVEL / _rise_seconds * delta)
	_water.position.y = level
	var t := Time.get_ticks_msec() / 1000.0
	for d in _debris:
		var n: Node3D = d[0]
		var rest: float = d[1]
		if level > rest:
			n.position.y = level + sin(t * 1.3 + d[2]) * 0.015
			n.rotation.x = sin(t * 0.9 + d[2]) * 0.06
			n.position.x += sin(t * 0.2 + d[2]) * 0.0015
	# lapping round her, wherever she is
	_lap_node.global_position = Vector3(p.global_position.x, level, p.global_position.z)
	var cam := p.get_viewport().get_camera_3d()
	var eye := cam.global_position.y if cam else feet + 1.54
	var depth := level - feet
	p.speed_scale = 1.0 if depth < 0.5 else (0.78 if depth < 1.2 else 0.7)
	if _breath and not underwater:
		fade_2d(_breath, clampf(-16.0 + depth * 9.0, -16.0, 2.0), 0.8)
	if door_shut and not underwater and not surfaced:
		_reactions(depth, eye)
	var under := eye < level - 0.02
	if under != underwater:
		_set_underwater(under, p)
	if underwater:
		_under_t += delta
		var k := clampf(_under_t / _breath_seconds, 0.0, 1.0)
		_overlay_mat.set_shader_parameter("dark", smoothstep(0.55, 1.0, k) * 0.85)
		if _heart:
			_heart.pitch_scale = lerpf(1.0, 1.45, k)
			fade_2d(_heart, lerpf(-6.0, 4.0, k), 0.5)
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble_t = _rng.randf_range(1.2, 3.5) * (1.0 - k * 0.6)
			play_sound("m5_bubbles", eye * Vector3.UP + p.global_position * Vector3(1, 0, 1) + Vector3(0, 0.1, 0), {"gain_db": -2.0 + k * 6.0})
		if k > 0.8 and not _said.has("air"):
			_said["air"] = true
			thought("Air - need air -", 2.0)
		if _under_t >= _breath_seconds and not _failing:
			_drown()


func _reactions(depth: float, eye: float) -> void:
	if depth > 0.5 and not _said.has("knees"):
		_said["knees"] = true
		thought("It's coming in faster than it's draining.", 3.0)
	if depth > 1.0 and not _said.has("waist"):
		_said["waist"] = true
		thought("Think. Think.", 2.5)
	if level > eye - 0.25 and not _said.has("chin"):
		_said["chin"] = true
		thought("Keep your head up. Keep it up.", 3.0)
		var p := player()
		if p:
			p.look_offset.y = deg_to_rad(16.0)


func _slam() -> void:
	door_shut = true
	_set_collide(_door, true)
	var tw := _door.create_tween()
	tw.tween_property(_door, "rotation:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	play_sound("door_slam", _door.global_position + Vector3(0.5, 1.0, 0), {"gain_db": 3.0, "delay": 0.3})
	for n in _door.find_children("*", "MemoryInteractable", true, false):
		(n as MemoryInteractable).enabled = true
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	thought("No - no, no -", 2.0)
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return
	# the pipe bursts; the drains push back
	play_sound("m5_valve", Vector3(-2.1, 2.05, 0.6), {"gain_db": 4.0})
	play_sound("enc_drain_gurgle", Vector3(0.3, 0.0, -0.4))
	var fall := get_node_or_null("WaterFall") as Node3D
	if fall:
		fall.visible = true
	_pour = loop_sound("m5_water_pour", Vector3(-1.9, 1.0, 0.6), {"fade_in": 1.0})
	_lap = loop_sound("m5_water_lap", _lap_node, {"fade_in": 6.0})
	_breath = loop_2d("claire_breathing", -16.0, 3.0)
	_rising = true


func _use_grate(_by: Node) -> void:
	if grate_open:
		return
	if not has_wrench:
		play_sound("player_hand_contact", _grate.global_position)
		thought("A grate. Bolted down - four rusted bolts. There's water under it. All the way down.", 4.0)
		return
	_grate_it.enabled = false
	play_sound("m5_valve", _grate.global_position + Vector3(0, 0.2, 0), {"gain_db": -2.0})
	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree():
		return
	bolts -= 1
	for b in _grate.get_children():
		if b.name.begins_with("Bolt") and (b as Node3D).visible:
			(b as Node3D).visible = false
			break
	play_sound("player_hand_contact", _grate.global_position)
	if bolts > 0:
		_grate_it.prompt = "Undo the bolts (%d)" % bolts
		_grate_it.enabled = true
		return
	grate_open = true
	_set_collide(_grate, false)
	play_sound("mq_collapse_clatter", _grate.global_position + Vector3(-0.8, 0.1, 0.4))
	var tw := _grate.create_tween()
	tw.tween_property(_grate, "position", _grate.position + Vector3(-1.0, 0.04, 0.8), 0.6)
	tw.parallel().tween_property(_grate, "rotation", Vector3(0.0, 0.5, 0.12), 0.6)
	await get_tree().create_timer(0.9).timeout
	if is_inside_tree():
		thought("Down there. Breathe in - one deep breath - and go.", 3.5)


func _set_underwater(on: bool, p: FirstPersonPlayer) -> void:
	underwater = on
	_overlay.visible = on
	_env.environment = _wet_env if on else _dry_env
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.set_perception_filter(0.85 if on else 0.0)
	if on:
		if ad:
			ad.play_2d(AudioDirector.resolve("m5_bubbles"), {"gain_db": 4.0})
		_drone = loop_2d("m5_underwater", 0.0, 0.3) if _drone == null else _drone
		fade_2d(_drone, 0.0, 0.3)
		_heart = loop_2d("m5_heartbeat", -6.0, 0.6) if _heart == null else _heart
		fade_2d(_heart, -6.0, 0.6)
		if _breath:
			fade_2d(_breath, -60.0, 0.2)
		p.look_offset.y = 0.0
	else:
		fade_2d(_drone, -60.0, 0.4)
		fade_2d(_heart, -60.0, 2.5)
		_overlay_mat.set_shader_parameter("dark", 0.0)
		if _under_t > 1.0 and ad:
			ad.play_2d(AudioDirector.resolve("claire_gasp"), {"gain_db": 4.0})
		var out_of_culvert := p.global_position.z < -12.0
		if out_of_culvert and not surfaced:
			surfaced = true
			_breath = loop_2d("claire_breathing_heavy", 0.0, 0.2)
			fade_2d(_breath, -12.0, 8.0)
			thought("Air. Air.", 2.5)
		_under_t = 0.0 if p.global_position.z < -12.0 else _under_t * 0.5


func _drown() -> void:
	_failing = true
	var p := player()
	if p:
		hold_player(true)
	var tw := create_tween()
	tw.tween_method(func(x): _overlay_mat.set_shader_parameter("dark", x), 0.85, 1.0, 1.5)
	for l in _layers:
		if is_instance_valid(l):
			l.create_tween().tween_property(l, "volume_db", -60.0, 2.0)
	await get_tree().create_timer(2.6).timeout
	if is_inside_tree():
		fail_memory({"stress_delta": float(context.setting("fail_stress", MemoryGameState.FAIL_STRESS))})


func _set_collide(n: Node, on: bool) -> void:
	for c in n.find_children("*", "StaticBody3D", true, false):
		(c as StaticBody3D).collision_layer = HospitalRoom.WORLD_LAYER if on else 0


# ---------------------------------------------------------------- the core's hooks

func cleanup() -> void:
	var p := player()
	if p:
		p.look_offset = Vector2.ZERO
	super()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", ["the_pump_room"])})
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Shut the door, start the water", "Water to the waist", "Water to the chin",
		"Give the wrench", "Open the grate", "Go under (at the grate)", "Run out of breath"])


func dev_trigger(phase_name: String) -> void:
	var p := player()
	match phase_name:
		"Shut the door, start the water":
			if not door_shut:
				if p:
					p.global_position = Vector3(0, 0, 0.8)
				_slam()
		"Water to the waist":
			if not door_shut:
				dev_trigger("Shut the door, start the water")
			level = maxf(level, 1.0)
		"Water to the chin":
			if not door_shut:
				dev_trigger("Shut the door, start the water")
			level = maxf(level, 1.45)
		"Give the wrench":
			has_wrench = true
			_grate_it.prompt = "Undo the bolts (%d)" % bolts
		"Open the grate":
			has_wrench = true
			bolts = 1
			_grate_it.enabled = true
			_use_grate(null)
		"Go under (at the grate)":
			if not door_shut:
				dev_trigger("Shut the door, start the water")
			if not grate_open:
				has_wrench = true
				bolts = 1
				_use_grate(null)
				await get_tree().create_timer(1.3).timeout
			if p:
				p.global_position = Vector3(1.55, -1.95, -2.2)
				p.set_yaw(0.0)
		"Run out of breath":
			if p and not underwater:
				level = MAX_LEVEL
			_under_t = _breath_seconds - 2.0


# ---------------------------------------------------------------- shaders

static func _water_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wpos;
float wave(vec2 p, float t) {
	return sin(p.x * 3.1 + t * 1.7) * 0.5 + sin(p.y * 2.3 - t * 1.3) * 0.5 + sin((p.x + p.y) * 5.7 + t * 2.9) * 0.25;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(wpos.xz, TIME) * 0.012;
}
void fragment() {
	float t = TIME;
	float e = 0.05;
	float h = wave(wpos.xz, t);
	float hx = wave(wpos.xz + vec2(e, 0.0), t);
	float hz = wave(wpos.xz + vec2(0.0, e), t);
	vec3 n = normalize(vec3(h - hx, e * 6.0, h - hz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	vec2 refr = SCREEN_UV + n.xz * 0.025;
	vec3 behind = textureLod(screen_tex, refr, 1.0).rgb;
	float zs = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zs, 1.0);
	float scene_d = -vp.z / vp.w;
	float thick = clamp((scene_d - (-VERTEX.z)) * 0.6, 0.0, 1.0);
	vec3 murk = vec3(0.03, 0.08, 0.075);
	vec3 c = mix(behind * vec3(0.55, 0.8, 0.75), murk, FRONT_FACING ? thick * 0.85 : 0.35);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = 0.98;
}
"""
	return s


static func _fall_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void fragment() {
	float streak = noise(vec2(UV.x * 18.0, UV.y * 3.0 + TIME * 6.0));
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	ALBEDO = vec3(0.6, 0.72, 0.72);
	ALPHA = edge * (0.25 + 0.45 * streak);
}
"""
	return s


static func _under_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float dark = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV + vec2(sin(SCREEN_UV.y * 28.0 + TIME * 2.1), cos(SCREEN_UV.x * 23.0 + TIME * 1.7)) * 0.004;
	vec3 c = textureLod(screen_tex, uv, 2.0).rgb;
	c = c * vec3(0.4, 0.8, 0.74) + vec3(0.0, 0.025, 0.03);
	float v = smoothstep(0.9, 0.2, distance(SCREEN_UV, vec2(0.5)));
	c *= mix(0.35, 1.0, v);
	c *= 1.0 - dark;
	COLOR = vec4(c, 1.0);
}
"""
	return s
