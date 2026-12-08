class_name LakeScene
extends Node3D
## The main menu's live 3D view (Operation 004): from the near shore at night, across a
## dark lake to the writer's cabin, its windows lit, under a moon low in a clouded sky.
## Behind the forest a distant, imposing hospital rises above the treetops, dark and half
## lost in the haze. Gentle rain on the water, mist drifting over it, reeds and trees
## moving in the wind. Built in code from the cabin's CC0 textures and procedural meshes;
## nothing here is interactive. Operation 013: New Game flies the camera across the lake
## into the cabin's lit window ([method fly_into_cabin]).

signal flight_finished

const SKY := preload("res://assets/graphics/template_cabin_sky.hdr")
const WATER_SHADER := preload("res://src/menu/lake_water.gdshader")
const SWAY_SHADER := preload("res://src/menu/wind_sway.gdshader")

## Camera on the near bank, looking out over the lake.
const CAMERA_POS := Vector3(0.0, 1.95, 9.0)
const CAMERA_LOOK := Vector3(-1.5, 4.2, -60.0)
const CABIN_POS := Vector3(5.0, 0.0, -36.0)
const HOSPITAL_POS := Vector3(-24.0, 0.0, -185.0)
const SHORE_FAR := -30.0
const SHORE_NEAR := 3.5
## Direction towards the moon (from the scene), low over the far shore.
const MOON_DIR := Vector3(0.42, 0.36, -0.83)

var camera: Camera3D
## The camera's parent: it carries the slow drift; the found-footage pipeline moves the
## camera itself relative to it.
var mount: Node3D
var cabin_lights: Array[OmniLight3D] = []
var _mist: Array[FogVolume] = []
var _t := 0.0
var _cam_base := Transform3D()
var _rng := RandomNumberGenerator.new()
var _fly_t := -1.0
var _fly := {}
## Seconds of flight still to go (0 when not flying).
var flight_left := 0.0


func _ready() -> void:
	_rng.seed = 4004
	_environment()
	_terrain()
	_water()
	_cabin()
	_forest()
	_hospital()
	_reeds()
	_mist_banks()
	_rain()
	_moon()
	mount = Node3D.new()
	mount.name = "Mount"
	add_child(mount)
	mount.look_at_from_position(CAMERA_POS, CAMERA_LOOK)
	_cam_base = mount.transform
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 52.0
	camera.near = 0.05
	camera.far = 900.0
	mount.add_child(camera)
	camera.current = true


func _process(delta: float) -> void:
	_t += delta
	if _fly_t >= 0.0:
		_fly_step(delta)
	else:
		_drift()
	# mist banks drift across the water and wrap round
	for i in _mist.size():
		var m := _mist[i]
		m.position.x += delta * (0.35 + 0.12 * (i % 3))
		if m.position.x > 70.0:
			m.position.x = -70.0
	# the cabin's lamps breathe a little (oil lamps)
	for i in cabin_lights.size():
		var l := cabin_lights[i]
		l.light_energy = float(l.get_meta("base")) * (1.0 + 0.04 * sin(_t * 6.7 + i * 2.0) + 0.03 * sin(_t * 11.3 + i))


func _drift() -> void:
	# the slow drift of someone standing still on the bank
	var drift := Vector3(sin(_t * 0.11) * 0.06, sin(_t * 0.17 + 1.0) * 0.03, 0.0)
	mount.transform = _cam_base.translated_local(drift).rotated_local(Vector3.UP, sin(_t * 0.07) * 0.012)


# ---------------------------------------------------------------- the flight (Operation 013)

## Centre of the cabin's right-hand window (world) and the way it faces (out to the lake).
func cabin_window() -> Dictionary:
	var root := get_node("Cabin") as Node3D
	return {"centre": root.to_global(Vector3(1.75, 0.4 + (1.35 + 2.45) * 0.5, 5.4 * 0.5 - 0.12)),
			"normal": root.global_basis.z.normalized()}


## Flies the camera from the bank, low over the water, across the porch and up to the
## lit window until its glass fills the view ([param seconds] long; returns on arrival).
func fly_into_cabin(seconds: float) -> void:
	var w := cabin_window()
	var c: Vector3 = w["centre"]
	var n: Vector3 = w["normal"]
	var p0 := mount.global_position
	var p2 := c + n * 7.5 + Vector3(0.0, 0.12, 0.0)
	var p1 := p0.lerp(p2, 0.42)
	p1.y = 1.3
	_fly = {"p": [p0, p1, p2, c + n * 0.1], "seconds": seconds, "c": c, "n": n,
			"look0": p0 - mount.global_basis.z * 60.0}
	_fly_t = 0.0
	flight_left = seconds
	await flight_finished


