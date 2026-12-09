extends MemoryModule
## M001 "The Balancing Act" (R002; fear of heights). An enclosed, dull practice hall: two
## railed wooden platforms and a rope stretched between them a hand's width above the
## floor. Claire steps onto the rope and crosses to fetch what lies on the far platform.
##
## Balance: a lean value she corrects with small left / right inputs; walking adds wobble.
## At first it is almost impossible to fall (the rope steadies itself). About a third of
## the way across the floor opens: panels drop away, the walls and ceiling fall from the
## light, and the rope is hanging over an immense drop to a forest far below - sky, haze,
## mist layers, pillars plunging out of sight. Nothing about the rope or Claire changes. The
## hall's hush gives way to open wind; she glances down before she can stop herself; then
## the crossing goes on - rope creaks, gusts, her breathing - still forgiving.
##
## Falling (losing balance; the developer tools; or a configured scripted fall): the
## support goes, she drops, the rope recedes, the haze rushes past, the wind roars, the
## canopy comes up fast - and it cuts to black before anything is hit. A lost balance fails
## the memory (stress, no death). A scripted fall is not her failure: she is back on the
## first platform. Settings: reveal_at, scripted_fall_at (-1 off), balance (difficulty
## multiplier), item.

enum Phase { WALKING, ON_ROPE, REVEALING, FALLING, ARRIVED, DONE }

const ROPE_Y := 0.6
const ROPE_A := 5.5       # near anchor (z)
const ROPE_B := -5.5      # far anchor (z)
const ROOM_HALF_X := 3.0
const ROOM_HALF_Z := 8.0
const ROOM_H := 3.4
const FOREST_Y := -900.0
const ROPE_SPEED := 0.55
const FALL_LIMIT := 1.0

var phase: Phase = Phase.WALKING
var progress := 0.0
var lean := 0.0
var lean_vel := 0.0
var revealed := false

var _reveal_at := 0.33
var _scripted_at := -1.0
var _scripted_done := false
var _difficulty := 1.0
var _z := ROPE_A
var _t := 0.0
var _gust := 0.0
var _gust_dir := 1.0
var _next_gust := 6.0
var _creak_acc := 0.0
var _warned := false
var _hold_forward := false
var _noise := FastNoiseLite.new()

var _env: WorldEnvironment
var _room_env: Environment
var _sky_env: Environment
var _sun: DirectionalLight3D
var _panels: Array = []         # [MeshInstance3D, Transform3D]
var _shell: Array = []          # walls and ceiling: [Node3D, Transform3D]
var _lamps: Array[OmniLight3D] = []
var _rope_a: MeshInstance3D
var _rope_b: MeshInstance3D
var _object: Node3D
var _room_tone: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _black: ColorRect
var _cam_far := 80.0
var _head_rest := Vector3(0, 1.54, 0)


func _on_begin() -> void:
	_reveal_at = float(context.setting("reveal_at", 0.33))
	_scripted_at = float(context.setting("scripted_fall_at", -1.0))
	_difficulty = float(context.setting("balance", 1.0))
	_noise.seed = randi()
	_noise.frequency = 0.35
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, ROPE_Y, 7.1)
	add_child(entry)
	_env = MemoryKit.environment(self, Color(0.5, 0.47, 0.42), 0.18, 0.006)
	_room_env = _env.environment
	_build_room()
	_build_abyss()
	_build_rope()
	_build_far_platform()
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, ROPE_Y, ROOM_HALF_Z - 0.18)), Vector2(0.9, 2.0))
	out.set_intensity(0.4)
	out.entered.connect(func():
		if phase == Phase.WALKING:
			abandon())
	var layer := CanvasLayer.new()
	layer.layer = 103
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.visible = false
	layer.add_child(_black)
	_room_tone = loop_2d("amb_room_tone", -4.0, 1.5)
	var p := player()
	if p:
		var cam := p.get_viewport().get_camera_3d()
		if cam:
			_cam_far = cam.far
			cam.far = 9000.0
		_head_rest = p.head.position
	if context.previous_outcome == "fail":
		thought("The rope again. Small steps. Don't look at anything but the far side.", 4.5)
	else:
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_inside_tree() and phase == Phase.WALKING:
				thought("A rope. Barely off the floor. That's... fine.", 3.5))


