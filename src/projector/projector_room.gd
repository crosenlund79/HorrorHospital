class_name ProjectorRoom
extends Encounter
## Operation 006: the staff quarters' 8mm projector.
##
## From the moment Claire enters the nurses' station, a [MovementRecorder] keeps a light
## record of how she really moves (where, which way she looks, how fast, the lighter,
## whether she is looking at the crumpled mannequin just round the corner from the door).
## When she reaches the projector, it starts by itself and throws onto the wall a film of
## that walk: from the last moment she looked at the mannequin (or from the door, if she
## never did). On the film, a separate Claire ([ReplayClaire]) walks her path, and a
## separate mannequin ([ReplayMannequin]) rises where the real one lies and creeps after her,
## never moving while the filmed Claire has it in view. The real mannequin never moves.
## The film loops, with the projector's rattle, until she leaves the staff quarters; then
## the lamp goes out. Once per session.
##
## The film is a second camera in a [SubViewport] that shares the world. The replay actors
## live only on [constant REPLAY_LAYER], which no other camera draws; the live mannequins
## move to [constant LIVE_LAYER], which the film's camera does not draw; the picture on the
## wall is on [constant SCREEN_LAYER]. The replay actors have no collision, no interaction
## and no triggers.

const REPLAY_LAYER := 1 << 14
const LIVE_LAYER := 1 << 13
const SCREEN_LAYER := 1 << 15
const MODEL := preload("res://assets/models/projector_8mm.glb")
const MANNEQUIN_SCENE := preload("res://src/entity/mannequin.tscn")
const FILM_SHADER := preload("res://src/projector/film_8mm.gdshader")
const LINE := "claire_projector_reaction"
const LOOP_SOUND := "projector_8mm_loop"
## The projector's lens, in its own space.
const LENS := Vector3(0, 0.125, -0.21)

@export_group("Rooms")
@export var nurses_box := AABB(Vector3(-4.0, -0.5, 1.25), Vector3(3.93, 3.0, 3.35))
@export var staff_box := AABB(Vector3(-8.0, -0.5, 1.25), Vector3(3.85, 3.0, 3.35))
@export var trigger_radius := 1.1
@export_group("Crumpled mannequin")
@export var crumpled_variant := "male"
@export var crumpled_position := Vector3(-1.85, 0.0, 1.5)
@export var crumpled_yaw_deg := 0.0
@export_group("Film")
@export var film_resolution := Vector2i(640, 480)     # Operation 014: was 480 x 360
@export var film_fps := 18.0
@export var screen_centre := Vector3(-7.985, 1.32, 2.9)
@export var screen_size := Vector2(1.6, 1.2)
## Shot A (the nurses' station) and shot B (the staff quarters): camera position, aim point.
@export var shot_a := PackedVector3Array([Vector3(-0.25, 2.4, 2.15), Vector3(-2.7, 0.6, 2.95)])
@export var shot_b := PackedVector3Array([Vector3(-7.8, 2.3, 4.45), Vector3(-4.9, 0.9, 3.2)])
@export var film_fov := 72.0
## Seconds the film holds on her at the projector (while the mannequin closes in) before
## the reel starts over.
@export var end_hold := 7.0
@export_group("Replay mannequin")
@export var rise_seconds := 2.6
@export var follow_gap := 1.4
## How close it comes behind her once she stands still at the projector, on the film.
@export var close_gap := 0.6
@export var creep_speed := 1.3
@export_group("Reaction")
## Seconds into the first showing before Claire recognises herself.
@export var reaction_delay := 6.5

var recorder := MovementRecorder.new()
var recording := false
var fixture: Mannequin
var model: Node3D
var _reels: Array[Node3D] = []
var _inside := false
var _eye_height := 1.6
var _seen_acc := 0.0
var _seen_now := false
# the film
var _viewport: SubViewport
var _film_cam: Camera3D
var _screen: MeshInstance3D
var _screen_mat: ShaderMaterial
var _beam: SpotLight3D
## Operation 009: the beam drawn as a faint cone when volumetric fog is off.
var _beam_cone: MeshInstance3D
var _claire: ReplayClaire
var _dummy: ReplayMannequin
var _loop_emitter: Node
var _frames: Array = []          # [claire pos, body yaw, speed, look yaw, look pitch, dummy pos, dummy yaw, dummy pose, staff?]
var _film_t := 0.0
var _frame_acc := 0.0
var _clip_len := 0.0
var _showing := false
var _lamp := 0.0


