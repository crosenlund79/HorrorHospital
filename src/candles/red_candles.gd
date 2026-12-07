class_name RedCandles
extends Encounter
## Operation 011 (C003): the red candles, a slow build across the session.
##
## 1. After Claire has been exploring for a while, a single lit red candle stands in a
##    room she is not in, placed while nobody can see that spot. She finds it.
## 2. Some minutes after she has found it, another, lit, in a different room.
## 3. On the next elevator journey after that (never one on which the black hands stop
##    the car: [signal Elevator.journey_started] says so), the car's lamp sags, and a lit
##    candle is standing on the floor that was not there a moment ago. Later, one by one,
##    four more candles fall onto the floor, each landing upright, dead still, with the
##    impact of a block of concrete (deliberately far too heavy: the car shudders, the
##    lamp stutters lower with every one). Silence. Then they light, one after another,
##    in the order a pentagram is drawn, the lamp dies, and a faint sooty star shows on
##    the floor between them. The doors stay shut until the last has caught.
## The sequence is the encounter's [method run]; stages 1 and 2 are placement only.
## Timing, light and sound do the work: nothing leaps at the camera.

const WARD_SPOTS := [
	["Ward", Vector3(-2.6, 0, -4.7)], ["Ward", Vector3(-6.0, 0, -2.5)], ["RoomA", Vector3(2.4, 0, -4.4)],
	["RoomB", Vector3(6.5, 0, -2.7)], ["Nurses", Vector3(-1.5, 0, 3.7)], ["Bathroom", Vector3(2.9, 0, 2.15)],
	["Staff", Vector3(-6.1, 0, 3.0)],
	# Operation 012: the children's ward
	["CWDorm", Vector3(-12.8, 0, -4.4)], ["CWPlay", Vector3(-22.4, 0, -5.2)], ["CWObs", Vector3(-18.6, 0, -2.4)],
	["CWSide1", Vector3(-13.2, 0, 3.3)], ["CWStore", Vector3(-22.6, 0, 1.9)], ["CWBath", Vector3(-10.2, 0, 2.1)],
]
## Basement spots (world), used when Claire is down there at the time.
const BASEMENT_SPOTS := [["Boiler", Vector3(-3.4, -14.4, 3.2)], ["Storage", Vector3(-10.6, -14.4, 2.6)],
	["Lobby", Vector3(4.3, -14.4, 0.3)]]
