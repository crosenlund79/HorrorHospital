class_name CabinRoom
extends Node3D
## The woodland cabin of the End of Prologue (Operation 003): one log-walled room at night.
## A writing desk (typewriter, whiskey glass, finished pages, oil lamp), and across the
## room a rain-streaked window onto a moonlit lake. Built in code from CC0 assets
## (Poly Haven) and the Blender props of tools/blender/build_cabin_props.py.
## Coordinates: the writer sits at the east side of the desk, facing west (-X), where
## the window is.

const SIZE := Vector3(4.4, 2.45, 3.8)
const WALL_T := 0.22
## Window in the west wall: centre z, sill and head heights, width.
const WINDOW := {"z": -0.35, "sill": 0.92, "head": 2.0, "width": 0.84}
const DESK_POS := Vector3(0.3, 0.0, 0.0)

const GLASS_SHADER := preload("res://src/environment/rain_glass.gdshader")
const DESK := preload("res://assets/models/wooden_table_02/wooden_table_02.gltf")
const LAMP := preload("res://assets/models/vintage_oil_lamp/vintage_oil_lamp.gltf")
const TYPEWRITER := preload("res://assets/models/cabin/typewriter.glb")
const GLASS := preload("res://assets/models/cabin/whiskey_glass.glb")
const STACK := preload("res://assets/models/cabin/manuscript.glb")
const SKY := preload("res://assets/graphics/template_cabin_sky.hdr")

var desk_top := 0.78
var typewriter: Node3D
var typebar: Node3D
var carriage: Node3D
var paper: Node3D
var glass: Node3D
var ice: Array[Node3D] = []
var lamp_light: OmniLight3D
var window_centre := Vector3.ZERO
var panes: Array[MeshInstance3D] = []

var _t := 0.0
var _lamp_base := 0.0


func _ready() -> void:
	_environment()
	_shell()
	_window()
	_furniture()
	_lights()


func _process(delta: float) -> void:
	_t += delta
	if lamp_light:
		# a small, steady oil flame: only a slight breathing and the odd waver
		var f := 1.0 + 0.035 * sin(_t * 7.3) + 0.025 * sin(_t * 12.9 + 1.0) + 0.02 * sin(_t * 2.1)
		lamp_light.light_energy = _lamp_base * f


# ---------------------------------------------------------------- building

func _resolver_tex(logical: String) -> Texture2D:
	return AssetResolver.shared().get_texture(logical)


