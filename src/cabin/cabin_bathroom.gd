class_name CabinBathroom
extends Node3D
## Claire's own bathroom in the cabin (Operation 013): the first place of a new game. A
## small, warm, lived-in log-walled room: a clawfoot tub, a toilet, a wooden washstand with
## a mirror and a wall light, a frosted window with rain on it, towels, a rug, books.
##
## It is built in code over the hospital bathroom's exact footprint, so that its door is
## the hospital's bathroom door: Claire walks out of it straight into the hospital corridor
## with no cut. While it stands, [method conceal] hides the hospital bathroom's own fittings
## (and the colliders under them) and re-skins the door's leaf in wood; [method restore]
## puts the hospital back exactly as it was and this room goes. Nothing here is
## interactive. World coordinates (the ward's): x east, z south; the door is in the
## north wall, the window in the south wall, the washstand on the west wall.

## Inner faces of the room (inset from the hospital's walls, so that their radiator,
## pipes, conduit and skirting stay behind the logs).
const X0 := 0.12
const X1 := 3.95
const Z0 := 1.30
const Z1 := 4.45
const CEILING := 2.32
## The hospital bathroom's door opening in the corridor wall (x from, x to, head).
const DOOR := Vector3(0.6, 1.5, 2.15)
## The whole hospital bathroom (fittings fully inside it are hidden while this room stands).
const HOSPITAL_BATH := AABB(Vector3(0.05, -0.25, 1.24), Vector3(4.15, 3.45, 3.61))
## Window in the south wall: centre x, width, sill, head (inside the hospital's opening).
const WINDOW := {"x": 2.8, "width": 0.92, "sill": 1.16, "head": 2.0}
## Mirror on the west wall: centre and size (along the wall, height).
const MIRROR_CENTRE := Vector3(X0 + 0.016, 1.56, 3.0)
const MIRROR_SIZE := Vector2(0.54, 0.7)

## Where Claire sits, stands and looks (world positions; see [OpeningSequence]).
const TOILET := Vector3(1.55, 0.0, Z1)
const STAND_AT_TOILET := Vector3(1.55, 0.0, 3.56)
const STAND_AT_SINK := Vector3(0.79, 0.0, 3.0)
const BASIN_CENTRE := Vector3(0.38, 0.86, 3.0)

## Lamp colours: warm, and after she opens her eyes the faintest bit colder.
const WARM := Color(1.0, 0.69, 0.42)
const COLDER := Color(0.94, 0.72, 0.5)

const GLASS_SHADER := preload("res://src/environment/rain_glass.gdshader")
const FROST_SHADER := preload("res://src/cabin/frost.gdshader")
const BATH_PARTS := ["BathCubicle", "Floor_Mosaic", "BathFireclay", "BathChrome", "BathIron", "SillBath"]

var mirror: PlanarMirror
var lamps: Array[OmniLight3D] = []
var frost: Array[MeshInstance3D] = []
var window_centre := Vector3.ZERO

var _lamp_base := {}
var _hidden: Array[Node3D] = []
var _muted_layers := {}          # CollisionObject3D -> layer
var _stopped: Array[SpatialEmitter] = []
var _door: Door
var _leaf: Node3D
var _door_hidden: Array[Node3D] = []
var _door_angle := 0.0
var _probe: ReflectionProbe
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _flicker := 1.0


func _ready() -> void:
	_rng.seed = 1313
	_shell()
	_window()
	_washstand()
	_toilet()
	_tub()
	_furnishings()
	_lights()
	set_frost(false)


func _process(delta: float) -> void:
	# the lamps are steady electric light; only the faintest breathing of the supply
	_t += delta
	_flicker = 1.0 + 0.006 * sin(_t * 2.3) + 0.004 * sin(_t * 5.1 + 1.0)
	for l in lamps:
		l.light_energy = float(_lamp_base[l]) * _flicker


# ---------------------------------------------------------------- the hospital beneath

## Hides the hospital bathroom under this room: the fittings inside it (and their
## colliders), its mirror, bulb, decals and dripping tap, and gives its door a wooden leaf,
## closed. [param room] is the ward ([HospitalRoom]).
func conceal(room: Node3D) -> void:
	if room == null:
		return
	for n in room.find_children("*", "Node3D", true, false):
		if not (n is GeometryInstance3D or n is Decal) or not (n as Node3D).is_visible_in_tree():
			continue
		if _under(n, "Doors"):
			continue
		var a: AABB = (n as Node3D).global_transform * (n as VisualInstance3D).get_aabb()
		var named := BATH_PARTS.any(func(p): return String(n.name).ends_with("__" + p))
		# a decal reaching into the room would stain her walls and basin
		var stains := n is Decal and HOSPITAL_BATH.intersects(a)
		if named or stains or HOSPITAL_BATH.encloses(a):
			_hide(n as Node3D)
	for path in ["Mirrors/BathroomMirror", "Electric/BulbBathroom", "Props/CorridorTrash",
			"Lights/SkyGlowBath", "Lights/BathWindowDiffuse"]:
		var n := room.get_node_or_null(path) as Node3D
		if n and n.visible:
			_hide(n)
	var drip := room.get_node_or_null("Soundscape/DripBathroom") as SpatialEmitter
	if drip:
		drip.stop()
		_stopped.append(drip)
	_probe = room.get_node_or_null("Probes/Bathroom") as ReflectionProbe
	_door = room.get_node_or_null("Doors/Bath") as Door
	if _door and _door.leaf_body:
		_door_angle = _door.angle_deg
		for c in _door.leaf_body.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).visible:
				(c as MeshInstance3D).visible = false
				_door_hidden.append(c)
		_leaf = _make_leaf()
		_door.leaf_body.add_child(_leaf)
		_door.close(0.05, "")


