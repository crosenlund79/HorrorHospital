class_name CarnivalWindowEncounter
extends Encounter
## The Carnival Window. In the shared ward, carnival lights glow far out in the dark beyond
## one window (a ferris wheel, a big top with a garland of warm bulbs between its two king
## poles, strings of coloured bulbs fading in and out one by one), with warped, distant
## fairground music; both grow as the player comes closer. At the window the lights go out
## at once and the music dies with them; a red balloon hangs out there for a few seconds.
##
## Then the fair is only heard: a distant crowd, faint circus music, now and then children
## laughing and, rarely, a clown, all far out beyond the glass, innocent at first. When
## the player heads for the doorway to leave, something taps the glass behind them with a
## claw, and again, harder. Whether they turn round or not, when they cross the doorway a
## bloodied mannequin with a clown's red nose swings up from the corridor floor beside the
## left of the doorway, rigid as a board on a hinge, its face to theirs, laughing, and
## crumbles to dust and ash on the draught. Then only the hospital is left.
##
## Every exported value can be overridden for playtesting, without rebuilding, in
## custom/tuning/carnival_window.cfg (section [carnival_window], key = property name),
## read when the encounter starts. If the player walks away before reaching the window,
## everything fades and the encounter can begin again later.

## Centre of the window's glass (world) and the direction out of the building.
@export var window_centre := Vector3(-5.9, 1.7, -6.82)
@export var outward := Vector3(0, 0, -1)
## Where the player counts as "at the window" (horizontal distance to the glass centre).
@export var near_distance := 1.45
## Distance at which the lights begin to grow, and their faint level from afar.
@export var far_distance := 7.0
@export var far_level := 0.14
## The player gives up when further than this for [member give_up_after] seconds.
@export var give_up_distance := 9.0
@export var give_up_after := 25.0
## How far out the carnival lights card is drawn (it looks the same at any distance; it
## must stay in front of the storm's sky-flash plane 31 m beyond this window).
@export var lights_distance := 28.0

@export_group("Residual carnival")
## Distance of the fair's sounds beyond the window (metres, min..max).
@export var residual_distance := Vector2(26.0, 36.0)
@export var residual_fade_in := 9.0
## Gain of each layer relative to its level in the audio director (dB).
@export var ambience_gain_db := 0.0
@export var music_gain_db := 0.0
@export var children_gain_db := 0.0
@export var clown_gain_db := 0.0
## Slow, independent drift of each layer, as if the wind carried it (± dB).
@export var wind_drift_db := 3.0
## How long one stretch of music plays, and the silence between stretches (seconds).
@export var music_play := Vector2(22.0, 48.0)
@export var music_gap := Vector2(3.0, 14.0)
## Seconds between children's laughs.
@export var children_interval := Vector2(8.0, 22.0)
## The first distant clown laugh, then the interval between them, which shortens to
## [member clown_interval_late] over [member unease_seconds].
@export var clown_first := Vector2(18.0, 32.0)
@export var clown_interval := Vector2(24.0, 46.0)
@export var clown_interval_late := Vector2(11.0, 24.0)
@export var unease_seconds := 100.0
## Over [member unease_seconds] the music sags a little and its warble widens.
@export var music_sag := 0.015
@export var music_warble := 0.01
## The fair falls silent while the player is further than this from the window.
@export var residual_leave_distance := 16.0

@export_group("Doorway")
## The ward's doorway (floor centre of the opening) and the direction out of the ward.
@export var doorway_centre := Vector3(-3.9, 0.0, -1.18)
@export var doorway_out := Vector3(0, 0, 1)
@export var doorway_half_width := 0.7
## The taps begin when the player, inside the ward and facing the doorway (within
## [member approach_cone_deg]), comes this close to it.
@export var approach_distance := 3.3
@export var approach_cone_deg := 65.0
## Seconds between the first and the second tap, and after the second before the scare
## may happen.
@export var tap_interval := 1.4
@export var tap_settle := 0.5
## The player "turned round" when the window came within this angle of their view.
@export var turned_cone_deg := 50.0
## The scare fires while the player faces out of the doorway (within [member face_cone_deg])
## and their eyes are this deep inside the ward or less (turned round / ignored the taps),
## or up to [member cross_depth_out] past the threshold.
@export var turned_depth_in := 1.2
@export var ignored_depth_in := 0.55
@export var cross_depth_out := 0.35
@export var face_cone_deg := 50.0