# ---------------------------------------------------------------- building

func _build_room() -> void:
	var wood := MemoryKit.mat("wood_varnish")
	# floor: panels that can drop away (2 x 2 m), each with its own collider
	for ix in 3:
		for iz in 8:
			var c := Vector3(-2.0 + ix * 2.0, -0.06, -7.0 + iz * 2.0)
			var mi := MemoryKit.box(self, c, Vector3(1.98, 0.12, 1.98), "floor_ward")
			_panels.append([mi, mi.transform])
	# walls and ceiling (each a node that can fall away)
	var walls := [
		[Vector3(0, ROOM_H * 0.5, -ROOM_HALF_Z - 0.1), Vector3(ROOM_HALF_X * 2 + 0.4, ROOM_H + 0.2, 0.2)],
		[Vector3(0, ROOM_H * 0.5, ROOM_HALF_Z + 0.1), Vector3(ROOM_HALF_X * 2 + 0.4, ROOM_H + 0.2, 0.2)],
		[Vector3(-ROOM_HALF_X - 0.1, ROOM_H * 0.5, 0), Vector3(0.2, ROOM_H + 0.2, ROOM_HALF_Z * 2)],
		[Vector3(ROOM_HALF_X + 0.1, ROOM_H * 0.5, 0), Vector3(0.2, ROOM_H + 0.2, ROOM_HALF_Z * 2)],
	]
	for w in walls:
		var n := Node3D.new()
		n.position = w[0]
		add_child(n)
		MemoryKit.box(n, Vector3.ZERO, w[1], "wall_paint")
		# a dado rail and skirting: the hall's only ornament
		var dado: Vector3 = w[1]
		MemoryKit.box(n, Vector3(0, -ROOM_H * 0.5 + 1.0, 0), Vector3(dado.x + 0.02, 0.06, dado.z + 0.02), wood, false)
		_shell.append([n, n.transform])
	var ceil := Node3D.new()
	ceil.position = Vector3(0, ROOM_H + 0.1, 0)
	add_child(ceil)
	MemoryKit.box(ceil, Vector3.ZERO, Vector3(ROOM_HALF_X * 2 + 0.4, 0.2, ROOM_HALF_Z * 2 + 0.4), "ceiling_plaster")
	for z in [-4.5, 0.0, 4.5]:
		_lamps.append(MemoryKit.lamp(ceil, Vector3(0, -0.95, z), Color(1.0, 0.86, 0.66), 1.25, 7.0))
	_shell.append([ceil, ceil.transform])
	# the near platform with its railing (a gap where the rope starts)
	_platform(ROPE_A, ROOM_HALF_Z, 1.0)
	_platform(-ROOM_HALF_Z, ROPE_B, -1.0)
	# a scuffed practice mat and a bench, so the hall reads as ordinary
	MemoryKit.box(self, Vector3(-2.3, 0.82, 7.0), Vector3(0.4, 0.44, 1.6), wood)
	MemoryKit.label(self, "QUIET PLEASE", Vector3(0, 2.6, ROOM_HALF_Z - 0.01), PI, 0.004, Color(0.25, 0.23, 0.2), 64)