func _ready() -> void:
	super._ready()
	model = MODEL.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for n in ["ReelFront", "ReelRear"]:
		var r := model.find_child(n, true, false) as Node3D
		if r:
			_reels.append(r)
	# tilted up on its front foot towards the picture on the wall
	var to_screen := to_local(screen_centre)
	model.rotation.x = atan2(to_screen.y - LENS.y, -to_screen.z)
	var lens := Marker3D.new()
	lens.name = "Lens"
	lens.position = LENS
	model.add_child(lens)
	_spawn_fixture.call_deferred()
	var it := _interactor()
	if it:
		it.interacted.connect(func(t: Node): if recording: recorder.note_interaction(String(t.name)))


func _interactor() -> Node:
	var p := ctx.player()
	return p.get_node_or_null("Interactor") if p else null


func _spawn_fixture() -> void:
	fixture = MANNEQUIN_SCENE.instantiate() as Mannequin
	fixture.name = "MannequinCrumpled"
	fixture.variant = crumpled_variant
	fixture.fixture = true
	add_child(fixture)
	fixture.place_scripted(crumpled_position, deg_to_rad(crumpled_yaw_deg), "crumpled")
	_to_layer(fixture, LIVE_LAYER)


static func _to_layer(root: Node, layer: int) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = layer


# --- recording ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if runs > 0:
		return
	var p := ctx.player()
	if p == null or not p.is_inside_tree():
		return
	var at: Vector3 = p.global_position + Vector3(0, 0.5, 0)
	var in_staff := staff_box.has_point(at)
	# the two rooms and the doorway between them
	var inside := nurses_box.merge(staff_box).has_point(at)
	if inside and not _inside:
		# entering the nurses' station: a fresh record from here
		recorder.clear()
		recording = true
		var cam := get_viewport().get_camera_3d()
		if cam:
			_eye_height = clampf(cam.global_position.y - p.global_position.y, 1.3, 1.8)
	elif not inside and _inside:
		recording = false
	_inside = inside
	if not recording:
		return
	_seen_acc += delta
	if _seen_acc >= 1.0 / recorder.rate:
		_seen_acc = 0.0
		_seen_now = _fixture_seen()
	var lighter := p.get_node_or_null("Head/Mount/Camera3D/Lighter")
	recorder.tick(delta, p.global_position, p.call("get_yaw"), p.call("get_pitch"), p.call("ground_speed"),
			lighter != null and bool(lighter.get("lit")), _seen_now)
	if in_staff and recorder.size() > 20:
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
		if d.length() < trigger_radius:
			var ad := AudioDirector.of(get_tree())
			if ad == null or not ad.is_encounter_active():
				start()


func _fixture_seen() -> bool:
	if fixture == null or not fixture.is_inside_tree():
		return false
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	if cam == null:
		return false
	var ex: Array[RID] = [ctx.player().get_rid()]
	var b := fixture.get_node_or_null("Body") as CollisionObject3D
	if b:
		ex.append(b.get_rid())
	var half := Visibility.half_fov(cam, vp.get_visible_rect().size.aspect())
	return Visibility.any_directly_seen(get_world_3d().direct_space_state, cam.global_transform, half,
			deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG), fixture.rig.sample_points(), ex)


# --- the film -------------------------------------------------------------------------