@export_group("Scare")
## Which mannequin's figure ("male" or "female"; the other is used when that one is in view).
@export var scare_variant := "male"
## The pivot (between the ankles) lies on the corridor floor beside the left edge of the
## doorway and may slide along the wall by [member pivot_slide] metres to reach the face.
@export var pivot_start := Vector3(-3.26, 0.08, -0.97)
@export var pivot_wall_dir := Vector3(1, 0, 0)
@export var pivot_slide := Vector2(-0.75, 0.6)
## Distance from the player's eyes to the figure's nose tip at its closest, and where the
## violent swing lands before it creeps the rest of the way in.
@export var closest_gap := 0.14
@export var land_gap := 0.3
@export var swing_time := 0.16
@export var creep_time := 0.74
## Never closer than this to the eyes (it backs off along its arc if the player walks in).
@export var min_gap := 0.09
## Neck tilt limits (degrees; positive nods down).
@export var neck_limits := Vector2(-35.0, 25.0)
## A slight rigid tremor while it laughs (degrees).
@export var tremor_deg := 0.35
## The emergence sound starts this far into its file (its impact is 0.54 s in).
@export var emergence_from := 0.5
@export var emergence_gain_db := 0.0
## Laugh (or, experimentally, the horn) at the figure's nose; level of the built stream.
@export var use_horn := false
@export var laugh_gain_db := -3.0
## Crumbling time, the draught that carries the dust (m/s²), and the disintegration sound.
@export var disintegrate_seconds := 1.7
@export var ash_wind := Vector3(0.55, 0.22, 0.3)
@export var disintegration_from := 0.17
@export var disintegration_gain_db := 0.0
## Silence after the dust has gone before the encounter ends.
@export var silence_after := 2.5
## The hidden ward mannequin returns no sooner than this, unseen and this far away.
@export var restore_after := 45.0
@export var restore_distance := 6.0

@export_group("Laugh envelope")
## See [LaughEnvelope]; negative escalate_at / cut_at derive them from the recording.
@export var laugh_repeats := 3
@export var laugh_period := 0.47
@export var laugh_floor_db := -11.0
@export var laugh_mid_db := -8.0
@export var laugh_escalate_at := -1.0
@export var laugh_escalate_time := 0.15
@export var laugh_cut_at := -1.0
@export var laugh_ceiling_db := -1.0
@export_group("")

const LIGHT_COLOURS := [Color(1.0, 0.25, 0.18), Color(1.0, 0.72, 0.25), Color(0.3, 0.55, 1.0),
		Color(0.45, 1.0, 0.45), Color(1.0, 0.35, 0.85)]
const TUNING_FILE := "tuning/carnival_window.cfg"
const TUNING_SECTION := "carnival_window"

var _level := 0.0
var _root: Node3D
var _glow: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _music: SpatialEmitter
var _music_db := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()

# residual fair
var _residual := false
var _res_time := 0.0
var _res_gain := 0.0
var _amb: SpatialEmitter
var _mus: SpatialEmitter
var _mus_index := 0
var _mus_left := 0.0
var _mus_wait := 0.0
var _mus_fade := 0.0
var _child_wait := 0.0
var _clown_wait := 0.0
var _shots: Array[SpatialEmitter] = []
var _state_held := true

# doorway and scare (state is readable by tests)
var phase := "idle"           ## idle, window, residual, tapped, armed, scare, done
var turned := false
var fired_path := ""          ## "turned" or "ignored" once the scare fired
var _tap1_time := -1.0
var _tap2_time := -1.0
var _clock := 0.0
var figure: CarnivalScareFigure
var _plan: Dictionary = {}
var _scare_t := -1.0
var _s_land := 0.9
var _laugh: LaughEnvelope
var _laugh_start := 0.0
var _laugh_emitter: SpatialEmitter
var _cut_done := false
var _hidden_live: Node3D
var _live_home: Array = []
var scare_closest_gap := INF   ## smallest nose-to-eyes distance reached (for checks)