func _material(prefix: String, uv_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _resolver_tex(prefix + "_albedo")
	m.normal_enabled = true
	m.normal_texture = _resolver_tex(prefix + "_normal")
	m.orm_texture = _resolver_tex(prefix + "_orm")
	m.ao_enabled = true
	m.ao_texture = m.orm_texture
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = m.orm_texture
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 0.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _box(name: String, centre: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = centre
	add_child(mi)
	return mi


func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = SKY
	pano.energy_multiplier = 0.07
	sky.sky_material = pano
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	# the moon on the lake behind the window: turn the panorama so it faces the window
	e.sky_rotation = Vector3(0, deg_to_rad(205.0), 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.05
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 0.6
	e.ssao_intensity = 1.6
	e.ssil_enabled = true
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.04
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.75, 0.75, 0.8)
	e.volumetric_fog_length = 12.0
	we.environment = e
	add_child(we)


func _shell() -> void:
	var wall := _material("cabin_wall", 0.42)
	var floor_m := _material("cabin_floor", 0.5)
	var h := SIZE * 0.5
	_box("Floor", Vector3(0, -0.05, 0), Vector3(SIZE.x + 0.6, 0.1, SIZE.z + 0.6), floor_m)
	var ceiling := floor_m.duplicate() as StandardMaterial3D
	ceiling.albedo_color = Color(0.62, 0.58, 0.54)
	_box("Ceiling", Vector3(0, SIZE.y + 0.05, 0), Vector3(SIZE.x + 0.6, 0.1, SIZE.z + 0.6), ceiling)
	# ceiling beams
	for i in 4:
		var x := -h.x + 0.55 + i * (SIZE.x - 1.1) / 3.0
		_box("Beam%d" % i, Vector3(x, SIZE.y - 0.1, 0), Vector3(0.18, 0.2, SIZE.z), wall)
	_box("WallEast", Vector3(h.x + WALL_T * 0.5, h.y, 0), Vector3(WALL_T, SIZE.y, SIZE.z + WALL_T * 2), wall)
	_box("WallNorth", Vector3(0, h.y, -h.z - WALL_T * 0.5), Vector3(SIZE.x, SIZE.y, WALL_T), wall)
	_box("WallSouth", Vector3(0, h.y, h.z + WALL_T * 0.5), Vector3(SIZE.x, SIZE.y, WALL_T), wall)
	# west wall around the window opening
	var wz: float = WINDOW["z"]
	var ww: float = WINDOW["width"]
	var x := -h.x - WALL_T * 0.5
	var z0 := wz - ww * 0.5
	var z1 := wz + ww * 0.5
	_box("WallWestA", Vector3(x, h.y, (-h.z - WALL_T + z0) * 0.5), Vector3(WALL_T, SIZE.y, z0 + h.z + WALL_T), wall)
	_box("WallWestB", Vector3(x, h.y, (z1 + h.z + WALL_T) * 0.5), Vector3(WALL_T, SIZE.y, h.z + WALL_T - z1), wall)
	_box("WallWestSill", Vector3(x, WINDOW["sill"] * 0.5, wz), Vector3(WALL_T, WINDOW["sill"], ww), wall)
	_box("WallWestHead", Vector3(x, (WINDOW["head"] + SIZE.y) * 0.5, wz), Vector3(WALL_T, SIZE.y - WINDOW["head"], ww), wall)


func _window() -> void:
	var h := SIZE * 0.5
	var wz: float = WINDOW["z"]
	var ww: float = WINDOW["width"]
	var sill: float = WINDOW["sill"]
	var head: float = WINDOW["head"]
	var x := -h.x - WALL_T * 0.55
	window_centre = Vector3(x, (sill + head) * 0.5, wz)
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.32, 0.26, 0.2)
	frame.roughness = 0.75
	var t := 0.045
	_box("FrameTop", Vector3(x, head - t * 0.5, wz), Vector3(0.07, t, ww), frame)
	_box("FrameBottom", Vector3(x, sill + t * 0.5, wz), Vector3(0.07, t, ww), frame)
	_box("FrameLeft", Vector3(x, (sill + head) * 0.5, wz - ww * 0.5 + t * 0.5), Vector3(0.07, head - sill, t), frame)
	_box("FrameRight", Vector3(x, (sill + head) * 0.5, wz + ww * 0.5 - t * 0.5), Vector3(0.07, head - sill, t), frame)
	_box("Mullion", Vector3(x, (sill + head) * 0.5, wz), Vector3(0.05, head - sill, 0.022), frame)
	_box("Transom", Vector3(x, sill + (head - sill) * 0.55, wz), Vector3(0.05, 0.022, ww), frame)
	# inner sill board
	var board := frame.duplicate() as StandardMaterial3D
	board.albedo_color = Color(0.36, 0.29, 0.22)
	_box("SillBoard", Vector3(x + 0.12, sill - 0.015, wz), Vector3(0.26, 0.03, ww + 0.12), board)
	# glass panes (rain on the outside)
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	var cols := [wz - ww * 0.25, wz + ww * 0.25]
	var split := sill + (head - sill) * 0.55
	var rows := [[sill + t, split - 0.011], [split + 0.011, head - t]]
	var i := 0
	for c in cols:
		for r in rows:
			var mi := MeshInstance3D.new()
			mi.name = "glass__%d" % i
			var q := QuadMesh.new()
			var size := Vector2(ww * 0.5 - t - 0.011, r[1] - r[0])
			q.size = size
			mi.mesh = q
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			# the quad faces +Z; turn it to face into the room (+X)
			mi.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x - 0.01, (r[0] + r[1]) * 0.5, c))
			mi.set_instance_shader_parameter("seed", 5.3 * float(i + 1))
			mi.set_instance_shader_parameter("pane_size_m", size)
			panes.append(mi)
			i += 1