func _fly_step(delta: float) -> void:
	_fly_t += delta
	var seconds: float = _fly["seconds"]
	var u := clampf(_fly_t / seconds, 0.0, 1.0)
	flight_left = seconds - _fly_t
	# a slow start from the bank, a long glide, a slow last approach
	var s := u * u * (3.0 - 2.0 * u)
	var p: Array = _fly["p"]
	var a := 1.0 - s
	var pos: Vector3 = p[0] * a * a * a + p[1] * 3.0 * a * a * s + p[2] * 3.0 * a * s * s + p[3] * s * s * s
	var c: Vector3 = _fly["c"]
	var n: Vector3 = _fly["n"]
	var look := (_fly["look0"] as Vector3).lerp(c - n * 4.0, smoothstep(0.05, 0.62, s))
	# breathing in the glide: the faintest rise and fall, none at the ends
	pos.y += sin(_t * 0.9) * 0.05 * sin(PI * u)
	mount.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
	if u >= 1.0:
		_fly_t = -1.0
		flight_left = 0.0
		flight_finished.emit()


# ---------------------------------------------------------------- environment

func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = SKY
	pano.energy_multiplier = 0.09
	sky.sky_material = pano
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.sky_rotation = Vector3(0, deg_to_rad(120.0), 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.35
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	e.ssr_enabled = true
	e.ssr_max_steps = 96
	e.ssr_fade_in = 0.05
	e.ssr_fade_out = 1.5
	e.ssr_depth_tolerance = 0.6
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 0.9
	# distance haze (the hospital half lost in it) and low volumetric mist
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = Color(0.105, 0.12, 0.15)
	e.fog_light_energy = 1.0
	e.fog_density = 0.0072
	e.fog_sky_affect = 0.25
	e.fog_aerial_perspective = 0.35
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.004
	e.volumetric_fog_albedo = Color(0.7, 0.74, 0.8)
	e.volumetric_fog_length = 90.0
	e.volumetric_fog_detail_spread = 1.6
	e.volumetric_fog_ambient_inject = 0.4
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.62, 0.7, 0.9)
	moon.light_energy = 0.22
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 140.0
	moon.light_volumetric_fog_energy = 1.4
	add_child(moon)
	moon.look_at_from_position(Vector3.ZERO, -MOON_DIR)