func run() -> void:
	_rng.randomize()
	_load_tuning()
	phase = "window"
	# never on top of another encounter
	var ad := ctx.audio()
	while ad and ad.active_encounter_count() > 1:
		await ctx.wait(1.0)
	_build()
	var out_far := window_centre + outward * 13.0 + Vector3(3.0, -0.4, 0)
	_music = ctx.loop("enc_carnival_distant", out_far, {"steam": "exterior"})
	if _music:
		_music_db = _music.volume_db
	var reached := false
	var away := 0.0
	while true:
		var d := _player_distance()
		var target := far_level + (1.0 - far_level) * smoothstep(far_distance, near_distance + 0.3, d)
		_level = move_toward(_level, target, 0.2 * 0.35)
		_apply_level()
		if d <= near_distance and _level > 0.85:
			reached = true
			break
		away = away + 0.2 if d > give_up_distance else 0.0
		if away > give_up_after:
			break
		await ctx.wait(0.2)
	if not reached:
		# the player left: the lights fade away and the encounter may come again
		await _fade_level(0.0, 4.0)
		_teardown()
		phase = "idle"
		runs = 0
		for t in triggers():
			(t as EventTrigger).enabled = true
		return
	await ctx.wait(1.4)
	# --- out: lights and music die at once
	_level = 0.0
	_apply_level()
	if _music:
		var p := _music.get_steam_player()
		if p and p.playing:
			p.create_tween().tween_property(p, "pitch_scale", 0.35, 0.22)
		ctx.release(_music, 0.25)
		_music = null
	var balloon := _make_balloon()
	ctx.sound("amb_child_laughter", window_centre + outward * 14.0 + Vector3(-5.0, -0.5, 0), {"delay": 1.3, "steam": "exterior"})
	await ctx.wait(3.6)
	# the balloon drifts back into the dark; the night is ordinary again... almost
	var tw := balloon.create_tween()
	tw.tween_property(balloon, "opacity", 0.0, 2.5)
	tw.tween_callback(balloon.queue_free)
	if _root:
		_root.queue_free()
		_root = null
		_lights.clear()
		_glow = null
	await ctx.wait(2.0)
	# --- what is left of the fair, heard through the glass, until the player leaves
	_start_residual()
	phase = "residual"
	await _wait_for_scare()
	await _scare()
	phase = "done"
	await ctx.wait(silence_after)
	_restore_live_later()


# ---------------------------------------------------------------- residual fair

func _start_residual() -> void:
	_residual = true
	_res_time = 0.0
	_res_gain = 0.0
	_amb = ctx.loop("carnival_ambience_loop", _far_point(0.2, 3.0, -1.5), {"steam": "exterior", "volume_db": -80.0})
	_mus_index = _rng.randi_range(0, 1)
	_mus_wait = _rng.randf_range(2.0, 6.0)
	_child_wait = _rng.randf_range(children_interval.x * 0.5, children_interval.y * 0.6)
	_clown_wait = _rng.randf_range(clown_first.x, clown_first.y)


## A point out in the dark beyond the window: [param f] 0..1 between the near and far
## residual distance, [param side] metres to the side, [param up] metres up.
func _far_point(f: float, side: float, up: float) -> Vector3:
	var s := Vector3(-outward.z, 0, outward.x)
	return window_centre + outward * lerpf(residual_distance.x, residual_distance.y, f) + s * side + Vector3(0, up, 0)


func _residual_tick(dt: float) -> void:
	if not _residual:
		return
	var far := _player_distance() > residual_leave_distance
	_res_gain = move_toward(_res_gain, 0.0 if far else 1.0, dt / (3.0 if far else maxf(residual_fade_in, 0.1)))
	_res_time += dt
	var u := clampf(_res_time / maxf(unease_seconds, 1.0), 0.0, 1.0)
	var fade_db := linear_to_db(maxf(_res_gain, 0.0001))
	if _amb:
		_amb.set_volume(AudioDirector.level("carnival_ambience_loop")[0] + ambience_gain_db + fade_db + _drift(0.0))
	# music: stretches of one tune or the other from somewhere in it, never across its end
	if _mus:
		_mus_left -= dt
		_mus_fade = move_toward(_mus_fade, 0.0 if _mus_left < 3.0 else 1.0, dt / 3.0)
		_mus.set_volume(AudioDirector.level("carnival_music_loop")[0] + music_gain_db + fade_db + _drift(7.0)
				+ linear_to_db(maxf(_mus_fade, 0.0001)))
		var pitch := 1.0 - music_sag * u + (0.004 + music_warble * u) * sin(_clock * 1.3 + 0.4) * sin(_clock * 0.31)
		for q in [_mus.get_steam_player(), _mus.get_native_player()]:
			if q is AudioStreamPlayer3D:
				(q as AudioStreamPlayer3D).pitch_scale = pitch
		if _mus_left <= 0.0:
			_kill(_mus)
			_mus = null
			_mus_wait = _rng.randf_range(music_gap.x, music_gap.y)
	elif not far:
		_mus_wait -= dt
		if _mus_wait <= 0.0:
			_start_music()
	if far:
		return
	_child_wait -= dt
	if _child_wait <= 0.0:
		_child_wait = _rng.randf_range(children_interval.x, children_interval.y)
		_shot("carnival_laughter_children", _far_point(_rng.randf(), _rng.randf_range(-12.0, 12.0), -1.5),
				children_gain_db + fade_db)
	_clown_wait -= dt
	if _clown_wait <= 0.0:
		var lo := lerpf(clown_interval.x, clown_interval_late.x, u)
		var hi := lerpf(clown_interval.y, clown_interval_late.y, u)
		_clown_wait = _rng.randf_range(lo, hi)
		_shot("carnival_laughter_clown_distant", _far_point(_rng.randf_range(0.4, 1.0), _rng.randf_range(-9.0, 9.0), -1.0),
				clown_gain_db + fade_db)