func _furniture() -> void:
	var desk := DESK.instantiate() as Node3D
	desk.name = "Desk"
	add_child(desk)
	desk.position = DESK_POS
	desk.rotation.y = PI * 0.5
	var box := _bounds(desk)
	desk_top = box.end.y
	var top := Vector3(DESK_POS.x, desk_top, DESK_POS.z)
	# collision for the desk top (cinematic only; nothing walks here)
	typewriter = TYPEWRITER.instantiate() as Node3D
	typewriter.name = "Typewriter"
	add_child(typewriter)
	typewriter.position = top + Vector3(-0.19, 0, 0.0)
	typewriter.rotation.y = PI * 0.5 + deg_to_rad(4.0)
	typebar = typewriter.find_child("Typebar", true, false) as Node3D
	carriage = typewriter.find_child("Carriage", true, false) as Node3D
	paper = typewriter.find_child("Paper", true, false) as Node3D
	_props_materials(typewriter)
	glass = GLASS.instantiate() as Node3D
	glass.name = "WhiskeyGlass"
	add_child(glass)
	glass.position = top + Vector3(-0.06, 0, -0.27)
	for n in ["Ice0", "Ice1"]:
		var c := glass.find_child(n, true, false) as Node3D
		if c:
			ice.append(c)
	_props_materials(glass)
	var stack := STACK.instantiate() as Node3D
	stack.name = "Manuscript"
	add_child(stack)
	stack.position = top + Vector3(0.0, 0, 0.4)
	stack.rotation.y = PI * 0.5 - deg_to_rad(11.0)
	_props_materials(stack)
	var lamp := LAMP.instantiate() as Node3D
	lamp.name = "OilLamp"
	add_child(lamp)
	lamp.position = top + Vector3(-0.24, 0, 0.44)
	lamp.scale = Vector3.ONE * 0.72
	var lb := _bounds(lamp)
	lamp_light = OmniLight3D.new()
	lamp_light.name = "LampFlame"
	lamp_light.light_color = Color(1.0, 0.62, 0.3)
	lamp_light.omni_range = 5.0
	lamp_light.omni_attenuation = 1.4
	lamp_light.shadow_enabled = true
	lamp_light.light_size = 0.02
	_lamp_base = 0.42
	add_child(lamp_light)
	lamp_light.global_position = Vector3(lamp.global_position.x, lb.position.y + lb.size.y * 0.45, lamp.global_position.z)


func _lights() -> void:
	# moonlight through the window: cold, soft, low
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 0.95)
	moon.light_energy = 0.1
	moon.shadow_enabled = true
	moon.light_angular_distance = 1.2
	add_child(moon)
	moon.global_transform = Transform3D(Basis.looking_at(Vector3(1.0, -0.42, 0.18).normalized()), Vector3.ZERO)
	# cold fill from the window itself (the sky and the lake)
	var fill := OmniLight3D.new()
	fill.name = "WindowFill"
	fill.light_color = Color(0.55, 0.62, 0.85)
	fill.light_energy = 0.05
	fill.omni_range = 3.5
	fill.shadow_enabled = true
	add_child(fill)
	fill.global_position = window_centre + Vector3(0.35, 0, 0)


func _props_materials(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			var name := String(src.resource_name) if src else ""
			var mat := _prop_material(name)
			if mat:
				m.set_surface_override_material(s, mat)


func _prop_material(name: String) -> Material:
	var m := StandardMaterial3D.new()
	match name:
		"tw_paint":
			var sm := ShaderMaterial.new()
			sm.shader = preload("res://src/cabin/worn_paint.gdshader")
			return sm
		"tw_chrome":
			m.albedo_color = Color(0.62, 0.62, 0.6)
			m.metallic = 1.0
			m.roughness = 0.32
		"tw_rubber":
			m.albedo_color = Color(0.035, 0.035, 0.035)
			m.roughness = 0.72
		"tw_key":
			m.albedo_color = Color(0.03, 0.03, 0.03)
			m.roughness = 0.35
		"tw_keytop":
			m.albedo_color = Color(0.72, 0.68, 0.58)
			m.roughness = 0.4
		"tw_dark":
			m.albedo_color = Color(0.05, 0.05, 0.05)
			m.metallic = 0.6
			m.roughness = 0.5
		"manuscript":
			m.albedo_texture = _resolver_tex("manuscript")
			m.roughness = 0.9
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"paper":
			m.albedo_texture = _resolver_tex("paper")
			m.roughness = 0.92
		"glass":
			m.albedo_color = Color(0.9, 0.93, 0.92, 0.14)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.04
			m.metallic_specular = 0.9
			m.rim_enabled = true
			m.rim = 0.3
			m.render_priority = 3
		"whiskey":
			m.albedo_color = Color(0.62, 0.3, 0.07, 0.8)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			# lamp light caught in the liquid
			m.emission_enabled = true
			m.emission = Color(0.45, 0.18, 0.03)
			m.emission_energy_multiplier = 0.12
			m.metallic_specular = 0.7
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.06
			m.render_priority = 1
		"ice":
			m.albedo_color = Color(0.86, 0.9, 0.92, 0.45)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.18
			m.rim_enabled = true
			m.rim = 0.4
			m.render_priority = 2
		_:
			return null
	return m


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a: AABB = m.global_transform * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out