func run() -> void:
	recording = false
	_build_timeline()
	if _frames.is_empty():
		return
	_build_film()
	_showing = true
	var ad := AudioDirector.of(get_tree())
	if ad:
		_loop_emitter = ad.loop_at(LOOP_SOUND, model.get_node("Lens"), {"fade_in": 0.4})
	var lamp := create_tween()
	lamp.tween_method(_set_lamp, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	var said := false
	var shown := 0.0
	while is_inside_tree() and _player_in_staff():
		await get_tree().process_frame
		if get_tree().paused:
			continue
		shown += get_process_delta_time()
		if not said and shown >= reaction_delay:
			said = true
			var mono := Monologue.of(get_tree())
			if mono:
				mono.say(LINE)
	# she has left: the lamp goes out, the rattle stops
	_showing = false
	if ad and is_instance_valid(ad):
		ad.release(_loop_emitter as SpatialEmitter, 0.6)
	_loop_emitter = null
	if lamp.is_valid():
		lamp.kill()
	var off := create_tween()
	off.tween_method(_set_lamp, _lamp, 0.0, 0.5)
	await off.finished
	_teardown_film()


func _player_in_staff() -> bool:
	var p := ctx.player()
	return p != null and staff_box.has_point(p.global_position + Vector3(0, 0.5, 0))


func _set_lamp(v: float) -> void:
	_lamp = v
	if _screen_mat:
		_screen_mat.set_shader_parameter("fade", v)
	if _beam:
		_beam.light_energy = 0.32 * v
		_beam.visible = v > 0.01
	_update_cone(v)


func _update_cone(level: float) -> void:
	if _beam_cone == null or not is_instance_valid(_beam_cone):
		return
	var show: bool = level > 0.01 and not GraphicsSettings.volumetric_enabled()
	_beam_cone.visible = show
	if show:
		(_beam_cone.material_override as ShaderMaterial).set_shader_parameter("energy", 0.06 * level)


func _process(delta: float) -> void:
	for r in _reels:
		if _showing:
			r.rotate_object_local(Vector3.RIGHT, -delta * (4.2 if r.name == "ReelFront" else 3.4))
	if not _showing or _frames.is_empty():
		return
	if _beam:
		_beam.light_energy = 0.32 * _lamp * (0.92 + 0.08 * randf())
		_update_cone(_lamp * (0.92 + 0.08 * randf()))
	_film_t += delta
	_frame_acc += delta
	if _film_t > _frames.size() / recorder.rate + 0.4:
		_film_t = 0.0
		_claire.rewind()
	var step := 1.0 / film_fps
	if _frame_acc < step:
		return
	_frame_acc = fmod(_frame_acc, step)
	_show(_film_t, step)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _show(t: float, dt: float) -> void:
	var i := clampi(int(t * recorder.rate), 0, _frames.size() - 1)
	var f: Array = _frames[i]
	var speed: float = f[2] if t <= _clip_len else 0.0
	_claire.show_frame(f[0], f[1], speed, f[3], f[4], dt)
	_dummy.show_frame(f[5], f[6], f[7])
	var shot := shot_b if bool(f[8]) else shot_a
	if _film_cam.global_position.distance_to(shot[0]) > 0.01:
		_film_cam.look_at_from_position(shot[0], shot[1], Vector3.UP)


## Precomputes the film: Claire's frames from the record and, frame by frame, what the
## other mannequin does while the filmed Claire is not looking at it.
func _build_timeline() -> void:
	_frames.clear()
	var r := recorder
	var s := r.start_index()
	var n := r.size()
	if n - s < 2:
		return
	var t0 := r.times[s]
	_clip_len = r.times[n - 1] - t0
	# path length along her trail
	var trail := PackedVector3Array()
	var along := PackedFloat32Array()
	var acc := 0.0
	for i in range(s, n):
		if i > s:
			acc += Vector2(r.positions[i].x - r.positions[i - 1].x, r.positions[i].z - r.positions[i - 1].z).length()
		trail.append(r.positions[i])
		along.append(acc)
	var cam := get_viewport().get_camera_3d()
	var half := Visibility.half_fov(cam, get_viewport().get_visible_rect().size.aspect()) if cam else Vector2(0.55, 0.75)
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	var p := ctx.player()
	if p:
		ex.append(p.get_rid())
	if fixture:
		var b := fixture.get_node_or_null("Body") as CollisionObject3D
		if b:
			ex.append(b.get_rid())
	var lying := MannequinPoses.get_pose("crumpled")
	var standing := MannequinPoses.add(MannequinPoses.get_pose("stand"), {"Head": Vector3(14, 0, 9)})
	var mpos := crumpled_position
	var myaw := deg_to_rad(crumpled_yaw_deg)
	var rise := 0.0
	var phase := 0.0
	var gait := 0.0
	var pose := lying
	var body_yaw := r.look_yaws[s]
	var k := 0
	# after her walk the film holds on her at the projector, and the mannequin comes on
	var hold := int(end_hold * r.rate)
	var last := trail.size() - 1
	for jj in trail.size() + hold:
		var j := mini(jj, last)
		var holding := jj > last
		var i := s + j
		var dt := (r.times[i] - r.times[i - 1]) if j > 0 else 0.0
		if holding:
			dt = 1.0 / r.rate
		# her body follows where she looks, a beat behind
		var ly := r.look_yaws[i]
		body_yaw = lerp_angle(body_yaw, ly, 1.0 - exp(-dt * 5.0))
		var claire := trail[j]
		var eye := Transform3D(Basis.from_euler(Vector3(r.look_pitches[i], ly, 0)), claire + Vector3(0, _eye_height, 0))
		var top := lerpf(0.55, 1.6, rise)
		var pts := PackedVector3Array([mpos + Vector3(0, 0.25, 0), mpos + Vector3(0, top * 0.6, 0), mpos + Vector3(0, top, 0)])
		var watched := Visibility.any_directly_seen(space, eye, half, deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG), pts, ex)
		if not watched and dt > 0.0:
			if rise < 1.0:
				rise = minf(1.0, rise + dt / rise_seconds)
				var e := rise * rise * (3.0 - 2.0 * rise)
				pose = MannequinPoses.blend(lying, standing, e)
				var to_her := claire - mpos
				if rise > 0.6 and to_her.length() > 0.1:
					myaw = rotate_toward(myaw, atan2(to_her.x, to_her.z), dt * 1.5)
			else:
				# creep along her trail, a little behind her
				while k < j and along[j] - along[k + 1] >= follow_gap:
					k += 1
				var target := claire if holding else trail[k]
				var to_t := Vector3(target.x - mpos.x, 0, target.z - mpos.z)
				var gap := Vector2(claire.x - mpos.x, claire.z - mpos.z).length()
				var moved := 0.0
				if gap > (close_gap if holding else follow_gap * 0.85) and to_t.length() > 0.05:
					moved = minf(creep_speed * dt, to_t.length())
					mpos += to_t.normalized() * moved
					myaw = rotate_toward(myaw, atan2(to_t.x, to_t.z), dt * 4.0)
				else:
					var to_her := claire - mpos
					myaw = rotate_toward(myaw, atan2(to_her.x, to_her.z), dt * 2.0)
				gait = move_toward(gait, 1.0 if moved > 0.0 else 0.0, dt * 3.0)
				phase += moved / 0.5 * PI
				pose = ReplayMannequin.stride(standing, phase, gait)
		var speed := 0.0 if holding else r.speeds[i]
		_frames.append([claire, body_yaw, speed, ly, r.look_pitches[i], mpos, myaw, pose,
				claire.x < staff_box.end.x and claire.x > staff_box.position.x])