## A wooden platform from z0 to z1 (top at ROPE_Y) with a railing on its rope side.
func _platform(z0: float, z1: float, side: float) -> void:
	var wood := MemoryKit.mat("wood_varnish")
	var depth := z1 - z0
	var cz := (z0 + z1) * 0.5
	MemoryKit.box(self, Vector3(0, ROPE_Y * 0.5, cz), Vector3(ROOM_HALF_X * 2, ROPE_Y, depth), wood)
	# the pillar it stands on, reaching all the way down (hidden by the floor until it goes)
	# (four slender legs rather than a block: the drop shows between them, and down them)
	for lx in [-ROOM_HALF_X + 0.45, ROOM_HALF_X - 0.45]:
		for lz in [z0 + 0.4, z1 - 0.4]:
			MemoryKit.box(self, Vector3(lx, -480.0, lz), Vector3(0.42, 960.0, 0.42), "bsm_wall", false, false)
	for lz in [z0 + 0.4, z1 - 0.4]:
		for y in [-14.0, -60.0, -150.0]:
			MemoryKit.box(self, Vector3(0, y, lz), Vector3(ROOM_HALF_X * 2 - 0.9, 0.22, 0.22), "bsm_wall", false, false)
	var edge := z0 if side > 0.0 else z1
	var rail_z := edge + 0.05 * side
	for seg in [[-ROOM_HALF_X, -0.38], [0.38, ROOM_HALF_X]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		MemoryKit.box(self, Vector3((x0 + x1) * 0.5, ROPE_Y + 1.02, rail_z), Vector3(x1 - x0, 0.06, 0.06), wood, false)
		MemoryKit.collider(self, Vector3((x0 + x1) * 0.5, ROPE_Y + 0.6, rail_z), Vector3(x1 - x0, 1.2, 0.1))
		for x in [x0 + 0.05, x1 - 0.05, (x0 + x1) * 0.5]:
			MemoryKit.box(self, Vector3(x, ROPE_Y + 0.5, rail_z), Vector3(0.05, 1.0, 0.05), wood, false)
	# the stance at the rope: a small ledge so the step onto the rope is deliberate
	MemoryKit.collider(self, Vector3(0, ROPE_Y - 0.05, edge - 0.18 * side), Vector3(0.7, 0.1, 0.36))
	# rope post
	MemoryKit.box(self, Vector3(0, ROPE_Y + 0.25, edge + 0.12 * side), Vector3(0.12, 0.5, 0.12), wood, false)


func _build_rope() -> void:
	var m := MemoryKit.flat(Color(0.55, 0.47, 0.34), 0.95)
	_rope_a = MemoryKit.cylinder(self, Vector3.ZERO, 0.017, 1.0, m)
	_rope_b = MemoryKit.cylinder(self, Vector3.ZERO, 0.017, 1.0, m)
	_update_rope(Vector3(0, ROPE_Y, 0.0))


## The rope as two straight runs meeting where Claire stands (it sags a little under her).
func _update_rope(contact: Vector3) -> void:
	var a := Vector3(0, ROPE_Y, ROPE_A)
	var b := Vector3(0, ROPE_Y, ROPE_B)
	for pair in [[_rope_a, a, contact], [_rope_b, contact, b]]:
		var mi: MeshInstance3D = pair[0]
		var p0: Vector3 = pair[1]
		var p1: Vector3 = pair[2]
		var d := p1 - p0
		var l := maxf(d.length(), 0.01)
		var y := d / l
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y).normalized()
		mi.transform = Transform3D(Basis(x, y * l, z), (p0 + p1) * 0.5)


func _build_far_platform() -> void:
	_object = Node3D.new()
	_object.position = Vector3(0, ROPE_Y, -7.1)
	add_child(_object)
	MemoryKit.box(_object, Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.4), "wood_varnish")
	var pen := MemoryKit.cylinder(_object, Vector3(0, 0.915, 0), 0.007, 0.14, MemoryKit.flat(Color(0.05, 0.05, 0.06), 0.25, 0.3))
	pen.rotation = Vector3(0, 0.4, PI * 0.5)
	var nib := MemoryKit.cylinder(_object, Vector3(0.075, 0.915, -0.03), 0.004, 0.025, "brass", 0.0005)
	nib.rotation = Vector3(0, 0.4, -PI * 0.5)
	var glow := MemoryKit.omni(_object, Vector3(0, 1.2, 0.2), Color(1.0, 0.9, 0.7), 0.35, 1.6, false)
	glow.name = "Glow"
	var it := MemoryKit.usable(_object, Vector3(0, 0.95, 0), Vector3(0.5, 0.3, 0.4), "Take the pen", [pen, nib])
	it.used.connect(func(_by):
		if phase != Phase.ARRIVED:
			return
		it.enabled = false
		phase = Phase.DONE
		play_sound("mem_chime", _object.global_position + Vector3(0, 1, 0))
		pen.visible = false
		nib.visible = false
		thought("A fountain pen. Warm, as if someone just put it down.", 3.5)
		await get_tree().create_timer(3.2).timeout
		if is_inside_tree():
			pass_memory({"items": context.setting("items", ["fountain_pen"]),
				"grant_access": context.setting("grant", []), "recovered": context.setting("recovered", [])}))