func _start_music() -> void:
	var n := "carnival_music_loop_%d" % (_mus_index + 1)
	_mus_index = 1 - _mus_index
	var e := ctx.loop(n, _far_point(_rng.randf_range(0.3, 0.8), _rng.randf_range(-7.0, 7.0), -1.0),
			{"steam": "exterior", "volume_db": -80.0})
	if e == null:
		# the numbered file is missing (renamed by the user): the whole set as one sound
		e = ctx.loop("carnival_music_loop", _far_point(0.5, 0.0, -1.0), {"steam": "exterior", "volume_db": -80.0})
	if e == null:
		_mus_wait = 30.0
		return
	var length := 30.0
	var s := e.get_steam_player()
	var st: AudioStream = (s.stream if s else e.get_native_player().stream)
	if st:
		length = st.get_length()
	var play := minf(_rng.randf_range(music_play.x, music_play.y), length - 1.0)
	var from := _rng.randf_range(0.0, maxf(length - play - 0.5, 0.0))
	e.play(from)
	_mus = e
	_mus_left = play
	_mus_fade = 0.0


func _shot(sound: String, at: Vector3, gain_db: float) -> void:
	var e := ctx.sound(sound, at, {"steam": "exterior", "gain_db": gain_db + _drift(_rng.randf() * 50.0)})
	if e:
		_shots.append(e)


## Slow gusts: -wind_drift_db..+wind_drift_db, different for each [param seed].
func _drift(seed: float) -> float:
	var x := _clock * 0.11 + seed
	return wind_drift_db * (0.6 * sin(x * 1.7) * sin(x * 0.63 + 1.3) + 0.4 * sin(x * 3.1 + seed * 2.0))


## Everything the fair is playing stops dead.
func _stop_residual() -> void:
	_residual = false
	_kill(_amb)
	_amb = null
	_kill(_mus)
	_mus = null
	for e in _shots:
		_kill(e)
	_shots.clear()


func _kill(e: SpatialEmitter) -> void:
	if e != null and is_instance_valid(e):
		e.stop()
		e.queue_free()


# ---------------------------------------------------------------- the doorway

## Runs the residual fair, the taps and the doorway check until the scare fires.
func _wait_for_scare() -> void:
	var space := get_world_3d().direct_space_state
	while true:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		_clock += dt
		_shots = _shots.filter(func(e): return is_instance_valid(e))
		_residual_tick(dt)
		_hold_state(_player_distance() < residual_leave_distance + 4.0)
		var cam := get_viewport().get_camera_3d()
		if cam == null or ctx.player() == null:
			continue
		var eye := cam.global_position
		var view := -cam.global_basis.z
		var view_h := Vector3(view.x, 0, view.z).normalized()
		var to_door := doorway_centre - Vector3(eye.x, 0, eye.z)
		var depth := (Vector3(eye.x, 0, eye.z) - doorway_centre).dot(doorway_out)
		if phase == "residual":
			if depth < 0.0 and to_door.length() <= approach_distance \
					and rad_to_deg(view_h.angle_to(to_door.normalized())) <= approach_cone_deg:
				_tap(1)
				phase = "tapped"
				# get the figure and the laugh ready now, not at the moment of the scare
				_ensure_figure()
				_prepare_laugh()
			continue
		if phase == "tapped":
			_watch_turn(eye, view)
			if _tap2_time < 0.0 and _clock - _tap1_time >= tap_interval:
				_tap(2)
			if _tap2_time >= 0.0 and _clock - _tap2_time >= tap_settle:
				phase = "armed"
			continue
		# armed: in the doorway, facing out (whether they turned round or not)
		_watch_turn(eye, view)
		var lateral := absf((Vector3(eye.x, 0, eye.z) - doorway_centre).dot(Vector3(-doorway_out.z, 0, doorway_out.x)))
		var depth_in := turned_depth_in if turned else ignored_depth_in
		if depth < -depth_in or depth > cross_depth_out or lateral > doorway_half_width + 0.1:
			continue
		if rad_to_deg(view_h.angle_to(doorway_out)) > face_cone_deg:
			continue
		var plan := _solve(space, eye, view_h)
		if plan.is_empty():
			continue
		_plan = plan
		fired_path = "turned" if turned else "ignored"
		return


