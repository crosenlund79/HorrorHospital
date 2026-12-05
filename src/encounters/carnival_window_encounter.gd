class_name CarnivalWindowEncounter
extends Encounter
## The Carnival Window (Operation 003). In the shared ward, diffuse coloured carnival
## lights glow far out in the dark beyond one window, with warped, distant fairground
## music; both grow as the player comes closer. At the window the lights go out at once
## and the music dies with them. A faint red balloon hangs out there for a few seconds,
## far-off laughter, then the night is ordinary again. When the player turns round, a
## mannequin shoots up out of the floor behind them: mechanical rise, clown horn, clown
## laughter. If the player walks away before reaching the window, everything fades and
## the encounter can begin again later.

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
## Room bounds (x min, z min, x max, z max) for placing the rising mannequin.
@export var room_rect := Rect2(-7.75, -6.25, 6.35, 4.5)

const LIGHT_COLOURS := [Color(1.0, 0.25, 0.18), Color(1.0, 0.72, 0.25), Color(0.3, 0.55, 1.0),
		Color(0.45, 1.0, 0.45), Color(1.0, 0.35, 0.85)]

var _level := 0.0
var _root: Node3D
var _glow: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _music: SpatialEmitter
var _music_db := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func run() -> void:
	_rng.randomize()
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
	# --- the mannequin waits under the floor behind the player
	var m := _pick_mannequin()
	var spot := _rise_spot()
	var home := Transform3D()
	if m:
		home = Transform3D(Basis(Vector3.UP, float(m.get("yaw"))), m.global_position)
	if m and spot != Vector3.INF:
		var face := ctx.eye() - spot
		ctx.relocate(m, spot + Vector3(0, -2.1, 0), rad_to_deg(atan2(face.x, face.z)), "stand")
	await ctx.wait(3.6)
	# the balloon drifts back into the dark; the night is ordinary again
	var tw := balloon.create_tween()
	tw.tween_property(balloon, "transparency", 1.0, 2.5)
	tw.tween_callback(balloon.queue_free)
	if m == null or spot == Vector3.INF:
		await ctx.wait(3.0)
		_teardown()
		return
	# --- when the player turns round, it shoots up
	var head := spot + Vector3(0, 1.3, 0)
	var waited := 0.0
	while not ctx.is_seen(PackedVector3Array([head, spot + Vector3(0, 0.6, 0)]), -14.0) and waited < 40.0:
		await ctx.wait(0.05)
		waited += 0.05
	if waited >= 40.0:
		# never turned: it sinks away for good and returns to its rounds
		ctx.relocate(m, home.origin, rad_to_deg(home.basis.get_euler().y), "stand")
		ctx.override(m, false)
		_teardown()
		return
	await _rise(m, spot)
	await ctx.wait(6.0)
	await ctx.wait_unseen(PackedVector3Array([head]), 60.0)
	ctx.override(m, false)
	_teardown()


func _rise(m: Node3D, spot: Vector3) -> void:
	var face := ctx.eye() - spot
	m.set("yaw", atan2(face.x, face.z))
	ctx.sound("enc_carnival_rise", spot + Vector3(0, 0.2, 0))
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", spot + Vector3(0, 0.07, 0), 0.17).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "global_position", spot, 0.09).set_trans(Tween.TRANS_SINE)
	await ctx.wait(0.12)
	ctx.pose(m, "stand_arms_out", 0.1)
	ctx.move_part(m, "Head", Vector3(_rng.randf_range(-6, 4), _rng.randf_range(-12, 12), _rng.randf_range(16, 24) * (1 if _rng.randf() < 0.5 else -1)), 0.1)
	await ctx.wait(0.25)
	ctx.sound("enc_clown_horn", spot + Vector3(0, 1.25, 0))
	await ctx.wait(0.55)
	ctx.sound("enc_clown_laughter", spot + Vector3(0, 1.45, 0))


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
	# the coloured lights chase and flicker like strings of bulbs a long way off
	for i in _lights.size():
		var l := _lights[i]
		var c: Color = LIGHT_COLOURS[(i + int(_t * 1.3)) % LIGHT_COLOURS.size()]
		l.light_color = l.light_color.lerp(c, 1.0 - exp(-delta * 3.0))
		var flick := 0.8 + 0.2 * sin(_t * (2.1 + i * 0.7) + i)
		l.light_energy = _level * 0.55 * flick
		l.visible = _level > 0.001
	if _glow:
		var mat := _glow.material_override as ShaderMaterial
		mat.set_shader_parameter("level", _level)
		_glow.visible = _level > 0.001
	if _music and _music.is_playing():
		# warped, like an old record on an uneven turntable
		var p := _music.get_steam_player()
		var wob := 0.965 + 0.025 * sin(_t * 1.7) + 0.012 * sin(_t * 0.43 + 1.0)
		for q in [p, _music.get("_native")]:
			if q is AudioStreamPlayer3D:
				(q as AudioStreamPlayer3D).pitch_scale = wob