## Puts the hospital back as it was (the door stays as it is now) and removes this room.
func restore() -> void:
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	for body in _muted_layers:
		if is_instance_valid(body):
			(body as CollisionObject3D).collision_layer = _muted_layers[body]
	_muted_layers.clear()
	for e in _stopped:
		if is_instance_valid(e):
			e.play()
	_stopped.clear()
	for n in _door_hidden:
		if is_instance_valid(n):
			n.visible = true
	_door_hidden.clear()
	if _leaf and is_instance_valid(_leaf):
		_leaf.queue_free()
	# the bathroom's reflection probe was captured with this room in it: capture again
	if _probe:
		var s := _probe.size
		_probe.size = s + Vector3(0.001, 0, 0)
		_probe.set_deferred("size", s)
	queue_free()


func door() -> Door:
	return _door


func _hide(n: Node3D) -> void:
	n.visible = false
	_hidden.append(n)
	if String(n.name).contains("Floor"):
		return     # she still walks on it (under these boards)
	for body in n.find_children("*", "CollisionObject3D", true, false):
		var co := body as CollisionObject3D
		if co.collision_layer & HospitalRoom.WORLD_LAYER:
			_muted_layers[co] = co.collision_layer
			co.collision_layer = 0


static func _under(n: Node, ancestor: String) -> bool:
	var p := n.get_parent()
	while p != null:
		if String(p.name) == ancestor:
			return true
		p = p.get_parent()
	return false


# ---------------------------------------------------------------- the changes

## The thinnest frost in the mirror's outer corners and round the window's edges.
## Never animated: it is either there or not.
func set_frost(on: bool) -> void:
	for f in frost:
		f.visible = on


## 0 = the warm lamps as they are, 1 = the faintest bit colder and dimmer.
func set_cold(amount: float) -> void:
	for l in lamps:
		l.light_color = WARM.lerp(COLDER, amount)
		_lamp_base[l] = float(l.get_meta("base")) * (1.0 - 0.05 * amount)


# ---------------------------------------------------------------- materials

func _tex(logical: String) -> Texture2D:
	return AssetResolver.shared().get_texture(logical)