func _watch_turn(eye: Vector3, view: Vector3) -> void:
	if not turned and _tap1_time >= 0.0:
		if rad_to_deg(view.angle_to((window_centre - eye).normalized())) <= turned_cone_deg:
			turned = true


func _tap(n: int) -> void:
	var s := Vector3(-outward.z, 0, outward.x)
	var at := window_centre + outward * 0.04 + s * _rng.randf_range(-0.45, 0.45) + Vector3(0, _rng.randf_range(-0.45, 0.4), 0)
	ctx.sound("carnival_window_claw_tap_0%d" % n, at, {"steam": "glass"})
	if n == 1:
		_tap1_time = _clock
	else:
		_tap2_time = _clock


## The encounter keeps the music ducked and the random ambience quiet while the player is
## near the ward; it lets go while they are elsewhere (other events can run meanwhile).
func _hold_state(on: bool) -> void:
	if on == _state_held:
		return
	var ad := ctx.audio()
	if ad:
		ad.encounter_state(on)
	_state_held = on


# ---------------------------------------------------------------- the figure's swing

## Plans the swing for eyes at [param eye] looking along [param view_h]: the pivot on
## the wall line, the neck tilt and the final orientation, or {} when it cannot reach
## the player's face cleanly from the player's left (walls, doors, wrong side).
func _solve(space: PhysicsDirectSpaceState3D, eye: Vector3, view_h: Vector3) -> Dictionary:
	_ensure_figure()
	if figure == null:
		return {}
	var target := eye + view_h * closest_gap
	var wall := pivot_wall_dir.normalized()
	var b := -view_h
	var tilt := 0.0
	var pivot := Vector3.INF
	for i in 4:
		figure.set_neck(tilt)
		var n := figure.nose_tip_local()
		var w := target - pivot_start
		var wd := w.dot(wall)
		var disc := wd * wd - w.length_squared() + n.length_squared()
		if disc < 0.0:
			return {}
		var x := INF
		for r in [wd - sqrt(disc), wd + sqrt(disc)]:
			if r >= pivot_slide.x and r <= pivot_slide.y:
				x = minf(x, r)
		if x == INF:
			return {}
		pivot = pivot_start + wall * x
		var a := target - pivot
		var want := rad_to_deg(a.angle_to(b))
		var have := rad_to_deg(n.angle_to(figure.face_dir_local()))
		var next := clampf(tilt + (want - have), neck_limits.x, neck_limits.y)
		if absf(next - tilt) < 0.2:
			break
		tilt = next
	figure.set_neck(tilt)
	var right := view_h.cross(Vector3.UP)
	if (pivot - eye).dot(right) > -0.05 or (pivot - eye).dot(view_h) < -0.35:
		return {}
	var land := _aim(pivot, target, b)
	var lying := Basis(wall.cross(Vector3.UP), wall, Vector3.UP).orthonormalized()
	# its whole arc must be clear of walls, doors and furniture
	var ex: Array[RID] = []
	var p := ctx.player()
	if p:
		ex.append(p.get_rid())
	var head_l := figure.head_centre_local()
	var nose_l := figure.nose_tip_local()
	for k in 6:
		var s := float(k) / 5.0
		var r := lying.slerp(land, s).orthonormalized()
		for f: float in [0.55, 1.0]:
			var from := pivot + (r * head_l) * 0.12 + Vector3(0, 0.04, 0)
			var tip: Vector3 = head_l if f == 1.0 else nose_l * f
			var to := pivot + r * tip
			var q := PhysicsRayQueryParameters3D.create(from, to, HospitalRoom.WORLD_LAYER, ex)
			q.hit_back_faces = true
			if not space.intersect_ray(q).is_empty():
				return {}
	# and the player must see its face (nothing between)
	var q2 := PhysicsRayQueryParameters3D.create(eye, pivot + land * nose_l, HospitalRoom.WORLD_LAYER, ex)
	if not space.intersect_ray(q2).is_empty():
		return {}
	return {"pivot": pivot, "tilt": tilt, "lying": lying, "land": land, "eye": eye, "view": view_h}