func _apply_level() -> void:
	if _music:
		_music.set_volume(_music_db + linear_to_db(maxf(_level, 0.001)) * 0.7)


func _build() -> void:
	_root = Node3D.new()
	_root.name = "CarnivalLights"
	_scene().add_child(_root)
	# far-off, rain-blurred lights: a big soft card well out in the dark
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
	var at := window_centre + outward * 38.0 + Vector3(3.0, 1.5, 0)
	_glow.global_transform = Transform3D(Basis.looking_at(-outward, Vector3.UP, true), at)
	# coloured spill into the room through the window (the frame casts its shadows)
	for i in 3:
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = true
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
	var b := MeshInstance3D.new()
	b.name = "Balloon"
	var s := SphereMesh.new()
	s.radius = 0.15
	s.height = 0.36
	b.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.02, 0.02)
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(0.5, 0.02, 0.02)
	m.emission_energy_multiplier = 0.12
	b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var string := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.002
	c.bottom_radius = 0.002
	c.height = 0.9
	string.mesh = c
	string.position = Vector3(0, -0.62, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.05, 0.05, 0.05)
	string.material_override = sm
	b.add_child(string)
	_scene().add_child(b)
	var side := Vector3(-outward.z, 0, outward.x)
	var pos := window_centre + outward * 3.2 + side * 0.35 + Vector3(0, 0.35, 0)
	b.global_position = pos
	# a faint red glow behind it, just enough for a silhouette
	var back := OmniLight3D.new()
	back.light_color = Color(1.0, 0.12, 0.08)
	back.light_energy = 0.35
	back.omni_range = 1.4
	back.position = outward * 0.6 + Vector3(0, 0.2, 0)
	b.add_child(back)
	# a slow bob on the wind
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "position:y", pos.y + 0.05, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "position:y", pos.y - 0.03, 1.5).set_trans(Tween.TRANS_SINE)
	return b


func _pick_mannequin() -> Node3D:
	var best: Node3D = null
	for v in ["male", "female", "child"]:
		var m := ctx.mannequin(v) as Node3D
		if m == null or m.get("collapsed") or m.get("head_body") != null:
			continue
		var head := m.global_position + Vector3(0, 1.4, 0)
		if ctx.is_seen(PackedVector3Array([head, m.global_position + Vector3(0, 0.6, 0)])):
			continue
		best = m
		break
	return best


## A free spot on the floor behind the player (away from the window), or Vector3.INF.
func _rise_spot() -> Vector3:
	var p := ctx.player()
	if p == null:
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	var back := -outward
	var side := Vector3(-outward.z, 0, outward.x)
	for dist in [1.7, 2.0, 1.45, 2.4]:
		for lat in [0.0, 0.5, -0.5, 0.9, -0.9]:
			var s: Vector3 = p.global_position + back * dist + side * lat
			s.y = 0.0
			if not room_rect.has_point(Vector2(s.x, s.z)):
				continue
			q.transform = Transform3D(Basis(), s + Vector3(0, 0.9, 0))
			if space.intersect_shape(q, 1).is_empty():
				return s
	return Vector3.INF
