class_name CarnivalScareFigure
extends Node3D
## The mannequin of the Carnival Window scare: a copy of one of the ward's mannequins (its
## model and pose rig) with a red clown's button nose and heavy, irregular blood smeared
## over its body and face, and no costume. This node is the pivot: the figure hangs from
## it by its ankles and is only ever turned about it, like a rigid board on a hinge, from
## [member lying] (flat on the floor along a wall) to [member target] (its face at the
## player's face). [method disintegrate] turns it to fine dust and ash that the draught
## carries away, leaving nothing behind.

## Model-space point between the ankles: the pivot.
const ANKLE := Vector3(0.0, 0.08, 0.0)
const NOSE_RADIUS := 0.022
const DUST_COLOUR := Color(0.46, 0.43, 0.4)
## Width of the dust emitters' point textures (points wrap onto further rows).
const POINT_TEX_WIDTH := 2048

var variant := "male"
var model: Node3D
var rig := MannequinRig.new()
var head: MeshInstance3D
var nose: MeshInstance3D
## Start and end orientation of the figure about the pivot, and progress between them.
var lying := Basis()
var target := Basis()
var progress := 0.0
var _pose: Dictionary = {}
var _mats: Array[ShaderMaterial] = []


## Builds the figure from the [param v] mannequin ("male", "female"); hidden until shown.
## [param carnival] false (Operation 006, the camera): the plain mannequin, no blood or nose.
func build(v: String, carnival := true) -> void:
	variant = v
	model = (Mannequin.MODELS.get(v, Mannequin.MODELS["male"]) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	model.position = -ANKLE
	rig.bind(model)
	_pose = MannequinPoses.get_pose("stand")
	rig.apply(_pose)
	head = rig.joints["Head"] as MeshInstance3D
	var skin: ShaderMaterial = null
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s) as ShaderMaterial
			if src == null:
				continue
			var mat := src.duplicate() as ShaderMaterial
			mat.set_shader_parameter("blood", 1.0 if carnival else 0.0)
			m.set_surface_override_material(s, mat)
			_mats.append(mat)
			if skin == null and mat.get_shader_parameter("use_face") != true:
				skin = src
	_add_nose(skin)
	nose.visible = carnival
	visible = false


func _add_nose(skin: ShaderMaterial) -> void:
	nose = MeshInstance3D.new()
	nose.name = "ClownNose"
	var sph := SphereMesh.new()
	sph.radius = NOSE_RADIUS
	sph.height = NOSE_RADIUS * 2.0
	nose.mesh = sph
	if skin:
		# the same paint, but a glossy clown red (so it crumbles with the rest)
		var mat := skin.duplicate() as ShaderMaterial
		mat.set_shader_parameter("skin_color", Color(0.62, 0.035, 0.03))
		mat.set_shader_parameter("core_color", Color(0.3, 0.02, 0.02))
		mat.set_shader_parameter("chip_level", 0.0)
		mat.set_shader_parameter("grime", 0.08)
		mat.set_shader_parameter("paint_roughness", 0.28)
		mat.set_shader_parameter("uv_to_m", 0.2)
		nose.material_override = mat
		_mats.append(mat)
	# on the front of the egg-shaped head, a little below its middle
	var a := head.get_aabb()
	nose.position = Vector3(a.get_center().x, a.get_center().y - a.size.y * 0.06, a.end.z + NOSE_RADIUS * 0.45)
	head.add_child(nose)


## Tilts the head on the neck ([param pitch_deg] > 0 nods it down).
func set_neck(pitch_deg: float) -> void:
	_pose["Head"] = Vector3(pitch_deg, 0.0, 0.0)
	rig.apply(_pose)


## The nose tip and the face's forward direction in this node's own (pivot) frame, with
## the current neck tilt.
func nose_tip_local() -> Vector3:
	return _to_pivot(nose.transform * Vector3(0.0, 0.0, NOSE_RADIUS), head)


func face_dir_local() -> Vector3:
	var b := _basis_to_pivot(head)
	return (b * Vector3(0.0, 0.0, 1.0)).normalized()


func head_centre_local() -> Vector3:
	return _to_pivot(head.get_aabb().get_center(), head)


func _to_pivot(p: Vector3, from: Node3D) -> Vector3:
	var t := Transform3D(Basis(), Vector3.ZERO)
	var n: Node = from
	var chain: Array[Transform3D] = []
	while n != null and n != self:
		chain.append((n as Node3D).transform)
		n = n.get_parent()
	for i in range(chain.size() - 1, -1, -1):
		t = t * chain[i]
	return t * p


func _basis_to_pivot(from: Node3D) -> Basis:
	var b := Basis()
	var n: Node = from
	var chain: Array[Basis] = []
	while n != null and n != self:
		chain.append((n as Node3D).transform.basis)
		n = n.get_parent()
	for i in range(chain.size() - 1, -1, -1):
		b = b * chain[i]
	return b


## Orientation at [param s] (0 = lying, 1 = target).
func basis_at(s: float) -> Basis:
	return lying.slerp(target, clampf(s, 0.0, 1.0)).orthonormalized()


func set_progress(s: float) -> void:
	progress = s
	global_basis = basis_at(s)


## World position of the nose tip at progress [param s].
func nose_world_at(s: float) -> Vector3:
	return global_position + basis_at(s) * nose_tip_local()