## Orientation that puts the nose at [param target] from [param pivot] with the face
## turned along [param face_to] as nearly as the tilt allows (a rigid frame match).
func _aim(pivot: Vector3, target: Vector3, face_to: Vector3) -> Basis:
	var n := figure.nose_tip_local()
	var f := figure.face_dir_local()
	var e1 := n.normalized()
	var e2 := (f - e1 * f.dot(e1)).normalized()
	var w1 := (target - pivot).normalized()
	var w2 := face_to - w1 * face_to.dot(w1)
	if w2.length() < 0.01:
		w2 = Vector3.UP - w1 * w1.y
	w2 = w2.normalized()
	var local := Basis(e1, e2, e1.cross(e2))
	var world := Basis(w1, w2, w1.cross(w2))
	return (world * local.transposed()).orthonormalized()


func _ensure_figure() -> void:
	if figure != null:
		return
	var v := scare_variant if scare_variant in ["male", "female"] else "male"
	var live := ctx.mannequin(v) as Node3D
	if live and _live_in_view(live):
		var other := "female" if v == "male" else "male"
		var o := ctx.mannequin(other) as Node3D
		if o == null or not _live_in_view(o):
			v = other
	figure = CarnivalScareFigure.new()
	figure.name = "CarnivalScareFigure"
	_scene().add_child(figure)
	figure.build(v)
	figure.global_position = pivot_start


func _live_in_view(m: Node3D) -> bool:
	return ctx.is_seen(PackedVector3Array([m.global_position + Vector3(0, 1.4, 0), m.global_position + Vector3(0, 0.6, 0)]))


# ---------------------------------------------------------------- the scare

func _scare() -> void:
	phase = "scare"
	_hold_state(true)
	_stop_residual()
	_hide_live(figure.variant)
	var pivot: Vector3 = _plan["pivot"]
	figure.global_position = pivot
	figure.lying = _plan["lying"]
	figure.target = _plan["land"]
	figure.set_neck(float(_plan["tilt"]))
	# the violent swing lands short of the face; a slow creep closes the last gap
	var theta := (figure.lying.inverse() * figure.target).get_rotation_quaternion().get_angle()
	var creep := (land_gap - closest_gap) / maxf(figure.nose_tip_local().length(), 0.1)
	_s_land = clampf(1.0 - creep / maxf(theta, 0.01), 0.5, 1.0)
	figure.set_progress(0.0)
	figure.visible = true
	Rumble.pulse(0.45, 0.75, 0.22)
	# the laugh, shaped to peak when the face is closest
	_prepare_laugh()
	var closest_at := swing_time + creep_time
	_laugh_start = closest_at - (_laugh.peak_time if _laugh else 0.0)
	_cut_done = false
	scare_closest_gap = INF
	ctx.sound("carnival_mannequin_emergence", figure.head, {"from": emergence_from, "gain_db": emergence_gain_db})
	_scare_t = 0.0
	var laugh_started := false
	var cut_at := (_laugh_start + _laugh.cut_time) if _laugh else closest_at + 0.6
	while true:
		await get_tree().process_frame
		_scare_t += get_process_delta_time()
		if not laugh_started and _scare_t >= _laugh_start:
			laugh_started = true
			_start_laugh(_scare_t - _laugh_start)
		_pose_figure()
		if _scare_t >= cut_at:
			break
	# --- the cut: silence, and it falls apart
	_cut_done = true
	_scare_t = -1.0
	ctx.sound("carnival_mannequin_disintegration", figure.global_position + figure.global_basis * figure.head_centre_local() * 0.6,
			{"from": disintegration_from, "gain_db": disintegration_gain_db})
	figure.disintegrate(disintegrate_seconds, ash_wind)
	figure = null
	await ctx.wait(disintegrate_seconds + 2.2)


## Builds the shaped laugh (or horn) stream once, ahead of the scare (no hitch then).
func _prepare_laugh() -> void:
	if _laugh != null:
		return
	_laugh = LaughEnvelope.new(LaughEnvelope.HORN_DEFAULTS if use_horn else _laugh_params())
	var src := AssetResolver.shared().get_audio_set("carnival_mannequin_horn" if use_horn else "carnival_mannequin_laugh")
	if src.is_empty() or not _laugh.build(src[0]):
		_laugh = null


func _laugh_params() -> Dictionary:
	return {"repeats": laugh_repeats, "period": laugh_period, "floor_db": laugh_floor_db, "mid_db": laugh_mid_db,
			"escalate_at": laugh_escalate_at, "escalate_time": laugh_escalate_time, "cut_at": laugh_cut_at,
			"ceiling_db": laugh_ceiling_db}


