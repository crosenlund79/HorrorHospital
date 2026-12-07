class_name RedCandle
extends Node3D
## Operation 011 (C003): a red pillar candle, burnt down a little: a cupped top with a
## melt pool, a few drips down the side, a black curled wick. Lit, a small teardrop flame
## (the lighter's flame shader at candle scale) flickers and leans in drafts, and a warm
## point light just above the wick lights the room with soft shadows; its brightness
## follows the flame, with the odd gutter. The wax glows a little near the flame.
## In the light_sources group, so the darkness reminder and sanity count it as light.

const FLAME_SHADER := preload("res://src/player/lighter_flame.gdshader")
const LIGHT_ENERGY := 0.55
const GROUP := &"red_candles"

@export var height := 0.13
@export var radius := 0.026
@export var lit_on_ready := false
## How far its light is useful to Claire (for the darkness reminder).
var light_reach := 3.2
var lit := false
var flame_level := 0.0
var draft := 0.25

var _flame: MeshInstance3D
var _flame_mat: ShaderMaterial
var _light: OmniLight3D
var _wax_light: OmniLight3D
## The wax is on its own render layer, which candle flames do not light: a flame a few
## centimetres above it would otherwise burn the wax out to pink. Room lights, the lighter
## and the wax's own faint glow still show it.
const WAX_LAYER := 1 << 16
var _wax_mat: StandardMaterial3D
var _noise := FastNoiseLite.new()
var _t := 0.0
var _gutter := 0.0
var _rng := RandomNumberGenerator.new()
var _loop: SpatialEmitter


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"light_sources")
	_rng.randomize()
	_noise.seed = _rng.randi()
	_noise.frequency = 0.9
	_t = _rng.randf() * 100.0
	_build()
	if lit_on_ready:
		light_up(false)


func is_lit() -> bool:
	return lit and flame_level > 0.3


func _build() -> void:
	_wax_mat = StandardMaterial3D.new()
	_wax_mat.albedo_color = Color(0.36, 0.012, 0.02)
	_wax_mat.roughness = 0.38
	_wax_mat.metallic_specular = 0.35
	_wax_mat.subsurf_scatter_enabled = true
	_wax_mat.subsurf_scatter_strength = 0.75
	_wax_mat.subsurf_scatter_skin_mode = false
	_wax_mat.emission_enabled = true
	_wax_mat.emission = Color(1.0, 0.18, 0.06)
	_wax_mat.emission_energy_multiplier = 0.0
	var body := MeshInstance3D.new()
	body.name = "Wax"
	body.mesh = _lathe()
	body.material_override = _wax_mat
	body.layers = WAX_LAYER
	add_child(body)
	# drips: thin capsules down the side, a few pooled at the foot
	for i in _rng.randi_range(3, 5):
		var d := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = _rng.randf_range(0.0035, 0.006)
		cap.height = _rng.randf_range(0.025, height * 0.55)
		cap.radial_segments = 8
		cap.rings = 2
		d.mesh = cap
		d.material_override = _wax_mat
		d.layers = WAX_LAYER
		var a := _rng.randf() * TAU
		d.position = Vector3(cos(a) * radius * 0.97, height - 0.012 - cap.height * 0.5, sin(a) * radius * 0.97)
		d.rotation = Vector3(0, -a, _rng.randf_range(-0.05, 0.05))
		add_child(d)
	var foot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 1.25
	cyl.bottom_radius = radius * 1.4
	cyl.height = 0.004
	cyl.radial_segments = 20
	foot.mesh = cyl
	foot.material_override = _wax_mat
	foot.layers = WAX_LAYER
	foot.position.y = 0.002
	add_child(foot)
	# wick
	var wick := MeshInstance3D.new()
	var w := CylinderMesh.new()
	w.top_radius = 0.0011
	w.bottom_radius = 0.0013
	w.height = 0.014
	w.radial_segments = 6
	wick.mesh = w
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.03, 0.025, 0.02)
	wm.roughness = 0.9
	wick.material_override = wm
	wick.position = Vector3(0.0, height - 0.006 + 0.007, 0.0)
	wick.rotation.z = 0.12
	add_child(wick)
	# flame
	_flame = MeshInstance3D.new()
	_flame.name = "Flame"
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 0.042)
	q.center_offset = Vector3(0, 0.017, 0)
	_flame.mesh = q
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = FLAME_SHADER
	_flame_mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	_flame_mat.set_shader_parameter("intensity", 0.0)
	_flame.material_override = _flame_mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.position = Vector3(0.0, height + 0.004, 0.0)
	_flame.visible = false
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = Color(1.0, 0.58, 0.27)
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	_light.omni_attenuation = 1.5
	_light.shadow_enabled = true
	_light.light_size = 0.015
	_light.light_cull_mask = 0xFFFFF & ~WAX_LAYER
	_light.shadow_opacity = 0.8
	_light.shadow_bias = 0.04
	_light.position = Vector3(0.0, height + 0.035, 0.0)
	_light.visible = false
	add_child(_light)
	# the wax's own light: a faint, shadowless glow from the flame, on the wax only,
	# brightest at the rim of the cup and falling off down the sides
	_wax_light = OmniLight3D.new()
	_wax_light.name = "WaxLight"
	_wax_light.light_color = Color(1.0, 0.5, 0.25)
	_wax_light.light_energy = 0.0
	_wax_light.omni_range = 0.3
	_wax_light.omni_attenuation = 2.2
	_wax_light.light_cull_mask = WAX_LAYER
	_wax_light.position = Vector3(0.0, height + 0.03, 0.0)
	_wax_light.visible = false
	add_child(_wax_light)


