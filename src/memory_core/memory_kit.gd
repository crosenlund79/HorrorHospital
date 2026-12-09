class_name MemoryKit
extends RefCounted
## Small building kit for code-built environments (R001): the Hall of Memories and the
## demonstration memories use it to put up rooms with the hospital's own materials
## (world-scale UVs, 1 unit = 1 m, as the ward's decay shader expects), colliders, lights,
## labels, usable things and portals. Memories may use it or build their scenes by hand.

const MAT_DIR := "res://assets/materials/"
const WALL_T := 0.16

static var _mats: Dictionary = {}


## A material from assets/materials/<name>.tres (cached), or a flat colour when missing.
static func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var path := MAT_DIR + name + ".tres"
	var m: Material = load(path) if ResourceLoader.exists(path) else flat(Color(0.5, 0.5, 0.5))
	_mats[name] = m
	return m


static func flat(c: Color, rough := 0.85, metal := 0.0, emission := Color.BLACK, emission_energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


## R002: plain, dry concrete with the basement's textures in a standard material (the
## basement's own material is wet, and reads almost black in rooms without reflections).
static func concrete(tint := Color(0.8, 0.78, 0.74), rough := 0.9) -> StandardMaterial3D:
	var src := mat("bsm_wall") as ShaderMaterial
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	if src:
		m.albedo_texture = src.get_shader_parameter("albedo_tex")
		var n: Texture2D = src.get_shader_parameter("normal_tex")
		if n:
			m.normal_enabled = true
			m.normal_texture = n
		m.uv1_scale = Vector3.ONE * float(src.get_shader_parameter("uv_scale"))
	return m


## A box mesh whose UVs are world metres on every face (centre given in parent space,
## which is assumed to be near world-aligned).
static func box_mesh(center: Vector3, size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# each face: normal, u axis, v axis
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.DOWN], [Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.DOWN], [Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := n * h
		var hu := (u * h).abs().length()
		var hv := (v * h).abs().length()
		var corners := [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv]
		var tangent := Plane(u, 1.0)
		# front faces wind clockwise seen from outside (R002: the side faces were wound the
		# other way, so materials that cull back faces showed walls only from inside them)
		var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
		for idx in order:
			var p: Vector3 = corners[idx]
			var w := p + center
			st.set_normal(n)
			st.set_tangent(tangent)
			st.set_uv(Vector2(w.dot(u), w.dot(v)))
			st.add_vertex(p)
	return st.commit()


## A box (mesh + optional collider). [param material] is a name in assets/materials/ or a Material.
static func box(parent: Node3D, center: Vector3, size: Vector3, material: Variant, collide := true, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh(center, size)
	mi.position = center
	mi.material_override = material if material is Material else mat(String(material))
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		collider(mi, Vector3.ZERO, size)
	return mi


## An invisible collider (world layer).
static func collider(parent: Node3D, center: Vector3, size: Vector3, layer := HospitalRoom.WORLD_LAYER) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.position = center
	body.add_child(cs)
	parent.add_child(body)
	return body


static func cylinder(parent: Node3D, center: Vector3, radius: float, height: float, material: Variant, top_radius := -1.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = center
	mi.material_override = material if material is Material else mat(String(material))
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, center: Vector3, radius: float, material: Variant) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = center
	mi.material_override = material if material is Material else mat(String(material))
	parent.add_child(mi)
	return mi


## A room: floor, ceiling and four walls round the inner box [param lo]..[param hi]
## (lo.y = floor, hi.y = ceiling). [param openings]: Array of {wall: "n"|"s"|"e"|"w",
## from: float, to: float, head: float} along the wall's axis (x for n/s, z for e/w).
## [param mats]: {wall, floor, ceiling} material names or Materials.
static func room(parent: Node3D, lo: Vector3, hi: Vector3, mats := {}, openings: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Room"
	parent.add_child(root)
	var wall: Variant = mats.get("wall", "wall_paint")
	var t := WALL_T
	var c := (lo + hi) * 0.5
	var s := hi - lo
	box(root, Vector3(c.x, lo.y - 0.1, c.z), Vector3(s.x + 2 * t, 0.2, s.z + 2 * t), mats.get("floor", "floor_terrazzo"))
	box(root, Vector3(c.x, hi.y + 0.1, c.z), Vector3(s.x + 2 * t, 0.2, s.z + 2 * t), mats.get("ceiling", "ceiling_plaster"))
	for w in ["n", "s", "e", "w"]:
		var ops: Array = openings.filter(func(o): return o["wall"] == w)
		var along_x: bool = w == "n" or w == "s"
		var a0: float = (lo.x - t) if along_x else lo.z
		var a1: float = (hi.x + t) if along_x else hi.z
		var fixed: float
		match w:
			"n": fixed = lo.z - t * 0.5
			"s": fixed = hi.z + t * 0.5
			"w": fixed = lo.x - t * 0.5
			_: fixed = hi.x + t * 0.5
		wall_strip(root, along_x, fixed, a0, a1, lo.y, hi.y, ops, wall)
	return root


## One straight wall with openings: along x (fixed z) or along z (fixed x).
static func wall_strip(parent: Node3D, along_x: bool, fixed: float, a0: float, a1: float, y0: float, y1: float, ops: Array, material: Variant, t := WALL_T) -> void:
	ops = ops.duplicate()
	ops.sort_custom(func(p, q): return p["from"] < q["from"])
	var cursor := a0
	var pieces: Array = []
	for o in ops:
		if o["from"] > cursor:
			pieces.append([cursor, float(o["from"]), y0, y1])
		var head: float = o.get("head", 2.15)
		if head < y1:
			pieces.append([float(o["from"]), float(o["to"]), y0 + head, y1])
		var sill: float = o.get("sill", 0.0)
		if sill > 0.0:
			pieces.append([float(o["from"]), float(o["to"]), y0, y0 + sill])
		cursor = maxf(cursor, float(o["to"]))
	if cursor < a1:
		pieces.append([cursor, a1, y0, y1])
	for p in pieces:
		var len_: float = p[1] - p[0]
		var mid: float = (p[0] + p[1]) * 0.5
		var cy: float = (p[2] + p[3]) * 0.5
		var hy: float = p[3] - p[2]
		if len_ <= 0.001 or hy <= 0.001:
			continue
		if along_x:
			box(parent, Vector3(mid, cy, fixed), Vector3(len_, hy, t), material)
		else:
			box(parent, Vector3(fixed, cy, mid), Vector3(t, hy, len_), material)


static func omni(parent: Node3D, pos: Vector3, color: Color, energy: float, range_: float, shadows := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadows
	parent.add_child(l)
	return l


## A hanging enamel lamp with its bulb and light.
static func lamp(parent: Node3D, pos: Vector3, color: Color, energy: float, range_: float) -> OmniLight3D:
	cylinder(parent, pos + Vector3(0, 0.45, 0), 0.008, 0.9, flat(Color(0.08, 0.08, 0.08)))
	var shade := cylinder(parent, pos + Vector3(0, 0.06, 0), 0.2, 0.12, "enamel_white", 0.05)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sphere(parent, pos - Vector3(0, 0.02, 0), 0.04, flat(color, 0.3, 0.0, color, 4.0))
	return omni(parent, pos - Vector3(0, 0.12, 0), color, energy, range_)


static func label(parent: Node3D, text: String, pos: Vector3, yaw := 0.0, px := 0.004, color := Color(0.1, 0.09, 0.08), font_size := 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = yaw
	l.pixel_size = px
	l.font_size = font_size
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	parent.add_child(l)
	return l


## A dark interior environment like the ward's (black background, low cool ambient).
static func environment(parent: Node, ambient := Color(0.34, 0.4, 0.52), ambient_energy := 0.15, fog := 0.009) -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 3
	env.sdfgi_min_cell_size = 0.08
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_enabled = fog > 0.0
	env.volumetric_fog_density = fog
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.88)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 16.0
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	var ca := CameraAttributesPractical.new()
	ca.exposure_multiplier = 3.0
	we.camera_attributes = ca
	parent.add_child(we)
	return we


## An E-usable thing: a zone of [param size] at [param center] with [param prompt].
## [param meshes] catch the highlight. Connect to [signal MemoryInteractable.used].
static func usable(parent: Node3D, center: Vector3, size: Vector3, prompt: String, meshes: Array = []) -> MemoryInteractable:
	var it := MemoryInteractable.new()
	it.name = "Usable"
	it.position = center
	it.prompt = prompt
	parent.add_child(it)
	Interactor.make_zone(it, size, Vector3.ZERO)
	it.glow_meshes = meshes
	return it


## A portal in a dark alcove facing +Z (local) at [param xform].
static func portal(parent: Node3D, xform: Transform3D, size := Vector2(0.9, 2.1), tint := Color(0.62, 0.78, 1.0)) -> MemoryPortal:
	var p := MemoryPortal.new()
	p.name = "Portal"
	p.size = size
	p.tint = tint
	p.transform = xform
	parent.add_child(p)
	# the dark behind it
	var back := box(p, Vector3(0, size.y * 0.5, -0.12), Vector3(size.x + 0.1, size.y + 0.05, 0.04), flat(Color(0.005, 0.006, 0.01), 1.0), true, false)
	back.name = "Void"
	return p


## R002: Steam Audio geometry (occlusion, reflections) for [param mi] with the acoustic
## material [param acoustic] (assets/acoustics/<name>.tres). Registered through the central
## [SteamAudioLifecycle], so a memory may call it while building itself in its
## [method MemoryModule._on_begin] (never later: geometry is not added mid-visit).
static func acoustic(mi: MeshInstance3D, acoustic := "concrete") -> void:
	if mi == null or not ClassDB.class_exists("ResonanceGeometry"):
		return
	var path := "res://assets/acoustics/%s.tres" % acoustic
	if not ResourceLoader.exists(path):
		return
	var geo: Node3D = ClassDB.instantiate("ResonanceGeometry")
	geo.name = "Acoustic"
	geo.set("material", load(path))
	SteamAudioLifecycle.attach(mi, geo)


## R002: [method acoustic] for every box mesh under [param root] (e.g. a [method room]).
static func acoustic_all(root: Node, acoustic_name := "concrete") -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh is ArrayMesh and mi.get_node_or_null("Acoustic") == null:
			acoustic(mi, acoustic_name)


## R002: an imported model (glb / gltf scene) standing on [param pos] (its base), turned
## [param yaw]; [param height] > 0 scales it to that height. [param collide] adds a box
## collider round it. Returns the instance (null if the file is missing).
static func prop(parent: Node3D, path: String, pos: Vector3, yaw := 0.0, height := -1.0, collide := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var n := scene.instantiate() as Node3D
	parent.add_child(n)
	var box := _bounds(n, Transform3D.IDENTITY)
	var s := 1.0
	if height > 0.0 and box.size.y > 0.001:
		s = height / box.size.y
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var centre := box.get_center() * s
	n.position = pos - Basis(Vector3.UP, yaw) * Vector3(centre.x, 0.0, centre.z) - Vector3(0, box.position.y * s, 0)
	if collide:
		var size := box.size * s
		var c := Vector3(0, size.y * 0.5, 0)
		var body := collider(parent, pos + c, Vector3(size.x, size.y, size.z) if absf(sin(yaw)) < 0.7 else Vector3(size.z, size.y, size.x))
		body.name = "PropCollider"
	return n


static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.get_children():
		if c is Node3D:
			var cx := xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var b := cx * (c as MeshInstance3D).mesh.get_aabb()
				out = b if first else out.merge(b)
				first = false
			var sub := _bounds(c, cx)
			if sub.size != Vector3.ZERO:
				out = sub if first else out.merge(sub)
				first = false
	return out