## The drop: sky, a forest a kilometre down, haze and mist layers, distant ridges.
func _build_abyss() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.3, 0.46)
	sky_mat.sky_horizon_color = Color(0.78, 0.66, 0.56)
	sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.64)
	sky_mat.ground_bottom_color = Color(0.1, 0.13, 0.12)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	_sky_env = _room_env.duplicate() as Environment
	_sky_env.background_mode = Environment.BG_SKY
	_sky_env.sky = sky
	_sky_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_sky_env.ambient_light_energy = 0.6
	_sky_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_sky_env.sdfgi_enabled = false
	_sky_env.ssil_enabled = false
	_sky_env.volumetric_fog_enabled = false
	_sky_env.fog_enabled = true
	_sky_env.fog_mode = Environment.FOG_MODE_DEPTH
	_sky_env.fog_light_color = Color(0.62, 0.62, 0.66)
	_sky_env.fog_density = 1.0
	_sky_env.fog_depth_begin = 80.0
	_sky_env.fog_depth_end = 9000.0
	_sky_env.fog_depth_curve = 1.15
	_sky_env.fog_sky_affect = 0.0
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-14.0, 205.0, 0.0)
	_sun.light_color = Color(1.0, 0.8, 0.62)
	_sun.light_energy = 0.0
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_sun.visible = false
	add_child(_sun)
	# the forest floor: a canopy shader on a wide plane, and tree clusters near the pillars
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60000, 60000)
	pm.subdivide_depth = 0
	ground.mesh = pm
	ground.position = Vector3(0, FOREST_Y, 0)
	var gs := ShaderMaterial.new()
	gs.shader = _canopy_shader()
	ground.material_override = gs
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var trees := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 7
	cone.rings = 1
	mm.mesh = cone
	mm.instance_count = 4200
	var rng := RandomNumberGenerator.new()
	rng.seed = 1711
	for i in mm.instance_count:
		var r := sqrt(rng.randf()) * 900.0
		var a := rng.randf() * TAU
		var h := rng.randf_range(16.0, 32.0)
		var w := h * rng.randf_range(0.22, 0.32)
		var pos := Vector3(cos(a) * r, FOREST_Y + h * 0.5 - 2.0, sin(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, h, w)).rotated(Vector3.UP, rng.randf() * TAU), pos))
		var g := rng.randf_range(0.6, 1.0)
		mm.set_instance_color(i, Color(0.06 * g, 0.12 * g, 0.07 * g))
	trees.multimesh = mm
	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	tm.roughness = 1.0
	trees.material_override = tm
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trees)
	# mist layers (parallax as she moves, and as she falls through them)
	for layer in [[-180.0, 0.22, 0.012], [-430.0, 0.3, 0.008], [-700.0, 0.4, 0.005]]:
		var mist := MeshInstance3D.new()
		var mp := PlaneMesh.new()
		mp.size = Vector2(60000, 60000)
		mist.mesh = mp
		mist.position = Vector3(0, layer[0], 0)
		var ms := ShaderMaterial.new()
		ms.shader = _mist_shader()
		ms.set_shader_parameter("density", layer[1])
		ms.set_shader_parameter("drift", layer[2])
		mist.material_override = ms
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.name = "Mist"
		add_child(mist)
	# distant ridges all round: the horizon and the scale of it
	var ridge := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5200.0
	cyl.bottom_radius = 5200.0
	cyl.height = 1100.0
	cyl.radial_segments = 64
	cyl.cap_top = false
	cyl.cap_bottom = false
	ridge.mesh = cyl
	ridge.position = Vector3(0, FOREST_Y + 450.0, 0)
	var rs := ShaderMaterial.new()
	rs.shader = _ridge_shader()
	ridge.material_override = rs
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ridge)


# ---------------------------------------------------------------- per frame

func _physics_process(delta: float) -> void:
	var p := player()
	if p == null or is_finished():
		return
	_t += delta
	match phase:
		Phase.WALKING:
			# stepping out past the railing gap puts her on the rope
			if p.global_position.z < ROPE_A - 0.02 and absf(p.global_position.x) < 0.5 and p.global_position.y > ROPE_Y - 0.3:
				_mount(p)
		Phase.ON_ROPE, Phase.REVEALING:
			_balance(p, delta)
		Phase.ARRIVED, Phase.DONE:
			pass