## The wax body as a lathe: straight sides, a rounded shoulder and a shallow cup on top.
func _lathe() -> ArrayMesh:
	var prof: Array[Vector2] = []   # (radius, y), bottom centre to top centre
	var r := radius
	var h := height
	prof.append(Vector2(0.0, 0.0))
	prof.append(Vector2(r, 0.0))
	prof.append(Vector2(r, h - 0.012))
	prof.append(Vector2(r * 0.985, h - 0.004))
	prof.append(Vector2(r * 0.93, h))
	prof.append(Vector2(r * 0.82, h - 0.004))
	prof.append(Vector2(r * 0.5, h - 0.008))
	prof.append(Vector2(0.0, h - 0.009))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for i in range(prof.size() - 1):
		var a := prof[i]
		var b := prof[i + 1]
		for s in segs:
			var t0 := TAU * s / segs
			var t1 := TAU * (s + 1) / segs
			# slightly uneven rim, as burnt wax is
			var j0 := 1.0 + 0.03 * sin(t0 * 3.0 + 1.3) if i >= 3 else 1.0
			var j1 := 1.0 + 0.03 * sin(t1 * 3.0 + 1.3) if i >= 3 else 1.0
			var p00 := Vector3(cos(t0) * a.x * j0, a.y, sin(t0) * a.x * j0)
			var p01 := Vector3(cos(t1) * a.x * j1, a.y, sin(t1) * a.x * j1)
			var p10 := Vector3(cos(t0) * b.x * j0, b.y, sin(t0) * b.x * j0)
			var p11 := Vector3(cos(t1) * b.x * j1, b.y, sin(t1) * b.x * j1)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p10)
			st.add_vertex(p00)
			st.add_vertex(p01)
			st.add_vertex(p11)
	st.generate_normals()
	return st.commit()


## Lights the candle: with [param animate] the wick catches over a moment (soft whoomph).
func light_up(animate := true) -> void:
	if lit:
		return
	lit = true
	_flame.visible = true
	_light.visible = true
	_wax_light.visible = true
	if animate:
		flame_level = 0.05
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_at("cnd_ignite", to_global(Vector3(0, height + 0.02, 0)))
	else:
		flame_level = 1.0
	_start_loop()


## Puts it out at once (a gust); [param quiet] skips the sound.
func snuff(quiet := false) -> void:
	if not lit:
		return
	lit = false
	if not quiet:
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_at("cnd_flames_out", to_global(Vector3(0, height + 0.02, 0)))
	var ad2 := AudioDirector.of(get_tree())
	if ad2 and _loop:
		ad2.release(_loop, 0.2)
	_loop = null


func _start_loop() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad and _loop == null and is_inside_tree():
		_loop = ad.loop_at("lighter_flame_loop", to_global(Vector3(0, height + 0.02, 0)),
			{"fade_in": 1.0, "volume_db": -52.0})


func _exit_tree() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad and _loop:
		ad.release(_loop, 0.2)
	_loop = null


func _process(delta: float) -> void:
	_t += delta
	var target := 1.0 if lit else 0.0
	flame_level = move_toward(flame_level, target, delta * (0.9 if lit else 12.0))
	if not lit and flame_level <= 0.0:
		_flame.visible = false
		_light.visible = false
		_wax_light.visible = false
		_wax_mat.emission_energy_multiplier = 0.0
		return
	# the odd gutter: the flame shrinks and recovers over half a second
	if _gutter <= 0.0 and _rng.randf() < delta * 0.06:
		_gutter = 1.0
	_gutter = maxf(_gutter - delta * 1.8, 0.0)
	var dip := sin(_gutter * PI) * 0.35
	var flick := 1.0 + _noise.get_noise_1d(_t * 2.2) * 0.1 + _noise.get_noise_1d(_t * 9.0) * 0.05 - dip \
		- draft * absf(_noise.get_noise_1d(_t * 4.0 + 30.0)) * 0.25
	var k := flame_level * clampf(flick, 0.45, 1.15)
	_flame_mat.set_shader_parameter("intensity", k)
	var lean := Vector2(_noise.get_noise_1d(_t * 0.6 + 70.0), _noise.get_noise_1d(_t * 0.6 + 140.0)) * (0.0012 + draft * 0.004)
	_flame_mat.set_shader_parameter("lean", lean)
	_light.light_energy = LIGHT_ENERGY * k
	_wax_light.light_energy = 0.022 * k
	_light.position = Vector3(lean.x * 3.0, height + 0.035, lean.y * 3.0)
	_wax_mat.emission_energy_multiplier = 0.1 * k