const ROOMS := {
	"Ward": AABB(Vector3(-8.0, -0.5, -6.6), Vector3(7.9, 3.5, 5.35)),
	"RoomA": AABB(Vector3(0.075, -0.5, -6.6), Vector3(3.9, 3.5, 5.35)),
	"RoomB": AABB(Vector3(4.15, -0.5, -6.6), Vector3(3.85, 3.5, 5.35)),
	"Nurses": AABB(Vector3(-4.0, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"Bathroom": AABB(Vector3(0.075, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"Staff": AABB(Vector3(-8.0, -0.5, 1.25), Vector3(3.85, 3.5, 3.35)),
	"CWCorridor": AABB(Vector3(-24.0, -0.5, -1.1), Vector3(15.6, 3.5, 2.2)),
	"CWDorm": AABB(Vector3(-16.9, -0.5, -6.6), Vector3(8.5, 3.5, 5.35)),
	"CWObs": AABB(Vector3(-19.4, -0.5, -6.6), Vector3(2.35, 3.5, 5.35)),
	"CWPlay": AABB(Vector3(-24.0, -0.5, -6.6), Vector3(4.45, 3.5, 5.35)),
	"CWBath": AABB(Vector3(-12.3, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"CWSide1": AABB(Vector3(-15.2, -0.5, 1.25), Vector3(2.75, 3.5, 3.35)),
	"CWSide2": AABB(Vector3(-18.1, -0.5, 1.25), Vector3(2.75, 3.5, 3.35)),
	"CWSide3": AABB(Vector3(-21.0, -0.5, 1.25), Vector3(2.75, 3.5, 3.35)),
	"CWStore": AABB(Vector3(-24.0, -0.5, 1.25), Vector3(2.85, 3.5, 3.35)),
}
## Pentagram in the car (car-local floor): centre range and radius.
const STAR_RADIUS := 0.6
const STAR_SHADER := preload("res://src/candles/pentagram.gdshader")

## 0 nothing yet, 1 first candle placed, 2 found, 3 second placed, 4 found (the next
## journey runs the sequence), 5 done.
var stage := 0
## Seconds of exploration before the first candle, and after finding it, the second.
var first_after := 110.0
var second_after := 170.0
## Developer tools: the next journey runs the sequence whatever the stage.
var force_next := false

var candles: Array[RedCandle] = []
var _explore := 0.0
var _rooms_used: Array[String] = []
var _car_candles: Array[RedCandle] = []
var _star: MeshInstance3D
var _car_dead := false
var _rng := RandomNumberGenerator.new()
var _elevator: Elevator
var _hands_saved := -1.0


func _ready() -> void:
	once = false
	super._ready()
	add_to_group(&"red_candles_encounter")
	_rng.randomize()
	first_after = _rng.randf_range(75.0, 150.0)
	second_after = _rng.randf_range(120.0, 240.0)
	_hook_elevator.call_deferred()


func _hook_elevator() -> void:
	_elevator = Elevator.of(get_tree())
	if _elevator:
		_elevator.journey_started.connect(_on_journey)
		_elevator.arrived.connect(_on_arrived)


func status_text() -> String:
	var names := ["waiting", "first placed", "first found", "second placed", "second found: next journey",
		"done"]
	var s := "Stage: %s" % names[clampi(stage, 0, 5)]
	if stage == 0:
		s += " (in %.0f s of exploring)" % maxf(first_after - _explore, 0.0)
	elif stage == 2:
		s += " (second in %.0f s)" % maxf(second_after - _explore, 0.0)
	if force_next:
		s += " · forced for the next journey"
	return s


func _process(delta: float) -> void:
	var p := ctx.player()
	if p == null:
		return
	if bool(p.get("movement_enabled")) and not running:
		_explore += delta
	match stage:
		0:
			if _explore >= first_after:
				if place_next():
					_explore = 0.0
		1, 3:
			var c := candles[-1] if not candles.is_empty() else null
			if c and is_instance_valid(c) and c.is_visible_in_tree() and _found(c):
				stage += 1
				_explore = 0.0
				Sanity.apply(get_tree(), -3.0)
				var mono := Monologue.of(get_tree())
				if mono:
					mono.cue("candles:first" if stage == 2 else "candles:second")
		2:
			if _explore >= second_after:
				place_next()
	_tidy_car()


func _found(c: Node3D) -> bool:
	var at := c.global_position + Vector3.UP * 0.1
	return ctx.eye().distance_to(at) < 6.0 and ctx.is_seen(PackedVector3Array([at]), 0.0)


## Places the next room candle (stage 0 -> 1, 2 -> 3) somewhere Claire is not and cannot
## see. Returns false when no spot qualifies right now (tried again later).
func place_next() -> bool:
	var p := ctx.player()
	if p == null:
		return false
	var in_basement := p.global_position.y < -3.0
	var spots: Array = BASEMENT_SPOTS if in_basement else WARD_SPOTS
	var here := _room_of(p.global_position)
	var options: Array = []
	for s in spots:
		var room: String = s[0]
		var at: Vector3 = s[1]
		if room == here or _rooms_used.has(room):
			continue
		if ctx.is_seen(PackedVector3Array([at + Vector3.UP * 0.1, at + Vector3.UP * 0.6]), 8.0):
			continue
		options.append(s)
	if options.is_empty():
		return false
	var pick: Array = options[_rng.randi() % options.size()]
	var c := RedCandle.new()
	c.name = "RedCandle%d" % (candles.size() + 1)
	c.height = _rng.randf_range(0.1, 0.14)
	var parent := _level_parent(in_basement)
	parent.add_child(c)
	c.global_position = _surface(pick[1])
	c.rotation.y = _rng.randf() * TAU
	c.light_up(false)
	candles.append(c)
	_rooms_used.append(pick[0])
	stage = 1 if stage == 0 else 3
	return true


## Developer tools: places the next room candle at once, skipping the wait.
func force_stage(n: int) -> void:
	match n:
		1:
			stage = 0
			_rooms_used.clear()
			place_next()
		2:
			stage = 2
			place_next()
		3:
			arm_next_journey()


func _level_parent(basement: bool) -> Node3D:
	var root := owner if owner else get_parent()
	var n := root.get_node_or_null("Basement" if basement else "Room") as Node3D
	return n if n else root as Node3D


func _room_of(at: Vector3) -> String:
	return room_at(at)


## The ward room containing [param at] ("" in the corridor or elsewhere).
static func room_at(at: Vector3) -> String:
	for r in ROOMS:
		if (ROOMS[r] as AABB).has_point(at + Vector3.UP * 0.5):
			return r
	return ""


## The floor (or whatever stands there) under [param at].
func _surface(at: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 0.3, HospitalRoom.WORLD_LAYER)
	var hit := space.intersect_ray(q)
	return (hit["position"] as Vector3) if not hit.is_empty() else at


# ---------------------------------------------------------------- the elevator

func _on_journey(_target: int, with_player: bool, halting: bool) -> void:
	if _hands_saved >= -0.5 and _elevator:
		_elevator.hands_chance_override = _hands_saved
		_hands_saved = -1.0
	if not _car_candles.is_empty():
		_car_dead = true        # last time's star goes out as the car sets off
		for c in _car_candles:
			c.snuff(c != _car_candles[0])
		return
	if halting or not with_player or running or _elevator == null or not _elevator.player_inside():
		return
	if stage != 4 and not force_next:
		return
	force_next = false
	_elevator.hold_doors += 1
	if not start():
		_elevator.hold_doors -= 1


## Developer tools: the next journey runs the candles (and the hands stay away from it).
func arm_next_journey() -> void:
	force_next = true
	if _elevator:
		_hands_saved = _elevator.hands_chance_override
		_elevator.hands_chance_override = 0.0


func _on_arrived(_floor: int) -> void:
	if _elevator and not _car_candles.is_empty() and not _elevator.power:
		# the lamp comes back, weak, as the doors open
		_elevator._lamp_level = 0.55
		_elevator.set_power(true)
		var tw := create_tween()
		tw.tween_interval(6.0)
		tw.tween_property(_elevator, "_lamp_level", 1.0, 8.0)


func run() -> void:
	var e := _elevator
	var car := e.car
	var pts := _star_points(car)
	await ctx.wait(_rng.randf_range(3.5, 5.5))
	# the lamp sags
	var tw := create_tween()
	tw.tween_property(e, "_lamp_level", 0.62, 6.0)
	# 1. a lit candle on the floor, where nobody was looking
	var first: int = await _least_seen(car, pts, 6.0)
	var order := _star_order(first)
	var c0 := _car_candle(car, pts[first])
	c0.light_up(false)
	c0.flame_level = 0.7
	var t := 0.0
	while t < 7.0 and not ctx.is_seen(PackedVector3Array([car.to_global(pts[first] + Vector3.UP * 0.12)]), 0.0):
		await ctx.wait(0.2)
		t += 0.2
	await ctx.wait(_rng.randf_range(3.0, 5.0))
	# 2. four more, dropped one at a time, each far too heavy
	var gaps := [_rng.randf_range(2.0, 3.0), _rng.randf_range(3.5, 4.8), _rng.randf_range(1.0, 1.6)]
	var level := 0.5
	var others := order.slice(1)
	others.shuffle()
	for i in others.size():
		if i > 0:
			await ctx.wait(gaps[i - 1])
		await _drop(car, pts[others[i]], level)
		level -= 0.08
	# 3. nothing; then they light, in the order the star is drawn
	await ctx.wait(_rng.randf_range(2.0, 3.0))
	for i in range(1, order.size()):
		var c := _car_candles[_index_of_point(car, pts[order[i]])]
		c.light_up(true)
		await ctx.wait(_rng.randf_range(0.45, 0.7))
	e.set_power(false)
	_show_star(car, pts)
	ctx.layer("claire_breathing_heavy", {"delay": 0.8})
	Sanity.apply(get_tree(), -8.0)
	await ctx.wait(1.5)
	stage = 5
	e.hold_doors = maxi(e.hold_doors - 1, 0)
	_cue_after_doors()


func _cue_after_doors() -> void:
	var mono := Monologue.of(get_tree())
	if mono == null:
		return
	var t := 0.0
	while _elevator and not _elevator.doors_open() and t < 40.0:
		await ctx.wait(0.25)
		t += 0.25
	await ctx.wait(1.2)
	mono.cue("candles:pentagram")


## The five points (car-local), turned and shifted to keep clear of where Claire stands.
func _star_points(car: Node3D) -> Array[Vector3]:
	var inside: AABB = Elevator.INSIDE
	var feet := car.to_local(ctx.player().global_position)
	var best: Array[Vector3] = []
	var best_d := -1.0
	for cz in [1.45, 1.72, 2.0]:
		for k in 8:
			var base := deg_to_rad(90.0 + k * 9.0)
			var pts: Array[Vector3] = []
			var d := INF
			for i in 5:
				var a := base + TAU * i / 5.0
				var p := Vector3(cos(a) * STAR_RADIUS, 0.0, cz + sin(a) * STAR_RADIUS)
				p.x = clampf(p.x, inside.position.x + 0.12, inside.end.x - 0.12)
				pts.append(p)
				d = minf(d, Vector2(p.x - feet.x, p.z - feet.z).length())
			if d > best_d:
				best_d = d
				best = pts
	return best


func _star_order(first: int) -> Array:
	return [first, (first + 2) % 5, (first + 4) % 5, (first + 1) % 5, (first + 3) % 5]


## The point Claire is least likely to be looking at (waits up to [param timeout] for one
## that is out of sight).
func _least_seen(car: Node3D, pts: Array[Vector3], timeout: float) -> int:
	var t := 0.0
	while t < timeout:
		var idx: Array = range(5)
		idx.shuffle()
		for i in idx:
			if not ctx.is_seen(PackedVector3Array([car.to_global(pts[i] + Vector3.UP * 0.06),
					car.to_global(pts[i] + Vector3.UP * 0.2)]), 10.0):
				return i
		await ctx.wait(0.25)
		t += 0.25
	# all in view: the one furthest behind her gaze
	var fwd := -ctx.player().global_basis.z
	var worst := 0
	var worst_dot := INF
	for i in 5:
		var dir := (car.to_global(pts[i]) - ctx.eye()).normalized()
		if dir.dot(fwd) < worst_dot:
			worst_dot = dir.dot(fwd)
			worst = i
	return worst


func _car_candle(car: Node3D, at: Vector3) -> RedCandle:
	var c := RedCandle.new()
	c.name = "CarCandle%d" % _car_candles.size()
	c.height = _rng.randf_range(0.11, 0.14)
	c.draft = 0.45
	car.add_child(c)
	c.position = at
	c.rotation.y = _rng.randf() * TAU
	_car_candles.append(c)
	return c


func _index_of_point(car: Node3D, at: Vector3) -> int:
	for i in _car_candles.size():
		if Vector2(_car_candles[i].position.x - at.x, _car_candles[i].position.z - at.z).length() < 0.01:
			return i
	return 0


## One candle falls from just under the car's ceiling and lands upright, dead still.
func _drop(car: Node3D, at: Vector3, lamp_to: float) -> void:
	var top := Elevator.INSIDE.end.y - 0.35
	var waited := 0.0
	while waited < 3.0 and ctx.is_seen(PackedVector3Array([car.to_global(at + Vector3.UP * top)]), 4.0):
		await ctx.wait(0.2)
		waited += 0.2
	var c := _car_candle(car, at + Vector3.UP * top)
	var fall := sqrt(2.0 * top / 9.81)
	var tw := create_tween()
	tw.tween_property(c, "position:y", at.y, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	c.position = at
	ctx.sound("cnd_heavy_impact", car.to_global(at + Vector3.UP * 0.05))
	ctx.sound("cnd_impact_sub", car.to_global(at + Vector3.UP * 0.05))
	Rumble.pulse(0.6, 1.0, 0.45)
	_dust(car, at)
	var p := ctx.player()
	if p:
		var jt := p.create_tween()
		jt.tween_property(p, "look_offset", Vector2(_rng.randf_range(-0.01, 0.01), -0.022), 0.05)
		jt.tween_property(p, "look_offset", Vector2.ZERO, 0.5)
	var e := _elevator
	e._flicker = 0.15
	e._lamp_level = maxf(lamp_to, 0.12)


func _dust(car: Node3D, at: Vector3) -> void:
	var d := CPUParticles3D.new()
	d.one_shot = true
	d.amount = maxi(6, int(28 * GraphicsSettings.particle_scale()))
	d.lifetime = 1.6
	d.explosiveness = 0.95
	d.direction = Vector3.UP
	d.spread = 80.0
	d.initial_velocity_min = 0.15
	d.initial_velocity_max = 0.55
	d.gravity = Vector3(0, -0.25, 0)
	d.damping_min = 0.8
	d.damping_max = 1.4
	d.scale_amount_min = 0.5
	d.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.52, 0.48, 0.35)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	q.material = m
	d.mesh = q
	car.add_child(d)
	d.position = at + Vector3.UP * 0.02
	d.emitting = true
	get_tree().create_timer(2.5).timeout.connect(d.queue_free)


func _show_star(car: Node3D, pts: Array[Vector3]) -> void:
	_star = MeshInstance3D.new()
	_star.name = "Pentagram"
	var q := PlaneMesh.new()
	q.size = Vector2(STAR_RADIUS * 2.4, STAR_RADIUS * 2.4)
	_star.mesh = q
	var m := ShaderMaterial.new()
	m.shader = STAR_SHADER
	var centre := Vector3.ZERO
	for p in pts:
		centre += p
	centre /= 5.0
	var rel := PackedVector2Array()
	for p in pts:
		rel.append(Vector2(p.x - centre.x, p.z - centre.z) / (STAR_RADIUS * 2.4) + Vector2(0.5, 0.5))
	m.set_shader_parameter("points", rel)
	m.set_shader_parameter("fade", 0.0)
	_star.material_override = m
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(_star)
	_star.position = centre + Vector3.UP * 0.008
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("fade", v), 0.0, 1.0, 4.0)


## Last journey's candles are gone once Claire is out of the car and not looking (or,
## if she rode again, once the flames are out and she looks away).
func _tidy_car() -> void:
	if _car_candles.is_empty() or running or _elevator == null:
		return
	var inside := _elevator.player_inside()
	if inside and not _car_dead:
		return
	var pts := PackedVector3Array()
	for c in _car_candles:
		if is_instance_valid(c):
			pts.append(c.global_position + Vector3.UP * 0.1)
	if ctx.is_seen(pts, 6.0):
		return
	for c in _car_candles:
		if is_instance_valid(c):
			c.queue_free()
	_car_candles.clear()
	if _star:
		_star.queue_free()
		_star = null
	_car_dead = false