## Crumbles the figure over [param seconds]: the paint gives way from the face (right in
## front of the player's eyes) down to the feet, and fine dust and flakes of ash stream
## off on [param wind] (world, m/s^2). Frees itself when the dust has settled.
func disintegrate(seconds: float, wind: Vector3) -> void:
	var up := (global_basis * Vector3.UP).normalized()
	var length := nose_tip_local().length() + 0.12
	# the front runs from the crown towards the ankles
	var top := global_position + up * (length - 0.12)
	for m in _mats:
		m.set_shader_parameter("dissolve_origin", top)
		m.set_shader_parameter("dissolve_axis", -up)
		m.set_shader_parameter("dissolve_length", length)
	# where the surface is, by depth from the crown (0 crown .. 1 feet)
	var pts := _surface_points(up, length)
	var regions := [[0.0, 0.25, 900], [0.25, 0.6, 1000], [0.6, 1.01, 800]]
	for r in regions:
		var sel := PackedVector3Array()
		for p in pts:
			var h: float = (top - p).dot(up) / length
			if h >= float(r[0]) and h < float(r[1]):
				sel.append(p)
		if sel.is_empty():
			continue
		# the front reaches these depths (see mannequin.gdshader: v = 0.7h + 0.3 noise)
		var t0 := seconds * maxf(0.7 * float(r[0]) + 0.09 - 0.03, 0.0) / 1.08
		var t1 := seconds * (0.7 * minf(float(r[1]), 1.0) + 0.21 - 0.03) / 1.08
		_dust(sel, int(r[2]), t0, t1, wind, false)
		_dust(sel, int(r[2]) / 6, t0, t1, wind, true)
	var tw := create_tween()
	# the first flakes leave the face within a tenth of a second of the cut
	tw.tween_method(_set_dissolve, 0.0, 1.0, seconds)
	tw.tween_callback(func(): model.visible = false)
	tw.tween_interval(4.0)
	tw.tween_callback(queue_free)


func _set_dissolve(v: float) -> void:
	for m in _mats:
		m.set_shader_parameter("dissolve", maxf(v, 0.0001))


func _surface_points(_axis: Vector3, _length: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	meshes.append(nose)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := m.global_transform
		for s in m.mesh.get_surface_count():
			var verts: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, verts.size() / 700)
			for i in range(0, verts.size(), step):
				out.append(xf * verts[i])
	return out


## One shower of particles from [param pts] between [param t0] and [param t1] seconds:
## fine pale dust, or (flakes) fewer, larger, darker tumbling bits of ash.
func _dust(pts: PackedVector3Array, amount: int, t0: float, t1: float, wind: Vector3, flakes: bool) -> void:
	# the points as a 2D texture (row by row), within any GPU's texture size limit
	var tw := mini(pts.size(), POINT_TEX_WIDTH)
	var img := Image.create(tw, int(ceil(pts.size() / float(tw))), false, Image.FORMAT_RGBF)
	for i in pts.size():
		img.set_pixel(i % tw, i / tw, Color(pts[i].x, pts[i].y, pts[i].z))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.emission_point_count = pts.size()
	pm.direction = wind.normalized() if wind.length() > 0.001 else Vector3.UP
	pm.spread = 55.0
	pm.initial_velocity_min = 0.04
	pm.initial_velocity_max = 0.3 if flakes else 0.45
	pm.gravity = wind * (0.6 if flakes else 1.0) + Vector3(0.0, -0.25 if flakes else 0.06, 0.0)
	pm.damping_min = 0.2
	pm.damping_max = 0.7
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.0
	pm.turbulence_noise_scale = 1.4
	pm.turbulence_influence_min = 0.08
	pm.turbulence_influence_max = 0.3
	pm.scale_min = 0.006 if flakes else 0.0025
	pm.scale_max = 0.016 if flakes else 0.008
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -220.0 if flakes else 0.0
	pm.angular_velocity_max = 220.0 if flakes else 0.0
	var ramp := Gradient.new()
	var c := DUST_COLOUR * (0.45 if flakes else 1.0)
	ramp.set_color(0, Color(c, 0.95))
	ramp.set_color(1, Color(c * 0.8, 0.0))
	ramp.add_point(0.55, Color(c * 0.9, 0.6))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	var shade := Gradient.new()
	shade.set_color(0, Color(0.7, 0.7, 0.7))
	shade.set_color(1, Color(1.15, 1.12, 1.08))
	var st := GradientTexture1D.new()
	st.gradient = shade
	pm.color_initial_ramp = st
	var p := GPUParticles3D.new()
	p.name = "Ash" if flakes else "Dust"
	p.top_level = true
	p.amount = maxi(int(amount * GraphicsSettings.particle_scale()), 8)
	p.lifetime = 2.8 if flakes else 3.4
	p.one_shot = true
	p.explosiveness = clampf(1.0 - (t1 - t0) / p.lifetime, 0.0, 0.95)
	p.randomness = 0.6
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var dm := StandardMaterial3D.new()
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.billboard_keep_scale = true
	dm.vertex_color_use_as_albedo = true
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 1.0
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.albedo_texture = _speck_texture()
	q.material = dm
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_transform = Transform3D(Basis(), (pts[0] + pts[pts.size() - 1]) * 0.5)
	p.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8))
	# emission points are in the particle node's space
	var inv := p.global_transform.affine_inverse()
	for i in pts.size():
		var lp := inv * pts[i]
		img.set_pixel(i % tw, i / tw, Color(lp.x, lp.y, lp.z))
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	get_tree().create_timer(maxf(t0, 0.0), false).timeout.connect(func():
		if is_instance_valid(p):
			p.emitting = true)


static var _speck: Texture2D


## A soft round speck (shared by all the dust).
static func _speck_texture() -> Texture2D:
	if _speck == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_speck = t
	return _speck
