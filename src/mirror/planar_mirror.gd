class_name PlanarMirror
extends Node3D
## A perspective-correct, real-time planar mirror.
##
## The reflective rectangle lies in this node's local XY plane, centred on its origin,
## facing local +Z. Each frame a camera in a SubViewport is placed at the player camera's
## position reflected through the mirror plane, oriented parallel to the plane, with an
## off-axis frustum whose near plane is exactly the mirror rectangle. The viewport image
## is therefore exactly what the glass would show from the player's eye; the mirror
## surface shader displays it (horizontally flipped) as emitted light, so the main
## camera's exposure and the found-footage pipeline apply to it like to everything else.
## It renders whatever is in the world, the mannequin included: nothing is scripted.
##
## The mirror only renders while its rectangle is in the player camera's view, its
## front faces the camera and some of the glass is in line of sight (walls and closed
## doors hide it). Operation 005: without the line-of-sight test both mirrors rendered,
## hidden behind the corridor walls, whenever the player looked along the corridor; each
## costs more than the main view and they flicked on and off as the view turned.

const GROUP := &"mirrors"
## Visual layer of mirror surfaces; mirror cameras do not render it.
const MIRROR_LAYER := 1 << 19

@export var size := Vector2(1.0, 0.6)
## Reflection texels per metre of mirror (clamped to max_resolution on the long side).
@export var pixels_per_metre := 720.0
@export var max_resolution := 1280
@export var reflectance := 0.8
## 0 = clean silvering, 1 = heavily deteriorated.
@export_range(0.0, 1.0) var desilvering := 0.5
@export_range(0.0, 1.0) var grime := 0.35
@export var far := 60.0

var viewport: SubViewport
var mirror_camera: Camera3D
var surface: MeshInstance3D
var _material: ShaderMaterial
var _rendering := false
## Operation 009 (graphics settings): frames between reflection updates, and whether the
## reflection keeps SSAO, SSIL and fog (see [method set_quality]).
var _every := 1
var _frame := 0
var _effects := true
var _res_scale := 1.0
## Seconds the glass stays "in sight" after the last clear ray (no flicker at doorways).
const SIGHT_HOLD := 0.35
var _sight_hold := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	process_priority = 1000  # after the player has moved and turned this frame
	viewport = SubViewport.new()
	viewport.name = "Reflection"
	_resize()
	viewport.use_hdr_2d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.positional_shadow_atlas_size = 2048
	add_child(viewport)
	mirror_camera = Camera3D.new()
	mirror_camera.name = "MirrorCamera"
	mirror_camera.projection = Camera3D.PROJECTION_FRUSTUM
	mirror_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	mirror_camera.cull_mask = 0xFFFFF & ~MIRROR_LAYER
	mirror_camera.attributes = CameraAttributesPractical.new()  # neutral exposure
	viewport.add_child(mirror_camera)
	mirror_camera.current = true

	surface = MeshInstance3D.new()
	surface.name = "Surface"
	var quad := QuadMesh.new()
	quad.size = size
	surface.mesh = quad
	surface.layers = MIRROR_LAYER
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = load("res://src/mirror/mirror.gdshader")
	_material.set_shader_parameter("reflection", viewport.get_texture())
	_material.set_shader_parameter("size_m", size)
	_material.set_shader_parameter("reflectance", reflectance)
	_material.set_shader_parameter("desilver", desilvering)
	_material.set_shader_parameter("grime", grime)
	_material.set_shader_parameter("noise_tex", load("res://assets/graphics/template_decay_noise.jpg"))
	surface.material_override = _material
	add_child(surface)
	_setup_environment.call_deferred()


## The mirror camera uses the world's environment, minus what the main camera will apply
## again to the reflected image (tone mapping, glow) or what is view-dependent noise.
func _setup_environment() -> void:
	var world_env := get_world_3d().environment
	if world_env == null:
		return
	var env := world_env.duplicate() as Environment
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.ssr_enabled = false
	# Operation 005: no second SDFGI. Each mirror kept its own SDFGI cascades, which cost
	# more than the main view and had to rebuild every time the mirror came into view
	# (the worst hitches). Measured on the bathroom mirror, the reflection's mean
	# brightness differs by 0.05% without it; SSIL, SSAO and fog stay.
	env.sdfgi_enabled = false
	env.set_meta("mirror_authored", {"ssao": env.ssao_enabled, "ssil": env.ssil_enabled, "fog": env.volumetric_fog_enabled})
	mirror_camera.environment = env
	_apply_effects()