func _mount(p: FirstPersonPlayer) -> void:
	phase = Phase.ON_ROPE
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.movement_enabled = false
	_z = clampf(p.global_position.z, ROPE_B, ROPE_A)
	lean = 0.0
	lean_vel = 0.0
	play_sound("m1_rope_strain", Vector3(0, ROPE_Y, _z))
	if not revealed:
		thought("Arms out. One foot, then the other.", 3.0)


func _balance(p: FirstPersonPlayer, delta: float) -> void:
	var fwd := 0.0
	var side := 0.0
	if phase == Phase.ON_ROPE and not _hold_forward:
		fwd = Input.get_axis("move_back", "move_forward")
		side = Input.get_axis("move_left", "move_right")
	elif phase == Phase.REVEALING:
		side = Input.get_axis("move_left", "move_right") * 0.5
	# the lean: unstable around upright, nudged by noise, walking and gusts; small
	# opposite inputs correct it. Before the reveal the rope steadies itself.
	var calm := not revealed
	var inst := (0.35 if calm else 1.15) * _difficulty
	var amp := (0.12 if calm else 0.42) * _difficulty * (1.0 + 0.7 * absf(fwd))
	var centre := 1.1 if calm else 0.0
	var wobble := _noise.get_noise_1d(_t * 9.0) * amp * 4.0
	if _gust > 0.0:
		_gust -= delta
		wobble += _gust_dir * 0.75 * _difficulty * sin(clampf(_gust / 2.2, 0.0, 1.0) * PI)
	var torque := inst * lean + wobble - centre * lean + side * 1.7
	lean_vel += torque * delta
	lean_vel *= 1.0 - minf(2.3 * delta, 0.9)
	lean += lean_vel * delta
	if calm:
		lean = clampf(lean, -0.55, 0.55)
	# walking along the rope
	var before := _z
	_z = clampf(_z - fwd * ROPE_SPEED * delta * (0.6 if fwd < 0.0 else 1.0), ROPE_B, ROPE_A)
	progress = (ROPE_A - _z) / (ROPE_A - ROPE_B)
	_creak_acc += absf(_z - before)
	if _creak_acc > 0.55:
		_creak_acc = 0.0
		play_sound("m1_rope_strain" if revealed else "mem_rope_creak", Vector3(0, ROPE_Y, _z), {"gain_db": -3.0 if not revealed else 0.0})
	# where she stands: the rope sags under her, her weight sways
	var sag := 0.035 + 0.03 * sin(progress * PI)
	var pos := Vector3(lean * 0.05, ROPE_Y - sag, _z)
	p.global_position = pos
	p.head.position = _head_rest + Vector3(lean * 0.13, -0.04 * absf(lean), 0)
	p.roll_offset = -lean * deg_to_rad(10.0)
	_update_rope(Vector3(0, ROPE_Y - sag, _z))
	if not revealed and progress >= _reveal_at and phase == Phase.ON_ROPE:
		_reveal()
	if revealed and phase == Phase.ON_ROPE:
		_next_gust -= delta
		if _next_gust <= 0.0:
			_start_gust()
		if _scripted_at >= 0.0 and not _scripted_done and progress >= _scripted_at:
			_scripted_done = true
			_fall(true)
			return
		if absf(lean) > 0.7 and not _warned:
			_warned = true
			play_sound("m1_rope_strain", Vector3(0, ROPE_Y, _z), {"gain_db": 4.0})
			thought("Steady. Steady...", 2.0)
		elif absf(lean) < 0.3:
			_warned = false
		if _breath:
			fade_2d(_breath, lerpf(-10.0, 2.0, clampf(absf(lean), 0.0, 1.0)), 0.5)
		if absf(lean) > FALL_LIMIT:
			_fall(false)
			return
	if _z <= ROPE_B + 0.001 and phase == Phase.ON_ROPE:
		_arrive(p)


func _start_gust() -> void:
	_gust = 2.2
	_gust_dir = 1.0 if randf() < 0.5 else -1.0
	_next_gust = randf_range(7.0, 15.0)
	var p := player()
	if p:
		play_sound("m1_gust", p.global_position + Vector3(_gust_dir * 6.0, 1.0, randf_range(-4, 4)), {"steam": "exterior"})


