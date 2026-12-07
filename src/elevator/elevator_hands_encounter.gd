class_name ElevatorHandsEncounter
extends Encounter
## Operation 005: halfway down, the car screeches to a halt level with an opening in the
## shaft that holds nothing but darkness. Two pitch-black hands hook around the edges of
## the car doors and force them a hand's breadth apart; a sound pours through; the hands
## struggle; the doors slam shut on them, they come apart as black mist, and the car
## goes on down. Whatever owns the hands is never seen.
##
## Started by [Elevator] (see [method run_in]), not by triggers; it may run again on a
## later descent (the elevator rolls the chance).

const GAP_EACH := 0.072
const HAND_Z := 0.252

var elevator: Elevator
var _hands: Array[BlackHand] = []
var _mist: Array[GPUParticles3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	once = false
	super._ready()
	_rng.randomize()


## Runs the encounter for [param e] (the car is already stopped) and waits for its end.
func run_in(e: Elevator) -> void:
	elevator = e
	if not start():
		return
	await finished


func run() -> void:
	var e := elevator
	var car := e.car
	var door_mid := car.to_global(Vector3(0.0, 1.2, 0.26))
	var p := ctx.player()
	# 1. the violent halt (the car has just stopped dead)
	ctx.sound("elev_halt_screech", e.car.to_global(Vector3(0.0, 2.6, 1.7)))
	Rumble.pulse(0.35, 0.7, 0.45)
	e._stop_loops()
	_jolt(p, 0.07)
	ctx.sway_to(0.35, 0.15)
	ctx.layer("claire_gasp")
	e.set_power(false)
	await ctx.wait(0.6)
	ctx.sway_to(0.0, 2.5)
	await ctx.wait(1.6)
	# the lamp stutters back, weak
	e._lamp_level = 0.35
	e.set_power(true)
	await ctx.wait(_rng.randf_range(1.8, 2.6))
	# 2. hands on the door edges, forcing them apart
	_spawn_hands(car)
	ctx.sound("elev_doors_forced", door_mid)
	var music := ctx.layer("mus_encounter_swell")
	for step in [0.25, 0.45, 0.55, 0.8, 1.0]:
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(e.set_car_doors, _gap(e), GAP_EACH * step, _rng.randf_range(0.25, 0.5))
		for h in _hands:
			h.curl = 0.55 + step * 0.35
		await tw.finished
		await ctx.wait(_rng.randf_range(0.15, 0.4))
	ctx.layer("claire_gasp", {"delay": 0.1})
	# 3. darkness beyond, and the sound pouring through
	ctx.sound("enc_beyond_doors", car.to_global(Vector3(0.0, 1.3, -0.4)))
	# 4. the struggle
	for h in _hands:
		h.tremor = 0.7
	var t := 0.0
	var next_strain := 0.4
	while t < 6.0:
		var dt := get_process_delta_time()
		t += dt
		e.set_car_doors(GAP_EACH + sin(t * 23.0) * 0.004 + (_rng.randf() - 0.5) * 0.003)
		if t > next_strain:
			next_strain = t + _rng.randf_range(1.2, 2.2)
			ctx.sound("elev_door_strain", door_mid)
			var h := _hands[_rng.randi_range(0, _hands.size() - 1)]
			var f := _rng.randi_range(0, 3)
			var tw2 := create_tween()
			tw2.tween_method(func(v): h.finger_curl[f] = v, 0.0, _rng.randf_range(-0.5, 0.4), 0.25)
			tw2.tween_method(func(v): h.finger_curl[f] = v, h.finger_curl[f], 0.0, 0.6)
		await get_tree().process_frame
	# 5. the slam
	var slam := create_tween()
	slam.tween_method(e.set_car_doors, _gap(e), 0.0, 0.07)
	await slam.finished
	ctx.sound("elev_door_slam_violent", door_mid)
	Rumble.pulse(0.4, 0.8, 0.3)
	_jolt(p, 0.05)
	ctx.layer("claire_gasp", {"delay": 0.05})
	ctx.stop_layer(music, 3.0)
	for h in _hands:
		h.tremor = 1.0
		h.curl = 0.25
	# 6. black mist
	ctx.sound("enc_hands_dissolve", door_mid)
	_start_mist()
	var d := create_tween()
	d.tween_method(_set_dissolve, 0.0, 1.0, 2.2)
	await d.finished
	for h in _hands:
		h.queue_free()
	_hands.clear()
	await ctx.wait(1.6)
	for m in _mist:
		m.emitting = false
	# 7. power back, machinery restarts
	e._lamp_level = 1.0
	ctx.sound("elev_restart", e.car.to_global(Vector3(0.0, 2.6, 1.7)))
	await ctx.wait(2.8)
	_cleanup_later()


func _gap(e: Elevator) -> float:
	var d: Node3D = e._car_doors[1]
	return d.position.x - e._car_door_x[1] if d else 0.0


func _jolt(p: FirstPersonPlayer, amount: float) -> void:
	if p == null:
		return
	var tw := p.create_tween()
	tw.tween_property(p, "look_offset", Vector2(_rng.randf_range(-0.3, 0.3) * amount, -amount), 0.05)
	tw.tween_property(p, "look_offset", Vector2(0.0, amount * 0.3), 0.18)
	tw.tween_property(p, "look_offset", Vector2.ZERO, 0.6)


func _spawn_hands(car: Node3D) -> void:
	for side in [1.0, -1.0]:
		var h := BlackHand.new()
		h.name = "BlackHand" + ("L" if side > 0 else "R")
		h.side = side
		var y := 1.27 if side > 0 else 1.02
		h.position = Vector3(-side * 0.052, y + _rng.randf_range(-0.05, 0.05), HAND_Z)
		h.rotation = Vector3(_rng.randf_range(-0.12, 0.12), 0.0, _rng.randf_range(-0.1, 0.1))
		h.curl = 0.3
		car.add_child(h)
		_hands.append(h)
		var tw := h.create_tween()
		h.position.z -= 0.08
		tw.tween_property(h, "position:z", HAND_Z, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_dissolve(v: float) -> void:
	for h in _hands:
		h.dissolve = v


func _start_mist() -> void:
	for h in _hands:
		var m := GPUParticles3D.new()
		m.name = "Mist"
		m.amount = maxi(12, int(90 * GraphicsSettings.particle_scale()))
		m.lifetime = 2.8
		m.explosiveness = 0.15
		m.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.05, 0.07, 0.06)
		pm.direction = Vector3(0, 0.3, 1)
		pm.spread = 70.0
		pm.initial_velocity_min = 0.03
		pm.initial_velocity_max = 0.16
		pm.gravity = Vector3(0, -0.04, 0)
		pm.damping_min = 0.05
		pm.damping_max = 0.12
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.3))
		sc.add_point(Vector2(1, 1.6))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.0))
		g.set_color(1, Color(0, 0, 0, 0.0))
		g.add_point(0.15, Color(0.01, 0.01, 0.012, 0.85))
		g.add_point(0.6, Color(0.02, 0.02, 0.022, 0.45))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		pm.color_ramp = gt
		m.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.09)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		var rg := Gradient.new()
		rg.set_color(0, Color(1, 1, 1, 1))
		rg.set_color(1, Color(1, 1, 1, 0))
		var rt := GradientTexture2D.new()
		rt.gradient = rg
		rt.fill = GradientTexture2D.FILL_RADIAL
		rt.fill_from = Vector2(0.5, 0.5)
		rt.fill_to = Vector2(1.0, 0.5)
		rt.width = 64
		rt.height = 64
		mat.albedo_texture = rt
		q.material = mat
		m.draw_pass_1 = q
		add_child(m)
		m.global_position = h.global_position + h.global_basis.z * 0.05
		m.emitting = true
		_mist.append(m)


func _cleanup_later() -> void:
	var mist := _mist.duplicate()
	_mist.clear()
	get_tree().create_timer(4.0, false).timeout.connect(func():
		for m in mist:
			if is_instance_valid(m):
				m.queue_free())