func _wood(prefix: String, uv: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(prefix + "_albedo")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _tex(prefix + "_normal")
	m.orm_texture = _tex(prefix + "_orm")
	m.ao_enabled = true
	m.ao_texture = m.orm_texture
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = m.orm_texture
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _flat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _cloth(c: Color) -> StandardMaterial3D:
	var m := _flat(c, 0.95)
	m.albedo_texture = _tex("linen_albedo")
	m.normal_enabled = true
	m.normal_texture = _tex("linen_normal")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.5
	return m


var _mats := {}


func _m(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"logs": m = _wood("cabin_wall", 0.42, Color(0.78, 0.7, 0.62))
		"floor": m = _wood("cabin_floor", 0.5, Color(0.62, 0.55, 0.48))
		"ceiling": m = _wood("cabin_floor", 0.55, Color(0.86, 0.8, 0.7))
		"timber": m = _wood("cabin_floor", 0.9, Color(0.52, 0.42, 0.33))
		"painted":
			var p := _wood("cabin_floor", 0.9, Color(0.74, 0.76, 0.68))
			p.roughness_texture = null
			p.roughness = 0.62
			m = p
		"tile":
			var t := _wood("wall_tiles", 1.6, Color(0.93, 0.92, 0.86))
			m = t
		"enamel":
			var e := _flat(Color(0.93, 0.92, 0.88), 0.14)
			e.clearcoat_enabled = true
			e.clearcoat = 0.6
			e.clearcoat_roughness = 0.1
			m = e
		"tub_paint": m = _flat(Color(0.16, 0.24, 0.21), 0.45)
		"brass": m = _flat(Color(0.78, 0.6, 0.34), 0.32, 1.0)
		"chrome": m = _flat(Color(0.75, 0.75, 0.74), 0.16, 1.0)
		"iron": m = _flat(Color(0.06, 0.06, 0.06), 0.5, 0.7)
		"drain": m = _flat(Color(0.03, 0.03, 0.03), 0.5)
		"towel_cream": m = _cloth(Color(0.86, 0.82, 0.72))
		"towel_sage": m = _cloth(Color(0.5, 0.58, 0.5))
		"towel_rust": m = _cloth(Color(0.58, 0.33, 0.24))
		"rug": m = _cloth(Color(0.42, 0.2, 0.15))
		"rug2": m = _cloth(Color(0.32, 0.36, 0.42))
		"wicker": m = _wood("cabin_floor", 2.2, Color(0.72, 0.58, 0.38))
		"soap": m = _flat(Color(0.88, 0.84, 0.72), 0.5)
		"glass_cup":
			var g := _flat(Color(0.85, 0.9, 0.9, 0.25), 0.05)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.metallic_specular = 0.9
			m = g
		"bottle_amber":
			var g := _flat(Color(0.45, 0.24, 0.08, 0.75), 0.1)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m = g
		"bottle_green":
			var g := _flat(Color(0.22, 0.36, 0.26, 0.8), 0.1)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m = g
		"leaf": m = _flat(Color(0.12, 0.24, 0.1), 0.7)
		"pot": m = _flat(Color(0.55, 0.3, 0.2), 0.85)
		"paper": m = _flat(Color(0.86, 0.83, 0.75), 0.9)
		"book_a": m = _flat(Color(0.35, 0.12, 0.1), 0.8)
		"book_b": m = _flat(Color(0.12, 0.2, 0.3), 0.8)
		"book_c": m = _flat(Color(0.55, 0.46, 0.3), 0.8)
		"picture":
			var pm := _flat(Color(0.28, 0.36, 0.38), 0.9)
			pm.albedo_texture = _tex("blanket_stains")
			pm.uv1_scale = Vector3(0.6, 0.6, 1)
			m = pm
		"shade", "dome":
			# lit from within: a warm, even glow that no lamp beside it can blow out
			var g := StandardMaterial3D.new()
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.albedo_color = Color(0.95, 0.78, 0.56) if key == "shade" else Color(0.98, 0.86, 0.68)
			m = g
		_: m = _flat(Color.MAGENTA, 0.5)
	_mats[key] = m
	return m


# ---------------------------------------------------------------- building blocks

func _box(centre: Vector3, size: Vector3, mat: String, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _m(mat)
	mi.position = centre
	(parent if parent else self).add_child(mi)
	return mi


func _cyl(centre: Vector3, r: float, h: float, mat: String, r_top := -1.0, segs := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r_top < 0.0 else r_top
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	mi.mesh = c
	mi.material_override = _m(mat)
	mi.position = centre
	add_child(mi)
	return mi


func _sphere(centre: Vector3, r: float, mat: String, scale_ := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	mi.mesh = s
	mi.material_override = _m(mat)
	mi.position = centre
	mi.scale = scale_
	add_child(mi)
	return mi


## A rounded-rectangle solid swept along a profile: each profile row is
## [half-size x, half-size z, y]; rows are joined in order (outer and inner walls of a
## basin, a bowl, a tub). [param n] is the superellipse exponent (2 = ellipse).
func _swept(centre: Vector3, rows: Array, mat: String, n := 3.0, segs := 40) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for r in rows:
		var ring := PackedVector3Array()
		for k in segs:
			var t := TAU * k / segs
			var c := cos(t)
			var s := sin(t)
			var x := signf(c) * pow(absf(c), 2.0 / n) * float(r[0])
			var z := signf(s) * pow(absf(s), 2.0 / n) * float(r[1])
			ring.append(Vector3(x, float(r[2]), z))
		rings.append(ring)
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		for k in segs:
			var k1 := (k + 1) % segs
			for v in [a[k], b[k], a[k1], a[k1], b[k], b[k1]]:
				st.set_uv(Vector2(float(k) / segs, float(i) / rows.size()))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	# a turned shape is seen from both sides (inside a bowl, under a rim)
	var key := mat + "_2s"
	if not _mats.has(key):
		var m2 := _m(mat).duplicate() as BaseMaterial3D
		m2.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m2
	mi.material_override = _mats[key]
	mi.position = centre
	add_child(mi)
	return mi


# ---------------------------------------------------------------- the room

func _shell() -> void:
	var w := X1 - X0
	var d := Z1 - Z0
	var cx := (X0 + X1) * 0.5
	var cz := (Z0 + Z1) * 0.5
	# floorboards over the hospital's mosaic, ceiling boards and two beams under its plaster
	_box(Vector3(cx, -0.008, cz), Vector3(w + 0.08, 0.024, d + 0.08), "floor")
	_box(Vector3(cx, CEILING + 0.02, cz), Vector3(w + 0.08, 0.04, d + 0.08), "ceiling")
	for z in [Z0 + d * 0.33, Z0 + d * 0.7]:
		_box(Vector3(cx, CEILING - 0.07, z), Vector3(w, 0.14, 0.15), "timber")
	# log walls (west, east; south round the window; north round the door)
	var t := 0.04
	var hh := CEILING * 0.5
	_box(Vector3(X0 - t * 0.5, hh, cz), Vector3(t, CEILING, d + 0.08), "logs")
	_box(Vector3(X1 + t * 0.5, hh, cz), Vector3(t, CEILING, d + 0.08), "logs")
	var wx0: float = WINDOW["x"] - WINDOW["width"] * 0.5
	var wx1: float = WINDOW["x"] + WINDOW["width"] * 0.5
	var sill: float = WINDOW["sill"]
	var head: float = WINDOW["head"]
	var sz := Z1 + t * 0.5
	_box(Vector3((X0 + wx0) * 0.5, hh, sz), Vector3(wx0 - X0, CEILING, t), "logs")
	_box(Vector3((wx1 + X1) * 0.5, hh, sz), Vector3(X1 - wx1, CEILING, t), "logs")
	_box(Vector3(WINDOW["x"], sill * 0.5, sz), Vector3(wx1 - wx0, sill, t), "logs")
	_box(Vector3(WINDOW["x"], (head + CEILING) * 0.5, sz), Vector3(wx1 - wx0, CEILING - head, t), "logs")
	# window reveal: short timber linings back to the hospital's opening
	var rd := 0.2
	for x in [wx0 - 0.012, wx1 + 0.012]:
		_box(Vector3(x, (sill + head) * 0.5, Z1 + rd * 0.5), Vector3(0.024, head - sill, rd), "timber")
	_box(Vector3(WINDOW["x"], head + 0.012, Z1 + rd * 0.5), Vector3(wx1 - wx0 + 0.05, 0.024, rd), "timber")
	_box(Vector3(WINDOW["x"], sill - 0.015, Z1 + rd * 0.5 - 0.06), Vector3(wx1 - wx0 + 0.16, 0.03, rd + 0.12), "timber")
	# north wall round the doorway, a wooden casing and linings in the opening
	var nz := Z0 - t * 0.5
	var dx0 := DOOR.x - 0.05
	var dx1 := DOOR.y + 0.02
	_box(Vector3((X0 + dx0) * 0.5, hh, nz), Vector3(dx0 - X0, CEILING, t), "logs")
	_box(Vector3((dx1 + X1) * 0.5, hh, nz), Vector3(X1 - dx1, CEILING, t), "logs")
	_box(Vector3((dx0 + dx1) * 0.5, (DOOR.z + CEILING) * 0.5, nz), Vector3(dx1 - dx0, CEILING - DOOR.z, t), "logs")
	# (the casing stands proud enough, and reaches far enough in, to cover the hospital's frame)
	_box(Vector3(dx0 - 0.0075, DOOR.z * 0.5 + 0.05, Z0 + 0.02), Vector3(0.155, DOOR.z + 0.1, 0.034), "timber")
	_box(Vector3(dx1 + 0.03, DOOR.z * 0.5 + 0.05, Z0 + 0.02), Vector3(0.11, DOOR.z + 0.1, 0.034), "timber")
	_box(Vector3((dx0 + dx1) * 0.5, DOOR.z + 0.09, Z0 + 0.02), Vector3(dx1 - dx0 + 0.17, 0.11, 0.034), "timber")
	# skirting boards
	for s in [[Vector3(X0 + 0.01, 0.06, cz), Vector3(0.02, 0.12, d)], [Vector3(X1 - 0.01, 0.06, cz), Vector3(0.02, 0.12, d)],
			[Vector3((X0 + wx0) * 0.5, 0.06, Z1 - 0.01), Vector3(wx0 - X0, 0.12, 0.02)],
			[Vector3((wx1 + X1) * 0.5, 0.06, Z1 - 0.01), Vector3(X1 - wx1, 0.12, 0.02)],
			[Vector3(WINDOW["x"], 0.06, Z1 - 0.01), Vector3(wx1 - wx0, 0.12, 0.02)],
			[Vector3((X0 + dx0) * 0.5 - 0.04, 0.06, Z0 + 0.01), Vector3(dx0 - X0 - 0.08, 0.12, 0.02)],
			[Vector3((dx1 + X1) * 0.5 + 0.04, 0.06, Z0 + 0.01), Vector3(X1 - dx1 - 0.08, 0.12, 0.02)]]:
		_box(s[0], s[1], "timber")


func _window() -> void:
	var x: float = WINDOW["x"]
	var ww: float = WINDOW["width"]
	var sill: float = WINDOW["sill"]
	var head: float = WINDOW["head"]
	var z := Z1 + 0.11
	window_centre = Vector3(x, (sill + head) * 0.5, z)
	var f := 0.045
	_box(Vector3(x, head - f * 0.5, z), Vector3(ww, f, 0.06), "painted")
	_box(Vector3(x, sill + f * 0.5, z), Vector3(ww, f, 0.06), "painted")
	_box(Vector3(x - ww * 0.5 + f * 0.5, (sill + head) * 0.5, z), Vector3(f, head - sill, 0.06), "painted")
	_box(Vector3(x + ww * 0.5 - f * 0.5, (sill + head) * 0.5, z), Vector3(f, head - sill, 0.06), "painted")
	_box(Vector3(x, (sill + head) * 0.5, z), Vector3(0.026, head - sill, 0.05), "painted")
	_box(Vector3(x, sill + (head - sill) * 0.5, z), Vector3(ww, 0.026, 0.05), "painted")
	# frosted panes with the rain on them
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	var i := 0
	for cx in [x - ww * 0.25, x + ww * 0.25]:
		for r in [[sill + f, sill + (head - sill) * 0.5 - 0.013], [sill + (head - sill) * 0.5 + 0.013, head - f]]:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			var size := Vector2(ww * 0.5 - f - 0.013, r[1] - r[0])
			q.size = size
			mi.mesh = q
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = HospitalRoom.GLASS_LAYER
			add_child(mi)
			# the quad faces +Z; turn it to face into the room (-Z)
			mi.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(cx, (r[0] + r[1]) * 0.5, z + 0.01))
			mi.set_instance_shader_parameter("seed", 7.1 * float(i + 1))
			mi.set_instance_shader_parameter("pane_size_m", size)
			mi.set_instance_shader_parameter("frost", 1.0)
			i += 1
			# frost along the pane's edges, just inside the glass (hidden until it is there)
			frost.append(_frost_quad(Transform3D(Basis(Vector3.UP, PI), Vector3(cx, (r[0] + r[1]) * 0.5, z + 0.004)),
					size, 0.0, 0, 0.03))
	# a small plant and a candle stub in a jar on the sill
	var top := sill - 0.0
	_cyl(Vector3(x - 0.28, top + 0.055, Z1 + 0.04), 0.055, 0.11, "pot", 0.065)
	for k in 7:
		var a := TAU * k / 7.0
		var leaf := _sphere(Vector3(x - 0.28 + cos(a) * 0.04, top + 0.15 + 0.03 * sin(k * 1.7), Z1 + 0.04 + sin(a) * 0.04),
				0.035, "leaf", Vector3(0.6, 1.4, 0.6))
		leaf.rotation = Vector3(sin(a) * 0.5, 0, cos(a) * 0.5)
	_cyl(Vector3(x + 0.26, top + 0.045, Z1 + 0.03), 0.035, 0.09, "glass_cup")
	_cyl(Vector3(x + 0.26, top + 0.03, Z1 + 0.03), 0.028, 0.05, "soap")


## A frost overlay: [param corners] 1 = only the corners (mirror), 0 = all the edges.
func _frost_quad(xf: Transform3D, size: Vector2, corners: float, layer: int, reach: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = FROST_SHADER
	m.set_shader_parameter("size_m", size)
	m.set_shader_parameter("corners_only", corners)
	m.set_shader_parameter("reach", reach)
	m.set_shader_parameter("seed", Vector2(_rng.randf(), _rng.randf()))
	m.set_shader_parameter("noise_tex", _tex("decay_noise"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if layer != 0:
		mi.layers = layer
	add_child(mi)
	mi.transform = xf
	return mi


func _washstand() -> void:
	# a wooden washstand with a vessel basin, a tiled splashback, the mirror and a light
	var z := MIRROR_CENTRE.z
	var depth := 0.5
	var width := 0.78
	var top := 0.82
	var cx := X0 + depth * 0.5
	_box(Vector3(cx, top * 0.5 - 0.02, z), Vector3(depth - 0.04, top - 0.08, width - 0.04), "painted")
	_box(Vector3(cx, top + 0.015, z), Vector3(depth, 0.03, width), "timber")
	_box(Vector3(cx + 0.01, 0.03, z), Vector3(depth - 0.08, 0.06, width - 0.1), "timber")
	for dz in [-0.185, 0.185]:
		_box(Vector3(X0 + depth - 0.015, top * 0.5 + 0.02, z + dz), Vector3(0.012, top - 0.2, 0.33), "painted")
		_sphere(Vector3(X0 + depth - 0.005, top * 0.5 + 0.12, z + dz - signf(dz) * 0.13), 0.012, "brass")
	_box(Vector3(X0 + 0.004, top + 0.25, z), Vector3(0.008, 0.44, width + 0.02), "tile")
	# vessel basin (outside, rim, bowl) and its drain
	var bc := Vector3(X0 + 0.26, top + 0.03, z)
	_swept(bc, [[0.0, 0.0, 0.0], [0.13, 0.17, 0.0], [0.155, 0.2, 0.06], [0.165, 0.21, 0.12], [0.17, 0.215, 0.135],
			[0.155, 0.2, 0.14], [0.14, 0.185, 0.11], [0.1, 0.14, 0.05], [0.04, 0.05, 0.025], [0.0, 0.0, 0.022]],
			"enamel", 2.4)
	_cyl(bc + Vector3(0, 0.024, 0), 0.016, 0.004, "chrome")
	_cyl(bc + Vector3(0, 0.026, 0), 0.008, 0.002, "drain")
	# tap: a pillar from the counter behind the basin, a spout over it
	var tp := Vector3(X0 + 0.065, top + 0.03, z)
	_cyl(tp + Vector3(0, 0.1, 0), 0.016, 0.2, "chrome")
	var spout := _cyl(tp + Vector3(0.07, 0.19, 0), 0.01, 0.15, "chrome")
	spout.rotation.z = -PI * 0.5 + 0.18
	for dz in [-0.055, 0.055]:
		_cyl(tp + Vector3(0, 0.215, dz), 0.02, 0.025, "chrome")
	# soap on a dish, a glass with two toothbrushes, a hairbrush, bottles, a folded towel
	_cyl(Vector3(X0 + 0.37, top + 0.035, z + 0.3), 0.05, 0.01, "enamel", -1.0, 16)
	_box(Vector3(X0 + 0.37, top + 0.055, z + 0.3), Vector3(0.07, 0.025, 0.045), "soap")
	_cyl(Vector3(X0 + 0.1, top + 0.08, z - 0.29), 0.032, 0.1, "glass_cup")
	for k in 2:
		var b := _box(Vector3(X0 + 0.1 + k * 0.012, top + 0.15, z - 0.29 + k * 0.01), Vector3(0.01, 0.16, 0.012),
				"book_b" if k == 0 else "towel_rust")
		b.rotation = Vector3(0.12 - 0.24 * k, 0, 0.1)
	var brush := _box(Vector3(X0 + 0.3, top + 0.045, z - 0.27), Vector3(0.06, 0.03, 0.22), "timber")
	brush.rotation.y = 0.35
	_cyl(Vector3(X0 + 0.08, top + 0.1, z + 0.29), 0.026, 0.14, "bottle_amber")
	_cyl(Vector3(X0 + 0.08, top + 0.18, z + 0.29), 0.01, 0.03, "iron")
	_cyl(Vector3(X0 + 0.15, top + 0.085, z + 0.34), 0.022, 0.11, "bottle_green")
	# a towel ring beside the washstand with a hand towel
	var rail := _cyl(Vector3(X0 + 0.04, 1.05, z + 0.56), 0.008, 0.3, "brass")
	rail.rotation.x = PI * 0.5
	var hand := _box(Vector3(X0 + 0.06, 0.82, z + 0.56), Vector3(0.03, 0.38, 0.24), "towel_sage")
	hand.rotation.x = 0.03
	_box(Vector3(X0 + 0.06, 1.03, z + 0.56), Vector3(0.05, 0.04, 0.25), "towel_sage")
	# the mirror in a wooden frame; frost (hidden) in its outer corners, kept out of its
	# own reflection (mirror layer)
	mirror = PlanarMirror.new()
	mirror.name = "CabinMirror"
	mirror.size = MIRROR_SIZE
	mirror.desilvering = 0.08
	mirror.grime = 0.06
	add_child(mirror)
	mirror.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), MIRROR_CENTRE)
	var fw := 0.05
	var mz := MIRROR_CENTRE.z
	var my := MIRROR_CENTRE.y
	var hx := MIRROR_SIZE.x * 0.5
	var hy := MIRROR_SIZE.y * 0.5
	for e in [[Vector3(0, hy + fw * 0.5, 0), Vector3(0.03, fw, MIRROR_SIZE.x + fw * 2)],
			[Vector3(0, -hy - fw * 0.5, 0), Vector3(0.03, fw, MIRROR_SIZE.x + fw * 2)],
			[Vector3(0, 0, hx + fw * 0.5), Vector3(0.03, MIRROR_SIZE.y, fw)],
			[Vector3(0, 0, -hx - fw * 0.5), Vector3(0.03, MIRROR_SIZE.y, fw)]]:
		_box(Vector3(X0 + 0.015, my, mz) + e[0], e[1], "timber")
	frost.append(_frost_quad(Transform3D(Basis(Vector3.UP, PI * 0.5), MIRROR_CENTRE + Vector3(0.0035, 0, 0)),
			MIRROR_SIZE, 1.0, PlanarMirror.MIRROR_LAYER, 0.06))
	frost[-1].material_override.set_shader_parameter("strength", 0.18)
	# a narrow shelf under the mirror
	_box(Vector3(X0 + 0.06, my - hy - fw - 0.07, mz), Vector3(0.12, 0.02, 0.5), "timber")
	_cyl(Vector3(X0 + 0.07, my - hy - fw - 0.02, mz - 0.17), 0.022, 0.08, "bottle_green")
	_cyl(Vector3(X0 + 0.06, my - hy - fw - 0.035, mz + 0.16), 0.03, 0.05, "enamel")
	# the wall light above the mirror: a brass arm and a small cloth shade
	var lp := Vector3(X0 + 0.15, my + hy + 0.17, mz)
	_box(Vector3(X0 + 0.01, lp.y + 0.02, mz), Vector3(0.02, 0.1, 0.07), "brass")
	var arm := _cyl(Vector3(X0 + 0.07, lp.y + 0.04, mz), 0.008, 0.13, "brass")
	arm.rotation.z = PI * 0.5
	var shade := _cyl(lp, 0.07, 0.1, "shade", 0.05)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _toilet() -> void:
	var c := Vector3(TOILET.x, 0.0, Z1 - 0.43)
	# pedestal and bowl (outside), the rim and the bowl inside
	_swept(c, [[0.0, 0.0, 0.0], [0.11, 0.15, 0.0], [0.1, 0.14, 0.14], [0.13, 0.18, 0.26], [0.175, 0.235, 0.36],
			[0.185, 0.245, 0.39], [0.15, 0.205, 0.4], [0.12, 0.17, 0.33], [0.06, 0.08, 0.22], [0.0, 0.0, 0.22]],
			"enamel", 2.2)
	# wooden seat (a ring) and its lid raised against the cistern
	_swept(c + Vector3(0, 0.4, 0), [[0.15, 0.2, 0.0], [0.19, 0.25, 0.0], [0.19, 0.25, 0.025], [0.15, 0.2, 0.025],
			[0.15, 0.2, 0.0]], "timber", 2.2)
	var lid := _swept(Vector3.ZERO, [[0.0, 0.0, 0.0], [0.19, 0.25, 0.0], [0.19, 0.25, 0.02], [0.0, 0.0, 0.02]], "timber", 2.2)
	lid.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), c + Vector3(0, 0.43, 0.2))
	# low cistern on the wall, a lever, the flush pipe
	_box(Vector3(c.x, 0.88, Z1 - 0.1), Vector3(0.46, 0.34, 0.18), "enamel")
	_box(Vector3(c.x, 1.06, Z1 - 0.1), Vector3(0.48, 0.03, 0.2), "enamel")
	var lever := _cyl(Vector3(c.x + 0.17, 0.97, Z1 - 0.19), 0.01, 0.07, "chrome")
	lever.rotation.z = PI * 0.5
	_cyl(Vector3(c.x, 0.58, Z1 - 0.12), 0.022, 0.24, "chrome")
	# a roll of paper on a brass holder, a stool with a book and a candle by it
	var rx := c.x - 0.38
	_box(Vector3(rx, 0.72, Z1 - 0.02), Vector3(0.1, 0.03, 0.03), "brass")
	var roll := _cyl(Vector3(rx, 0.67, Z1 - 0.08), 0.055, 0.1, "paper")
	roll.rotation.z = PI * 0.5
	var sx := c.x + 0.52
	_box(Vector3(sx, 0.44, Z1 - 0.24), Vector3(0.3, 0.03, 0.3), "timber")
	for dx in [-0.12, 0.12]:
		for dz in [-0.12, 0.12]:
			_box(Vector3(sx + dx, 0.215, Z1 - 0.24 + dz), Vector3(0.03, 0.43, 0.03), "timber")
	var book := _box(Vector3(sx - 0.02, 0.47, Z1 - 0.25), Vector3(0.14, 0.03, 0.2), "book_a")
	book.rotation.y = 0.3
	var book2 := _box(Vector3(sx + 0.01, 0.497, Z1 - 0.23), Vector3(0.12, 0.022, 0.18), "book_c")
	book2.rotation.y = -0.15


func _tub() -> void:
	# a clawfoot tub along the east wall, painted outside, enamel within
	var c := Vector3(X1 - 0.42, 0.17, 2.62)
	var hx := 0.37
	var hz := 0.84
	_swept(c, [[0.0, 0.0, 0.0], [hx * 0.86, hz * 0.88, 0.0], [hx * 0.95, hz * 0.96, 0.2], [hx, hz, 0.42],
			[hx + 0.012, hz + 0.012, 0.45]], "tub_paint", 3.0, 48)
	_swept(c, [[hx + 0.012, hz + 0.012, 0.45], [hx + 0.005, hz + 0.005, 0.47], [hx - 0.035, hz - 0.035, 0.47],
			[hx - 0.055, hz - 0.055, 0.43], [hx * 0.88 - 0.05, hz * 0.9 - 0.05, 0.2], [hx * 0.7, hz * 0.76, 0.09],
			[0.0, 0.0, 0.085]], "enamel", 3.0, 48)
	for fx in [-hx * 0.7, hx * 0.7]:
		for fz in [-hz * 0.78, hz * 0.78]:
			_sphere(c + Vector3(fx, -0.06, fz), 0.055, "brass", Vector3(1.0, 1.6, 1.0))
			_sphere(c + Vector3(fx * 1.08, -0.15, fz * 1.02), 0.04, "brass", Vector3(1.2, 0.6, 1.4))
	# taps at the south end, a towel over the rim, a wooden caddy with a paperback across it
	var tz := c.z + hz - 0.05
	for dx in [-0.07, 0.07]:
		_cyl(Vector3(c.x + dx, c.y + 0.53, tz), 0.014, 0.12, "brass")
		_cyl(Vector3(c.x + dx, c.y + 0.6, tz), 0.025, 0.02, "brass")
	var spout := _cyl(Vector3(c.x, c.y + 0.58, tz - 0.06), 0.013, 0.12, "brass")
	spout.rotation.x = PI * 0.5
	var towel := _box(Vector3(c.x - hx - 0.01, c.y + 0.3, c.z - 0.25), Vector3(0.03, 0.5, 0.42), "towel_cream")
	towel.rotation.z = 0.04
	_box(Vector3(c.x - hx + 0.02, c.y + 0.475, c.z - 0.25), Vector3(0.09, 0.02, 0.42), "towel_cream")
	_box(Vector3(c.x, c.y + 0.485, c.z + 0.1), Vector3(hx * 2.0 + 0.04, 0.02, 0.16), "timber")
	var pb := _box(Vector3(c.x - 0.08, c.y + 0.505, c.z + 0.1), Vector3(0.12, 0.022, 0.17), "book_b")
	pb.rotation.y = 0.1
	_cyl(Vector3(c.x + 0.14, c.y + 0.525, c.z + 0.1), 0.03, 0.06, "soap")
	# bath mat on the floor beside it
	_box(Vector3(c.x - hx - 0.38, 0.01, c.z - 0.05), Vector3(0.5, 0.014, 0.85), "rug2")


func _furnishings() -> void:
	# a low linen cupboard on the north wall (it hides the hospital's radiator behind it)
	var cz := Z0 + 0.18
	var cx := 2.33
	_box(Vector3(cx, 0.55, cz), Vector3(0.92, 1.1, 0.34), "painted")
	_box(Vector3(cx, 1.115, cz + 0.01), Vector3(0.96, 0.03, 0.38), "timber")
	for k in 3:
		var y := 0.22 + k * 0.33
		_box(Vector3(cx, y, cz + 0.172), Vector3(0.84, 0.29, 0.012), "painted")
		for dx in [-0.22, 0.22]:
			_sphere(Vector3(cx + dx, y, cz + 0.185), 0.013, "brass")
	# folded towels, a wicker basket and a jar on top
	var tops := [["towel_cream", 0.06], ["towel_sage", 0.05], ["towel_cream", 0.055]]
	var y := 1.13
	for tt in tops:
		_box(Vector3(cx - 0.2, y + tt[1] * 0.5, cz + 0.02), Vector3(0.34, tt[1], 0.26), tt[0])
		y += tt[1]
	_cyl(Vector3(cx + 0.18, 1.2, cz + 0.02), 0.11, 0.14, "wicker", 0.12)
	_cyl(Vector3(cx + 0.36, 1.18, cz + 0.05), 0.035, 0.1, "glass_cup")
	# a framed print over the tub, hooks with a robe by the door
	var px := X1 - 0.012
	_box(Vector3(px, 1.62, 2.6), Vector3(0.02, 0.44, 0.58), "timber")
	_box(Vector3(px - 0.012, 1.62, 2.6), Vector3(0.004, 0.36, 0.5), "picture")
	_box(Vector3(X0 + 0.02, 1.68, 1.95), Vector3(0.03, 0.05, 0.3), "timber")
	var robe := _box(Vector3(X0 + 0.07, 1.25, 1.88), Vector3(0.1, 0.8, 0.3), "towel_rust")
	robe.rotation.x = -0.05
	_box(Vector3(X0 + 0.08, 1.62, 1.88), Vector3(0.12, 0.1, 0.34), "towel_rust")
	# a wicker laundry basket in the corner, rugs on the boards
	_cyl(Vector3(X1 - 0.3, 0.27, Z1 - 0.3), 0.2, 0.54, "wicker", 0.23)
	var lt := _box(Vector3(X1 - 0.3, 0.55, Z1 - 0.3), Vector3(0.26, 0.04, 0.22), "towel_sage")
	lt.rotation.y = 0.4
	_box(Vector3(X0 + 0.75, 0.008, 3.0), Vector3(0.6, 0.012, 0.9), "rug")


func _make_leaf() -> Node3D:
	# a plain timber door in the hospital leaf's place: rails, stiles, panels, a brass knob
	var root := Node3D.new()
	root.name = "CabinLeaf"
	var box := AABB(Vector3(0.0, 0.012, -0.02), Vector3(0.86, 2.11, 0.04))
	for c in _door_hidden:
		var mi := c as MeshInstance3D
		if String(mi.name).begins_with("Leaf_"):
			box = mi.get_aabb()
	var w := maxf(box.size.x, box.size.z)
	var along_x := box.size.x >= box.size.z
	var h := box.size.y
	var mid := box.get_center()
	var parts := [
		[Vector3(0, 0, 0), Vector3(w, h, 0.034), "timber"],
		[Vector3(0, h * 0.25, 0), Vector3(w - 0.24, h * 0.36, 0.044), "painted"],
		[Vector3(0, -h * 0.22, 0), Vector3(w - 0.24, h * 0.36, 0.044), "painted"],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[1] if along_x else Vector3(p[1].z, p[1].y, p[1].x)
		mi.mesh = b
		mi.material_override = _m(p[2])
		mi.position = mid + (p[0] if along_x else Vector3(p[0].z, p[0].y, p[0].x))
		root.add_child(mi)
	for side in [-1.0, 1.0]:
		var k := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.027
		s.height = 0.05
		k.mesh = s
		k.material_override = _m("brass")
		var off := Vector3(w * 0.5 - 0.075, -mid.y + 1.0, side * 0.04)
		k.position = mid + (off if along_x else Vector3(off.z, off.y, off.x))
		root.add_child(k)
	return root


func _lights() -> void:
	# the wall light over the mirror (her face) and the glass dome on the ceiling
	var wall := OmniLight3D.new()
	wall.name = "WallLight"
	wall.omni_range = 3.4
	wall.omni_attenuation = 1.3
	wall.shadow_enabled = true
	wall.light_size = 0.06
	wall.set_meta("base", 0.9)
	add_child(wall)
	wall.position = Vector3(X0 + 0.16, MIRROR_CENTRE.y + MIRROR_SIZE.y * 0.5 + 0.15, MIRROR_CENTRE.z)
	var glass := _sphere(Vector3(2.0, CEILING - 0.05, 2.85), 0.13, "dome", Vector3(1.0, 0.45, 1.0))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(Vector3(2.0, CEILING - 0.005, 2.85), 0.09, 0.01, "brass")
	var dome := OmniLight3D.new()
	dome.name = "CeilingLight"
	dome.omni_range = 5.0
	dome.omni_attenuation = 1.2
	dome.shadow_enabled = true
	dome.light_size = 0.18
	dome.set_meta("base", 0.85)
	add_child(dome)
	dome.position = Vector3(2.0, CEILING - 0.16, 2.85)
	# the mirror already shows the lamps themselves: no glare spot of them on its glass
	wall.light_specular = 0.0
	dome.light_specular = 0.0
	for l: OmniLight3D in [wall, dome]:
		l.light_color = WARM
		l.light_volumetric_fog_energy = 0.0
		lamps.append(l)
		_lamp_base[l] = float(l.get_meta("base"))
		l.light_energy = _lamp_base[l]