func _arrive(p: FirstPersonPlayer) -> void:
	phase = Phase.ARRIVED
	p.global_position = Vector3(0, ROPE_Y, ROPE_B - 0.35)
	p.head.position = _head_rest
	p.roll_offset = 0.0
	p.velocity = Vector3.ZERO
	p.set_physics_process(true)
	p.movement_enabled = true
	p.look_enabled = true
	_update_rope(Vector3(0, ROPE_Y, 0.0))
	if _breath:
		fade_2d(_breath, -14.0, 4.0)
	thought("Made it. Don't look back. Don't look down." if revealed else "Made it.", 3.0)


# ---------------------------------------------------------------- the reveal

func _reveal() -> void:
	revealed = true
	phase = Phase.REVEALING
	_hold_forward = true
	var p := player()
	# the floor goes: a crack, then panel after panel, nearest first
	play_sound("mem_floor_crack", Vector3(0, -0.5, _z), {"gain_db": 2.0})
	for l in _lamps:
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.3, 0.08)
		tw.tween_property(l, "light_energy", 1.25, 0.1)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	var order := _panels.duplicate()
	order.sort_custom(func(a, b): return absf((a[0] as Node3D).position.z - _z) < absf((b[0] as Node3D).position.z - _z))
	var i := 0
	for e in order:
		var mi: MeshInstance3D = e[0]
		_set_collide(mi, false)
		var d := 0.05 * i + randf() * 0.15
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "position:y", -140.0, 4.5).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mi, "rotation", Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), 4.5).set_delay(d)
		tw.chain().tween_callback(func(): mi.visible = false)
		if i % 5 == 0:
			play_sound("mem_floor_crack", mi.global_position, {"gain_db": -6.0, "delay": d})
		i += 1
	# the sky comes in
	_env.environment = _sky_env
	_env.camera_attributes.set("exposure_multiplier", 1.0)
	_sun.visible = true
	_sun.create_tween().tween_property(_sun, "light_energy", 1.3, 3.0)
	fade_2d(_room_tone, -60.0, 2.5)
	_wind = loop_2d("m1_wind_open", -2.0, 4.0)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	# walls and ceiling fall away from the light
	for e in _shell:
		var n: Node3D = e[0]
		var away: Vector3 = (n.position * Vector3(1, 0, 1)).normalized()
		if away == Vector3.ZERO:
			away = Vector3.UP
		var tw := n.create_tween().set_parallel()
		var to: Vector3 = n.position + away * 30.0 + (Vector3(0, -180.0, 0) if away != Vector3.UP else Vector3(0, 220.0, 0))
		tw.tween_property(n, "position", to, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "rotation", Vector3(away.z, 0, -away.x) * 0.6, 5.0)
		tw.chain().tween_callback(func(): n.visible = false)
		for c in n.find_children("*", "StaticBody3D", true, false):
			(c as StaticBody3D).collision_layer = 0
	for l in _lamps:
		l.create_tween().tween_property(l, "light_energy", 0.0, 2.0)
	await get_tree().create_timer(1.3).timeout
	if not is_inside_tree() or p == null:
		return
	# she looks down before she can stop herself
	p.look_enabled = false
	var from := p.get_pitch()
	var down := create_tween()
	down.tween_method(p.set_pitch, from, deg_to_rad(-68.0), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("claire_gasp"), {"gain_db": 2.0})
	await down.finished
	thought("Oh God.", 2.2)
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree():
		return
	var up := create_tween()
	up.tween_method(p.set_pitch, deg_to_rad(-68.0), deg_to_rad(-8.0), 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await up.finished
	_breath = loop_2d("claire_breathing_heavy", -6.0, 1.0)
	p.look_enabled = true
	_hold_forward = false
	_next_gust = 4.0
	if phase == Phase.REVEALING:
		phase = Phase.ON_ROPE
	thought("Don't look down. Look at the far side.", 3.0)


func _set_collide(n: Node, on: bool) -> void:
	for c in n.find_children("*", "StaticBody3D", true, false):
		(c as StaticBody3D).collision_layer = HospitalRoom.WORLD_LAYER if on else 0


# ---------------------------------------------------------------- the fall

func _fall(scripted: bool) -> void:
	if phase == Phase.FALLING or phase == Phase.DONE:
		return
	phase = Phase.FALLING
	var p := player()
	if p == null:
		return
	p.look_enabled = false
	var side := signf(lean) if absf(lean) > 0.01 else 1.0
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("claire_gasp"), {"gain_db": 4.0})
	play_sound("m1_rope_strain", Vector3(0, ROPE_Y, _z), {"gain_db": 6.0})
	_update_rope(Vector3(0, ROPE_Y, _z))
	_rush = loop_2d("m1_fall_rush", -20.0, 0.0)
	if _rush:
		fade_2d(_rush, 0.0, 3.5)
	if _breath:
		fade_2d(_breath, 3.0, 0.4)
	var pos := p.global_position
	var v := 0.0
	var t := 0.0
	var pitch0 := p.get_pitch()
	var roll0 := p.roll_offset
	var drift := Vector3(side * 0.9, 0, randf_range(-0.3, 0.3))
	while is_inside_tree() and phase == Phase.FALLING:
		var dt := get_process_delta_time()
		t += dt
		# real gravity for the first moments (the sinking), then the long way down compressed
		var g := 9.81 if t < 1.6 else 9.81 + pow(t - 1.6, 2.2) * 60.0
		v += g * dt
		pos += Vector3(0, -v * dt, 0) + drift * dt
		p.global_position = pos
		# she looks up at the rope for a moment, then the view tips slowly towards the trees
		var look := deg_to_rad(28.0) if t < 1.1 else lerpf(deg_to_rad(28.0), deg_to_rad(-62.0), clampf((t - 1.1) / 2.2, 0.0, 1.0))
		p.set_pitch(lerpf(pitch0, look, clampf(t / 0.6, 0.0, 1.0)))
		p.roll_offset = lerpf(roll0, side * deg_to_rad(-14.0), clampf(t / 1.2, 0.0, 1.0)) + sin(t * 3.1) * deg_to_rad(1.5)
		p.head.position = _head_rest
		if _rush:
			_rush.pitch_scale = clampf(0.85 + t * 0.12, 0.85, 1.35)
		if pos.y < FOREST_Y + 70.0:
			break
		await get_tree().process_frame
	if not is_inside_tree():
		return
	# black before anything is hit; silence
	_black.visible = true
	for l in _layers:
		if is_instance_valid(l):
			l.volume_db = -80.0
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	if scripted:
		_restart_after_scripted_fall()
	else:
		fail_memory({"stress_delta": float(context.setting("fall_stress", MemoryGameState.FAIL_STRESS))})