func _moon() -> void:
	# the disc itself, far away behind thin cloud (a soft halo)
	var d := MOON_DIR.normalized() * 800.0
	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(26, 26)
	disc.mesh = q
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = smoothstep(0.2, 0.17, r);
	float halo = pow(max(1.0 - r, 0.0), 3.0) * 0.18;
	ALBEDO = vec3(0.86, 0.9, 1.0) * (core * 2.2 + halo);
}
"""
	m.shader = sh
	disc.material_override = m
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = d
	add_child(disc)


# ---------------------------------------------------------------- land and water

## Ground height (m) at (x, z): the lake bed between the shores, a gentle bank on each
## side, low hills beyond rising to the hospital's hill.
static func ground_height(x: float, z: float) -> float:
	var hills := sin(x * 0.045) * 1.6 + sin(x * 0.11 + z * 0.07) * 0.8 + cos(z * 0.05 + x * 0.02) * 1.1
	if z > SHORE_NEAR:
		return lerpf(-0.8, 0.35, smoothstep(SHORE_NEAR, SHORE_NEAR + 3.0, z)) + maxf(z - 12.0, 0.0) * 0.08
	if z > SHORE_FAR:
		var t := minf(smoothstep(SHORE_NEAR, SHORE_NEAR - 5.0, z), smoothstep(SHORE_FAR, SHORE_FAR + 5.0, z))
		return lerpf(-0.4, -2.2, t)
	var inland := -SHORE_FAR + z
	var bank := lerpf(-0.6, 0.45, smoothstep(0.0, -4.0, inland))
	var rise := maxf(-z - 95.0, 0.0) * 0.17
	return bank + maxf(-inland - 6.0, 0.0) / 30.0 * (1.0 + hills * 0.6) + rise


func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -220.0
	var x1 := 220.0
	var z0 := -280.0
	var z1 := 40.0
	var step := 2.5
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	for iz in nz:
		for ix in nx:
			var xa := x0 + ix * step
			var za := z0 + iz * step
			var pts := [Vector3(xa, 0, za), Vector3(xa + step, 0, za), Vector3(xa, 0, za + step), Vector3(xa + step, 0, za + step)]
			for k in 4:
				var p: Vector3 = pts[k]
				p.y = ground_height(p.x, p.z)
				pts[k] = p
			for idx in [0, 1, 2, 1, 3, 2]:
				var p: Vector3 = pts[idx]
				st.set_uv(Vector2(p.x, p.z) * 0.25)
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = AssetResolver.shared().get_texture("cabin_floor_albedo")
	m.albedo_color = Color(0.17, 0.17, 0.15)
	m.roughness = 0.95
	m.uv1_scale = Vector3(0.6, 0.6, 1)
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	add_child(body)


func _water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Lake"
	var p := PlaneMesh.new()
	p.size = Vector2(440, 60)
	p.subdivide_width = 8
	p.subdivide_depth = 8
	mi.mesh = p
	mi.position = Vector3(0, 0.0, (SHORE_FAR + SHORE_NEAR) * 0.5 - 2.0)
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter("ripples", _noise_normal(0.09, 256))
	m.set_shader_parameter("rain_pocks", _noise_normal(0.55, 256))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _noise_normal(freq: float, size: int) -> NoiseTexture2D:
	var n := NoiseTexture2D.new()
	n.width = size
	n.height = size
	n.seamless = true
	n.as_normal_map = true
	n.bump_strength = 4.0
	var fn := FastNoiseLite.new()
	fn.frequency = freq
	fn.fractal_octaves = 3
	n.noise = fn
	return n


# ---------------------------------------------------------------- the cabin

func _cabin() -> void:
	var root := Node3D.new()
	root.name = "Cabin"
	add_child(root)
	var gy := ground_height(CABIN_POS.x, CABIN_POS.z)
	root.position = Vector3(CABIN_POS.x, gy, CABIN_POS.z)
	root.rotation.y = deg_to_rad(-8.0)
	var logs := _wood("cabin_wall", 0.42, Color(0.55, 0.5, 0.46))
	var planks := _wood("cabin_floor", 0.5, Color(0.36, 0.34, 0.32))
	var roof_m := _wood("cabin_floor", 0.35, Color(0.16, 0.16, 0.17))
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.2, 0.2, 0.21)
	stone.roughness = 0.95
	var w := 7.2
	var d := 5.4
	var h := 2.9
	# stone footing, log walls (the front with two windows and a door)
	_part(root, Vector3(0, 0.15, 0), Vector3(w + 0.3, 0.5, d + 0.3), stone)
	_part(root, Vector3(0, 0.4 + h * 0.5, -d * 0.5 + 0.12), Vector3(w, h, 0.24), logs)
	_part(root, Vector3(-w * 0.5 + 0.12, 0.4 + h * 0.5, 0), Vector3(0.24, h, d), logs)
	_part(root, Vector3(w * 0.5 - 0.12, 0.4 + h * 0.5, 0), Vector3(0.24, h, d), logs)
	var fz := d * 0.5 - 0.12
	# front wall in pieces around two windows (x -2.0 and +1.6) and the door (x -0.2)
	var sill := 1.35
	var head := 2.45
	var wins := [-2.1, 1.75]
	var ww := 1.0
	_part(root, Vector3(0, 0.4 + sill * 0.5, fz), Vector3(w, sill, 0.24), logs, [Vector2(-0.2, 0.9)])
	_part(root, Vector3(0, 0.4 + (head + h) * 0.5, fz), Vector3(w, h - head, 0.24), logs)
	var xs := [-w * 0.5, wins[0] - ww * 0.5, wins[0] + ww * 0.5, -0.65, 0.25, wins[1] - ww * 0.5, wins[1] + ww * 0.5, w * 0.5]
	for i in [0, 2, 4, 6]:
		var a: float = xs[i]
		var b: float = xs[i + 1]
		_part(root, Vector3((a + b) * 0.5, 0.4 + (sill + head) * 0.5, fz), Vector3(b - a, head - sill, 0.24), logs)
	# the door (dark planks) and its frame
	_part(root, Vector3(-0.2, 0.4 + 1.05, fz + 0.02), Vector3(0.9, 2.1, 0.08), planks)
	# lit windows: warm glass, cross bars, a light spilling out
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.1, 0.06, 0.03)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.6, 0.27)
	glow.emission_energy_multiplier = 2.6
	for x in wins:
		_part(root, Vector3(x, 0.4 + (sill + head) * 0.5, fz - 0.02), Vector3(ww, head - sill, 0.04), glow)
		_part(root, Vector3(x, 0.4 + (sill + head) * 0.5, fz + 0.03), Vector3(0.05, head - sill, 0.05), planks)
		_part(root, Vector3(x, 0.4 + (sill + head) * 0.5, fz + 0.03), Vector3(ww, 0.05, 0.05), planks)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.32)
		l.omni_range = 7.0
		l.omni_attenuation = 1.6
		l.set_meta("base", 1.1)
		l.light_energy = 1.1
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 2.0
		l.position = Vector3(x, 0.4 + 1.9, fz + 0.6)
		root.add_child(l)
		cabin_lights.append(l)
	# gable roof with an overhang, porch and chimney
	var pitch := deg_to_rad(34.0)
	var half := d * 0.5 + 0.6
	var slope := half / cos(pitch)
	for s in [-1.0, 1.0]:
		var r := _part(root, Vector3(0, 0.4 + h + tan(pitch) * half * 0.5, s * half * 0.5), Vector3(w + 0.9, 0.16, slope), roof_m)
		r.rotation.x = -s * pitch
	var gable_h := tan(pitch) * d * 0.5
	for s in [-1.0, 1.0]:
		var g := _part(root, Vector3(s * (w * 0.5 - 0.12), 0.4 + h + gable_h * 0.5, 0), Vector3(0.22, gable_h, d * 0.6), logs)
		g.scale = Vector3(1, 1, 1)
	_part(root, Vector3(-w * 0.5 + 1.0, 0.4 + h + gable_h + 0.3, -0.6), Vector3(0.7, 2.2, 0.7), stone)
	_part(root, Vector3(0, 0.42, d * 0.5 + 1.0), Vector3(w, 0.12, 2.0), planks)
	for x in [-w * 0.5 + 0.2, -1.2, 1.0, w * 0.5 - 0.2]:
		_part(root, Vector3(x, 0.4 + 1.2, d * 0.5 + 1.9), Vector3(0.16, 2.4, 0.16), planks)
	var porch_roof := _part(root, Vector3(0, 0.4 + 2.55, d * 0.5 + 1.0), Vector3(w + 0.3, 0.12, 2.3), roof_m)
	porch_roof.rotation.x = deg_to_rad(9.0)
	# a lantern on the porch and a small jetty out into the lake
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.58, 0.28)
	lantern.omni_range = 9.0
	lantern.omni_attenuation = 1.4
	lantern.light_energy = 1.6
	lantern.set_meta("base", 1.6)
	lantern.shadow_enabled = true
	lantern.light_volumetric_fog_energy = 3.0
	lantern.position = Vector3(0.75, 0.4 + 2.15, d * 0.5 + 1.75)
	root.add_child(lantern)
	cabin_lights.append(lantern)
	_part(root, lantern.position + Vector3(0, -0.05, 0), Vector3(0.12, 0.18, 0.12), glow)
	var jetty := Node3D.new()
	jetty.position = Vector3(2.6, 0, d * 0.5 + 2.2)
	root.add_child(jetty)
	for i in 6:
		_part(jetty, Vector3(0, 0.25, i * 1.0 + 0.5), Vector3(1.4, 0.08, 0.92), planks)
	for i in 4:
		for sx in [-0.62, 0.62]:
			_part(jetty, Vector3(sx, -0.4, i * 1.8 + 0.4), Vector3(0.12, 1.4, 0.12), planks)


func _wood(prefix: String, uv: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var r := AssetResolver.shared()
	m.albedo_texture = r.get_texture(prefix + "_albedo")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = r.get_texture(prefix + "_normal")
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv
	return m


func _part(parent: Node3D, centre: Vector3, size: Vector3, mat: Material, _holes := []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = centre
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- forest

## A conifer: a trunk and ragged tiers of foliage, about 1 m tall (scaled per tree).
static func conifer_mesh(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.1, 0.08, 0.06)
	var green := Color(0.045, 0.06, 0.045)
	_cone(st, 0.0, 0.35, 0.03, 0.02, 6, trunk, rng, 0.0)
	var tiers := 7
	for i in tiers:
		var t := float(i) / tiers
		var y0 := 0.12 + t * 0.78
		var y1 := y0 + 0.24
		var r := lerpf(0.3, 0.06, t) * rng.randf_range(0.85, 1.15)
		_cone(st, y0, y1, r, 0.0, 11, green, rng, 0.35)
	st.generate_normals()
	return st.commit()


static func _cone(st: SurfaceTool, y0: float, y1: float, r0: float, r1: float, segs: int, c: Color,
		rng: RandomNumberGenerator, ragged: float) -> void:
	var ring: Array[Vector3] = []
	for k in segs:
		var a := TAU * k / segs + rng.randf() * 0.2
		var r := r0 * (1.0 + rng.randf_range(-ragged, ragged * 0.5))
		ring.append(Vector3(cos(a) * r, y0 - rng.randf() * ragged * 0.08, sin(a) * r))
	var top := Vector3(rng.randf_range(-0.01, 0.01), y1, rng.randf_range(-0.01, 0.01))
	st.set_color(c)
	for k in segs:
		var a := ring[k]
		var b := ring[(k + 1) % segs]
		if r1 <= 0.0:
			st.add_vertex(a)
			st.add_vertex(top)
			st.add_vertex(b)
		else:
			var a2 := Vector3(a.x * r1 / r0, y1, a.z * r1 / r0)
			var b2 := Vector3(b.x * r1 / r0, y1, b.z * r1 / r0)
			for v in [a, a2, b, b, a2, b2]:
				st.add_vertex(v)
		# underside, so tiers read from below
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(Vector3(0, y0 + 0.02, 0))


func _forest() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SWAY_SHADER
	mat.set_shader_parameter("sway", 0.012)
	var kinds := 3
	var buckets: Array = []
	for k in kinds:
		buckets.append([])
	var placed := 0
	var tries := 0
	while placed < 1100 and tries < 20000:
		tries += 1
		var x := _rng.randf_range(-200.0, 200.0)
		var z := _rng.randf_range(-175.0, SHORE_FAR - 3.0)
		# the clearing round the cabin, open towards the lake
		var c := Vector2(x - CABIN_POS.x, z - CABIN_POS.z)
		if c.length() < 9.0 or (absf(c.x) < 7.0 and c.y > 0.0):
			continue
		# thin towards the shore, so the bank shows
		if z > SHORE_FAR - 8.0 and _rng.randf() < 0.55:
			continue
		var y := ground_height(x, z)
		var hgt := _rng.randf_range(11.0, 21.0) * (0.8 if z > -60.0 else 1.0)
		var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(hgt * _rng.randf_range(0.8, 1.05), hgt, hgt)), Vector3(x, y - 0.2, z))
		buckets[_rng.randi() % kinds].append(t)
		placed += 1
	# a few big trees on our own bank, framing the view
	for p in [Vector3(-15, 0, 12), Vector3(-19, 0, 6), Vector3(16, 0, 10), Vector3(21, 0, 15), Vector3(-26, 0, 16)]:
		var y := ground_height(p.x, p.z)
		var hgt := _rng.randf_range(17.0, 23.0)
		buckets[_rng.randi() % kinds].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(hgt * 0.9, hgt, hgt * 0.9)), Vector3(p.x, y - 0.2, p.z)))
	for k in kinds:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = conifer_mesh(100 + k)
		var list: Array = buckets[k]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Forest%d" % k
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)


# ---------------------------------------------------------------- the hospital

func _hospital() -> void:
	var root := Node3D.new()
	root.name = "Hospital"
	var gy := ground_height(HOSPITAL_POS.x, HOSPITAL_POS.z)
	root.position = Vector3(HOSPITAL_POS.x, gy, HOSPITAL_POS.z)
	root.rotation.y = deg_to_rad(12.0)
	add_child(root)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.036, 0.04)
	m.roughness = 0.95
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.025, 0.025, 0.03)
	roof.roughness = 0.9
	# a long main block with end wings, a central tower and chimney stacks
	_part(root, Vector3(0, 13, 0), Vector3(96, 26, 20), m)
	for s in [-1.0, 1.0]:
		_part(root, Vector3(s * 52, 15, 8), Vector3(16, 30, 38), m)
		var r := _part(root, Vector3(s * 52, 32.5, 8), Vector3(17, 5, 39), roof)
		r.scale = Vector3(1, 1, 1)
		_part(root, Vector3(s * 30, 32, -4), Vector3(3, 12, 3), m)
	_part(root, Vector3(0, 27.5, 0), Vector3(97, 3, 21), roof)
	# pitched roofs over the main block, dormers and a parapet on the tower
	for s in [-1.0, 1.0]:
		var pr := _part(root, Vector3(0, 31.5, s * 4.6), Vector3(96, 0.6, 11.5), roof)
		pr.rotation.x = -s * deg_to_rad(38.0)
	for i in 8:
		_part(root, Vector3(-38 + i * 10.8, 31.0, 9.6), Vector3(2.6, 3.4, 2.6), roof)
	for s in [-1.0, 1.0]:
		_part(root, Vector3(s * 8.4, 61.5, 0), Vector3(1.4, 3.0, 18.2), m)
		_part(root, Vector3(0, 61.5, s * 8.4), Vector3(18.2, 3.0, 1.4), m)
	_part(root, Vector3(0, 30, 0), Vector3(18, 60, 18), m)
	var spire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 12.0
	cm.height = 16.0
	cm.radial_segments = 4
	spire.mesh = cm
	spire.material_override = roof
	spire.position = Vector3(0, 68, 0)
	spire.rotation.y = PI * 0.25
	root.add_child(spire)
	# rows of dead windows: faintly paler panes, barely there in the haze
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.03, 0.035, 0.04)
	pane.roughness = 0.2
	pane.metallic_specular = 0.8
	for row in 4:
		for col in 22:
			_part(root, Vector3(-44 + col * 4.2, 5 + row * 5.5, 10.05), Vector3(1.6, 2.6, 0.1), pane)
	for row in 9:
		_part(root, Vector3(0, 6 + row * 5.8, 9.05), Vector3(2.0, 3.0, 0.1), pane)


# ---------------------------------------------------------------- near shore, mist, rain

func _reeds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.12, 0.13, 0.09))
	for k in 3:
		var a := k * TAU / 3.0
		var dir := Vector3(cos(a), 0, sin(a)) * 0.006
		var lean := Vector3(sin(a) * 0.08, 0, cos(a) * 0.08)
		st.add_vertex(-dir)
		st.add_vertex(dir)
		st.add_vertex(lean + Vector3(0, 1, 0))
	st.generate_normals()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	var list: Array[Transform3D] = []
	for i in 2600:
		var x := _rng.randf_range(-22.0, 22.0)
		var z := _rng.randf_range(SHORE_NEAR - 1.5, CAMERA_POS.z - 1.6)
		if absf(x) < 1.3 and z > CAMERA_POS.z - 3.0:
			continue
		var y := ground_height(x, z)
		var h := _rng.randf_range(0.5, 1.4) * (1.3 if z < SHORE_NEAR + 1.0 else 1.0)
		list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(h, h, h)), Vector3(x, y - 0.05, z)))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Reeds"
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = SWAY_SHADER
	mat.set_shader_parameter("sway", 0.09)
	mat.set_shader_parameter("speed", 1.6)
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _mist_banks() -> void:
	var fm := FogMaterial.new()
	fm.density = 0.07
	fm.albedo = Color(0.8, 0.83, 0.88)
	fm.edge_fade = 0.9
	var n := NoiseTexture3D.new()
	n.width = 64
	n.height = 32
	n.depth = 64
	n.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.05
	n.noise = fn
	fm.density_texture = n
	for i in 9:
		var v := FogVolume.new()
		v.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		v.size = Vector3(_rng.randf_range(26.0, 44.0), _rng.randf_range(2.0, 3.6), _rng.randf_range(8.0, 14.0))
		v.material = fm
		v.position = Vector3(-70.0 + i * 16.0 + _rng.randf_range(-4, 4), 0.6, _rng.randf_range(SHORE_FAR + 4.0, -4.0))
		add_child(v)
		_mist.append(v)


func _rain() -> void:
	var p := GPUParticles3D.new()
	p.name = "Rain"
	p.amount = 5000
	p.lifetime = 1.4
	p.visibility_aabb = AABB(Vector3(-25, -20, -45), Vector3(50, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 26)
	pm.direction = Vector3(0.08, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3(0, -2, 0)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.42)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.75, 0.82, 0.16)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.disable_receive_shadows = true
	q.material = m
	p.draw_pass_1 = q
	p.position = CAMERA_POS + Vector3(0, 9, -18)
	add_child(p)