## Operation 009: reflection quality from the graphics settings: [param q] holds "scale"
## (of the texel density), "max" (longest side), "every" (frames between updates), "msaa",
## "shadow_atlas" (0: no omni/spot shadows in the reflection) and "effects" (SSAO, SSIL
## and fog as in the world, or none). A lower setting keeps the reflection, and what it
## shows (the mannequin included), only coarser and less often updated.
func set_quality(q: Dictionary) -> void:
	_res_scale = float(q.get("scale", 1.0))
	max_resolution = int(q.get("max", max_resolution))
	_every = maxi(1, int(q.get("every", 1)))
	_effects = bool(q.get("effects", true))
	if viewport:
		_resize()
		viewport.msaa_3d = int(q.get("msaa", Viewport.MSAA_2X))
		viewport.positional_shadow_atlas_size = int(q.get("shadow_atlas", 2048))
		if _rendering:
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _every == 1 else SubViewport.UPDATE_ONCE
	_apply_effects()


func _resize() -> void:
	var res := Vector2(size) * pixels_per_metre * _res_scale
	var scale := minf(1.0, float(max_resolution) / maxf(res.x, res.y))
	viewport.size = Vector2i(maxi(16, int(res.x * scale)), maxi(16, int(res.y * scale)))


func _apply_effects() -> void:
	var env := mirror_camera.environment if mirror_camera else null
	if env == null or not env.has_meta("mirror_authored"):
		return
	var a: Dictionary = env.get_meta("mirror_authored")
	var world := get_world_3d().environment if is_inside_tree() else null
	env.ssao_enabled = _effects and bool(a["ssao"]) and (world == null or world.ssao_enabled)
	env.ssil_enabled = _effects and bool(a["ssil"]) and (world == null or world.ssil_enabled)
	env.volumetric_fog_enabled = _effects and bool(a["fog"]) and (world == null or world.volumetric_fog_enabled)


## Mirror plane data for visibility tests (see Visibility.any_seen_in_mirror).
func get_plane() -> Dictionary:
	var b := global_basis.orthonormalized()
	return {
		"centre": global_position, "normal": b.z, "axis_x": b.x, "axis_y": b.y,
		"half_size": size * 0.5 * Vector2(global_basis.x.length(), global_basis.y.length()),
	}


func is_rendering() -> bool:
	return _rendering


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var on := cam != null and is_visible_in_tree() and _faces(cam) and _in_view(cam)
	if on:
		if _glass_in_sight(cam.global_position):
			_sight_hold = SIGHT_HOLD
		else:
			_sight_hold -= delta
			on = _sight_hold > 0.0
	else:
		_sight_hold = 0.0
	if on:
		update_camera(cam.global_position)
	if on != _rendering:
		_rendering = on
		_frame = 0
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on and _every == 1 else (SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED)
	elif on and _every > 1:
		# reduced mirror quality: the reflection is redrawn every few frames
		_frame += 1
		if _frame % _every == 0:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Places the mirror camera for an eye at `eye` (world space). Returns false if the eye is
## behind or on the mirror plane.
func update_camera(eye: Vector3) -> bool:
	var setup := compute_camera(eye, get_plane(), size.y * global_basis.y.length())
	if setup.is_empty():
		return false
	mirror_camera.global_transform = setup["transform"]
	mirror_camera.set_frustum(setup["size"], setup["offset"], setup["near"], far)
	return true


## Pure maths of the reflected off-axis camera: transform, frustum size (height), offset
## and near distance. Empty if the eye is not in front of the mirror.
static func compute_camera(eye: Vector3, plane: Dictionary, height: float) -> Dictionary:
	var m: Vector3 = plane["centre"]
	var n: Vector3 = plane["normal"]
	var ax: Vector3 = plane["axis_x"]
	var ay: Vector3 = plane["axis_y"]
	var d := (eye - m).dot(n)
	if d <= 0.005:
		return {}
	var eye_r := eye - 2.0 * d * n
	# looking through the mirror from behind it: forward (-Z) = +n, up = mirror up,
	# so the camera's right is the mirror's -X
	var basis := Basis(-ax, ay, -n)
	var rel := eye - m
	return {
		"transform": Transform3D(basis, eye_r),
		"size": height,
		"offset": Vector2(rel.dot(ax), -rel.dot(ay)),
		"near": d,
	}


## Whether a straight line from [param eye] reaches any of five points on the glass
## without passing through world geometry (walls, door leaves, furniture).
func _glass_in_sight(eye: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var hx := global_basis.x * size.x * 0.42
	var hy := global_basis.y * size.y * 0.38
	var front := global_basis.z.normalized() * 0.03
	var c := global_position + front
	for p in [c, c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy]:
		var q := PhysicsRayQueryParameters3D.create(eye, p, HospitalRoom.WORLD_LAYER)
		if space.intersect_ray(q).is_empty():
			return true
	return false


func _faces(cam: Camera3D) -> bool:
	return (cam.global_position - global_position).dot(global_basis.z) > 0.01


func _in_view(cam: Camera3D) -> bool:
	# conservative frustum test of the (slightly enlarged) rectangle
	var hx := global_basis.x * size.x * 0.65
	var hy := global_basis.y * size.y * 0.65
	var c := global_position
	var corners := [c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy]
	for plane in cam.get_frustum():
		var outside := true
		for p in corners:
			if not (plane as Plane).is_point_over(p):
				outside = false
				break
		if outside:
			return false
	return true