func _start_laugh(late: float) -> void:
	if _laugh == null:
		return
	var ad := ctx.audio()
	if ad == null:
		return
	_laugh_emitter = ad.play_stream_at(_laugh.stream, figure.nose, {"steam": "close", "volume_db": laugh_gain_db, "from": late})
	if _laugh_emitter:
		# no roll-off and no room reverb so close to the face: the envelope is the level
		var nat := _laugh_emitter.get_native_player()
		nat.unit_size = 3.0
		nat.max_db = 0.0
		nat.area_mask = 0


## Places the figure for the current scare time: a violent swing to land_gap, then a slow
## creep to the closest point, and a slight tremor while it laughs; it backs off along its
## arc rather than ever reaching into the player's eyes.
func _pose_figure() -> void:
	var t := _scare_t
	var s := 1.0
	if t < swing_time:
		var k := t / swing_time
		s = _s_land * (1.0 - pow(1.0 - k, 3.0))
	elif t < swing_time + creep_time:
		var k := (t - swing_time) / creep_time
		s = lerpf(_s_land, 1.0, k * k * (3.0 - 2.0 * k))
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.INF
	while s > 0.0 and _too_close(s, eye):
		s -= 0.01
	figure.set_progress(maxf(s, 0.0))
	if t > _laugh_start and tremor_deg > 0.0:
		var a := deg_to_rad(tremor_deg) * sin(t * 113.0) * sin(t * 37.0 + 1.0)
		figure.global_basis = Basis(Vector3(0.3, 1.0, 0.2).normalized(), a) * figure.global_basis
	if cam:
		scare_closest_gap = minf(scare_closest_gap, figure.nose_world_at(figure.progress).distance_to(eye))


func _too_close(s: float, eye: Vector3) -> bool:
	if eye == Vector3.INF:
		return false
	var r := figure.basis_at(s)
	var p := figure.global_position
	if (p + r * figure.nose_tip_local()).distance_to(eye) < min_gap:
		return true
	if (p + r * figure.head_centre_local()).distance_to(eye) < min_gap + 0.11:
		return true
	# the chest and shoulders must not pass through the eyes either
	var h := r * figure.head_centre_local()
	var c := Geometry3D.get_closest_point_to_segment(eye, p, p + h * 0.8)
	return c.distance_to(eye) < 0.2


# ---------------------------------------------------------------- the ward's mannequin

## The figure is that mannequin: the ward's own copy is taken away while it is unseen.
func _hide_live(v: String) -> void:
	var m := ctx.mannequin(v) as Node3D
	if m == null or m.call("is_broken") or _live_in_view(m):
		return
	_live_home = [m.global_position, float(m.get("yaw"))]
	ctx.relocate(m, m.global_position + Vector3(0, -40.0, 0), rad_to_deg(float(m.get("yaw"))), "stand")
	m.visible = false
	_hidden_live = m


func _restore_live_later() -> void:
	var m := _hidden_live
	if m == null:
		return
	_hidden_live = null
	await ctx.wait(restore_after)
	var home: Vector3 = _live_home[0]
	var points := PackedVector3Array([home + Vector3(0, 1.4, 0), home + Vector3(0, 0.6, 0)])
	while is_instance_valid(m):
		var p := ctx.player()
		if p and p.global_position.distance_to(home) >= restore_distance and not ctx.is_seen(points):
			ctx.relocate(m, home, rad_to_deg(float(_live_home[1])), "stand")
			m.visible = true
			ctx.override(m, false)
			return
		await ctx.wait(1.0)


# ---------------------------------------------------------------- tuning

## Applies custom/tuning/carnival_window.cfg (next to the game or in the project), if any.
func _load_tuning() -> void:
	var root := AssetResolver.shared().override_root
	if root.is_empty():
		return
	var cf := ConfigFile.new()
	if cf.load(root.path_join(TUNING_FILE)) != OK or not cf.has_section(TUNING_SECTION):
		return
	var known := {}
	for prop in get_property_list():
		known[prop["name"]] = true
	for key in cf.get_section_keys(TUNING_SECTION):
		if known.has(key):
			set(key, cf.get_value(TUNING_SECTION, key))
			print("CarnivalWindow tuning: %s = %s" % [key, str(get(key))])
		else:
			push_warning("CarnivalWindow tuning: unknown key %s" % key)


# ---------------------------------------------------------------- helpers

func _player_distance() -> float:
	var p := ctx.player()
	if p == null:
		return INF
	return Vector2(p.global_position.x - window_centre.x, p.global_position.z - window_centre.z).length()


func _fade_level(to: float, seconds: float) -> void:
	var steps := maxi(int(seconds / 0.1), 1)
	var from := _level
	for i in steps:
		_level = lerpf(from, to, float(i + 1) / steps)
		_apply_level()
		await ctx.wait(0.1)