## A scripted fall is not her failure: she is back on the first platform, the hall whole.
func _restart_after_scripted_fall() -> void:
	var p := player()
	for e in _panels:
		var mi: MeshInstance3D = e[0]
		mi.transform = e[1]
		mi.visible = true
		_set_collide(mi, true)
	for e in _shell:
		var n: Node3D = e[0]
		n.transform = e[1]
		n.visible = true
		_set_collide(n, true)
	for l in _lamps:
		l.light_energy = 1.25
	_env.environment = _room_env
	_env.camera_attributes.set("exposure_multiplier", 3.0)
	_sun.visible = false
	_sun.light_energy = 0.0
	for l in [_wind, _rush, _breath]:
		if l and is_instance_valid(l):
			l.stop()
	_wind = null
	_rush = null
	_breath = null
	if _room_tone:
		_room_tone.volume_db = float(_room_tone.get_meta("target_db", -30.0))
	revealed = false
	_warned = false
	_z = ROPE_A
	lean = 0.0
	lean_vel = 0.0
	progress = 0.0
	_update_rope(Vector3(0, ROPE_Y, 0.0))
	phase = Phase.WALKING
	if p:
		p.global_position = Vector3(0, ROPE_Y, 6.8)
		p.set_yaw(0.0)
		p.set_pitch(0.0)
		p.roll_offset = 0.0
		p.head.position = _head_rest
		p.velocity = Vector3.ZERO
		p.set_physics_process(true)
		p.movement_enabled = true
		p.look_enabled = true
		p.reset_physics_interpolation()
	var tw := create_tween()
	_black.modulate.a = 1.0
	tw.tween_interval(0.6)
	tw.tween_property(_black, "modulate:a", 0.0, 2.0)
	tw.tween_callback(func():
		_black.visible = false
		_black.modulate.a = 1.0)
	thought("I'm... still here. The rope. Again.", 3.5)