func _build_film() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Film"
	_viewport.size = film_resolution
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.positional_shadow_atlas_size = 1024
	add_child(_viewport)
	_film_cam = Camera3D.new()
	_film_cam.fov = film_fov
	_film_cam.near = 0.1
	_film_cam.far = 30.0
	_film_cam.cull_mask = 0xFFFFF & ~(PlayerBody.BODY_LAYER | PlayerBody.HEAD_LAYER | Lighter.HAND_LAYER
			| LIVE_LAYER | SCREEN_LAYER | PlanarMirror.MIRROR_LAYER)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.85)
	env.ambient_light_energy = 0.2      # Operation 014: the room reads on the film (was 0.09)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_film_cam.environment = env
	var attrs := CameraAttributesPractical.new()
	attrs.auto_exposure_enabled = false
	_film_cam.attributes = attrs
	_viewport.add_child(_film_cam)
	_film_cam.current = true
	_film_cam.look_at_from_position(shot_a[0], shot_a[1], Vector3.UP)
	# a light only the film's actors receive, from the camera's side
	var key := OmniLight3D.new()
	key.light_cull_mask = REPLAY_LAYER
	key.omni_range = 9.0
	key.light_energy = 2.6              # Operation 014: was 1.8
	key.light_color = Color(1.0, 0.95, 0.88)
	_film_cam.add_child(key)
	_claire = ReplayClaire.new()
	_claire.name = "ReplayClaire"
	add_child(_claire)
	_claire.set_layers(REPLAY_LAYER)
	_dummy = ReplayMannequin.new(crumpled_variant)
	_dummy.name = "ReplayMannequin"
	add_child(_dummy)
	_dummy.set_layers(REPLAY_LAYER)
	# no camera but the film's draws the replay; the film's camera draws no live mannequin
	var main_cam := get_viewport().get_camera_3d()
	if main_cam:
		main_cam.cull_mask &= ~REPLAY_LAYER
	for m in get_tree().get_nodes_in_group(PlanarMirror.GROUP):
		var mc = m.get("mirror_camera")
		if mc is Camera3D:
			(mc as Camera3D).cull_mask &= ~REPLAY_LAYER
	for m in get_tree().get_nodes_in_group(Mannequin.GROUP):
		_to_layer(m, LIVE_LAYER)
	# the picture on the wall
	_screen = MeshInstance3D.new()
	_screen.name = "Projection"
	var q := QuadMesh.new()
	q.size = screen_size
	_screen.mesh = q
	_screen.layers = SCREEN_LAYER
	_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = FILM_SHADER
	_screen_mat.set_shader_parameter("frame", _viewport.get_texture())
	_screen_mat.set_shader_parameter("seed", randf() * 100.0)
	_screen_mat.set_shader_parameter("frame_rate", film_fps)
	_screen_mat.set_shader_parameter("fade", 0.0)
	_screen.material_override = _screen_mat
	add_child(_screen)
	_screen.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), screen_centre)
	# the beam: warm, flickering, through the dust
	_beam = SpotLight3D.new()
	_beam.name = "Beam"
	_beam.light_color = Color(1.0, 0.9, 0.72)
	_beam.light_energy = 0.0
	var lens := model.get_node("Lens") as Node3D
	var throw := lens.global_position.distance_to(screen_centre)
	_beam.spot_range = throw + 0.6
	_beam.spot_angle = rad_to_deg(atan2(screen_size.x * 0.5, throw))
	_beam.spot_attenuation = 0.4
	_beam.shadow_enabled = true
	_beam.light_volumetric_fog_energy = 3.0
	_beam.light_cull_mask = 0xFFFFF & ~(REPLAY_LAYER | SCREEN_LAYER)
	lens.add_child(_beam)
	_beam.look_at(screen_centre, Vector3.UP)
	_beam_cone = MeshInstance3D.new()
	_beam_cone.name = "BeamCone"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.025
	cone.bottom_radius = (screen_size.x + screen_size.y) * 0.25
	cone.height = throw
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_beam_cone.mesh = cone
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://src/projector/beam_cone.gdshader")
	_beam_cone.material_override = cm
	_beam_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_cone.layers = 1
	_beam.add_child(_beam_cone)
	# the cylinder's +Y (its narrow top) towards the lens, its length along the beam (-Z)
	_beam_cone.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -throw * 0.5))
	_beam_cone.visible = false
	_film_t = 0.0
	_frame_acc = 1.0
	_show(0.0, 0.0)


func _teardown_film() -> void:
	_beam_cone = null
	for n in [_viewport, _claire, _dummy, _screen, _beam]:
		if n and is_instance_valid(n):
			(n as Node).queue_free()
	_viewport = null
	_claire = null
	_dummy = null
	_screen = null
	_screen_mat = null
	_beam = null
	_frames.clear()