func _process(delta: float) -> void:
	if _root == null:
		return
	_t += delta
	# the coloured spill through the window shifts and flickers like the strings of bulbs
	for i in _lights.size():
		var l := _lights[i]
		var c: Color = LIGHT_COLOURS[(i + int(_t * 0.45 + i * 1.7)) % LIGHT_COLOURS.size()]
		l.light_color = l.light_color.lerp(c, 1.0 - exp(-delta * 1.5))
		var flick := 0.8 + 0.2 * sin(_t * (2.1 + i * 0.7) + i)
		l.light_energy = _level * 0.4 * flick
		l.visible = _level > 0.001
	if _glow:
		var mat := _glow.material_override as ShaderMaterial
		mat.set_shader_parameter("level", _level)
		_glow.visible = _level > 0.001
	if _music and _music.is_playing():
		# warped, like an old record on an uneven turntable
		var p := _music.get_steam_player()
		var wob := 0.965 + 0.025 * sin(_t * 1.7) + 0.012 * sin(_t * 0.43 + 1.0)
		for q in [p, _music.get_native_player()]:
			if q is AudioStreamPlayer3D:
				(q as AudioStreamPlayer3D).pitch_scale = wob


func _apply_level() -> void:
	if _music:
		_music.set_volume(_music_db + linear_to_db(maxf(_level, 0.001)) * 0.7)


func _build() -> void:
	_root = Node3D.new()
	_root.name = "CarnivalLights"
	_scene().add_child(_root)
	# far-off lights in the rain: a big card well out in the dark (carnival_glow.gdshader)
	_glow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(46.0, 16.0)
	_glow.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/encounters/carnival_glow.gdshader")
	# drawn after the rain glass (which replaces what is behind it with the refracted
	# opaque scene), so the far lights show through the window
	mat.render_priority = 10
	_glow.material_override = mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_glow)
	# (designed as 46 x 16 m at 38 m; drawn nearer and smaller, the same in view, so it
	# stays in front of the storm's sky-flash plane)
	var k := lights_distance / 38.0
	var at := window_centre + outward * lights_distance + Vector3(3.0, 1.5, 0) * k
	_glow.global_transform = Transform3D(Basis.looking_at(-outward, Vector3.UP, true).scaled(Vector3.ONE * k), at)
	# coloured spill into the room through the window (the frame casts its shadows)
	for i in 3:
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = true
		# colour on the walls, not a glowing fog bank in front of the lights
		l.light_volumetric_fog_energy = 0.12
		l.light_energy = 0.0
		l.light_color = LIGHT_COLOURS[i]
		_root.add_child(l)
		var side := Vector3(-outward.z, 0, outward.x)
		l.global_position = window_centre + outward * 1.6 + side * (i - 1) * 0.9 + Vector3(0, 0.5 + 0.3 * i, 0)
		_lights.append(l)


func _teardown() -> void:
	if _music:
		ctx.release(_music, 0.5)
		_music = null
	if _root:
		_root.queue_free()
		_root = null
	_lights.clear()
	_glow = null


## The scene this encounter belongs to (its owner), where the lights and the balloon go.
func _scene() -> Node:
	return owner if owner else get_tree().current_scene


func _make_balloon() -> Node3D:
	var b := RedBalloon.new()
	b.name = "Balloon"
	_scene().add_child(b)
	var side := Vector3(-outward.z, 0, outward.x)
	# (the balloon's origin is its tied neck; the body rises 0.31 m above it)
	var pos := window_centre + outward * 3.2 + side * 0.35 + Vector3(0, 0.2, 0)
	b.global_position = pos
	# a faint red glow behind it, just enough for a silhouette
	var back := OmniLight3D.new()
	back.light_color = Color(1.0, 0.12, 0.08)
	back.light_energy = 0.35
	back.omni_range = 1.4
	back.position = outward * 0.6 + Vector3(0, 0.35, 0)
	b.add_child(back)
	# and the last of the light from the window side: a cold sheen on the latex
	var sheen := OmniLight3D.new()
	sheen.light_color = Color(0.7, 0.78, 1.0)
	sheen.light_energy = 0.12
	sheen.omni_range = 1.2
	sheen.light_specular = 1.0
	sheen.position = -outward * 0.55 + side * 0.25 + Vector3(0, 0.45, 0)
	b.add_child(sheen)
	# a slow bob on the wind
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "position:y", pos.y + 0.05, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "position:y", pos.y - 0.03, 1.5).set_trans(Tween.TRANS_SINE)
	return b