# ---------------------------------------------------------------- the core's hooks

func cleanup() -> void:
	var p := player()
	if p:
		p.head.position = _head_rest
		var cam := p.get_viewport().get_camera_3d()
		if cam:
			cam.far = _cam_far
	super()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		pass_memory({"items": context.setting("items", ["fountain_pen"]), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", [])})
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Step onto the rope", "Reveal the drop", "Gust", "Scripted fall (not a failure)",
		"Lose balance (fall)", "Reach the far platform"])


func dev_trigger(phase_name: String) -> void:
	var p := player()
	if p == null:
		return
	match phase_name:
		"Step onto the rope":
			if phase == Phase.WALKING:
				p.global_position = Vector3(0, ROPE_Y, ROPE_A - 0.05)
				_mount(p)
		"Reveal the drop":
			if phase == Phase.WALKING:
				p.global_position = Vector3(0, ROPE_Y, ROPE_A - 0.05)
				_mount(p)
			if not revealed:
				_z = ROPE_A - (ROPE_A - ROPE_B) * _reveal_at
				_reveal()
		"Gust":
			if revealed:
				_start_gust()
		"Scripted fall (not a failure)":
			if phase in [Phase.ON_ROPE, Phase.REVEALING]:
				_fall(true)
		"Lose balance (fall)":
			if phase in [Phase.ON_ROPE, Phase.REVEALING]:
				lean = FALL_LIMIT + 0.1
				_fall(false)
		"Reach the far platform":
			if phase in [Phase.WALKING, Phase.ON_ROPE, Phase.REVEALING]:
				if phase == Phase.WALKING:
					_mount(p)
				_z = ROPE_B
				_hold_forward = false
				phase = Phase.ON_ROPE
				_arrive(p)


# ---------------------------------------------------------------- shaders

static func _canopy_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; } return v; }
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float crowns = fbm(p * 0.09);
	float stands = fbm(p * 0.006 + 3.1);
	float clear = smoothstep(0.62, 0.7, fbm(p * 0.0021 + 7.0));
	vec3 dark = vec3(0.025, 0.05, 0.03);
	vec3 mid = vec3(0.06, 0.1, 0.05);
	vec3 autumn = vec3(0.13, 0.1, 0.05);
	vec3 c = mix(dark, mid, crowns);
	c = mix(c, autumn, smoothstep(0.55, 0.75, stands) * 0.6);
	c = mix(c, vec3(0.12, 0.13, 0.1), clear * 0.7);
	ALBEDO = c * (0.75 + 0.5 * crowns);
	ROUGHNESS = 1.0;
}
"""
	return s


static func _mist_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float density = 0.6;
uniform float drift = 0.01;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.0045 + vec2(TIME * drift, TIME * drift * 0.4);
	float m = smoothstep(0.56, 0.92, fbm(p));
	// thin straight down (the forest shows through), a sea of cloud towards the horizon
	float far = smoothstep(300.0, 6000.0, length(wpos.xz - CAMERA_POSITION_WORLD.xz));
	m = mix(m, max(m, 0.55), far);
	float edge = 1.0;
	ALBEDO = vec3(0.74, 0.73, 0.76);
	ALPHA = m * density * edge;
}
"""
	return s


static func _ridge_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
float hash(float x) { return fract(sin(x * 91.3) * 47453.5); }
float n1(float x) { float i = floor(x); float f = fract(x); return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void fragment() {
	float a = UV.x * 64.0;
	float top = 0.25 + 0.35 * n1(a) + 0.15 * n1(a * 3.1) + 0.05 * n1(a * 9.0);
	float h = 1.0 - UV.y;
	float body = 1.0 - smoothstep(top - 0.004, top + 0.004, h);
	float far = n1(a * 0.7 + 30.0);
	vec3 c = mix(vec3(0.38, 0.39, 0.45), vec3(0.47, 0.46, 0.5), far);
	ALBEDO = c;
	ALPHA = body * 0.92;
}
"""
	return s
