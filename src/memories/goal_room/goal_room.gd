extends MemoryModule
## The Goal room (R001; one scene shared by every elevation's Goal memory): the way up to
## the next memory elevation. How it goes up is not this room's choice but the elevation's
## ([member MemoryContext.ascent], from its [ElevationDefinition]): a staircase to walk up,
## a ladder or a rope to climb, or a small cage lift. Reaching the top passes the memory
## with an elevation change of +1. The way out behind Claire abandons it.

const LO := Vector3(-2.6, 0, -3.2)
const HI := Vector3(2.6, 2.8, 2.4)
## The opening in the ceiling (x0, x1, z0, z1) and how high the shaft reaches.
const SHAFT := [-0.75, 0.75, -3.2, 0.0]
const SHAFT_TOP := 7.0

var _climbing := false
var _top_light: OmniLight3D


func _on_begin() -> void:
	MemoryKit.environment(self, Color(0.4, 0.42, 0.5), 0.12, 0.014)
	_shell()
	match String(context.ascent):
		"ladder":
			_ladder()
		"rope":
			_rope()
		"elevator":
			_lift()
		_:
			_stairs()
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, HI.z - 0.2)))
	out.set_intensity(0.5)
	out.entered.connect(abandon)


func _shell() -> void:
	var s := Node3D.new()
	s.name = "Shell"
	add_child(s)
	MemoryKit.box(s, Vector3(0, -0.1, (LO.z + HI.z) * 0.5), Vector3(HI.x - LO.x + 0.32, 0.2, HI.z - LO.z + 0.32), "floor_terrazzo")
	# ceiling round the shaft opening
	var x0: float = SHAFT[0]
	var x1: float = SHAFT[1]
	var z1: float = SHAFT[3]
	var cy := HI.y + 0.1
	MemoryKit.box(s, Vector3((LO.x + x0) * 0.5 - 0.08, cy, (LO.z + HI.z) * 0.5), Vector3(x0 - LO.x + 0.16, 0.2, HI.z - LO.z + 0.32), "ceiling_plaster")
	MemoryKit.box(s, Vector3((x1 + HI.x) * 0.5 + 0.08, cy, (LO.z + HI.z) * 0.5), Vector3(HI.x - x1 + 0.16, 0.2, HI.z - LO.z + 0.32), "ceiling_plaster")
	MemoryKit.box(s, Vector3(0, cy, (z1 + HI.z) * 0.5 + 0.08), Vector3(x1 - x0, 0.2, HI.z - z1 + 0.16), "ceiling_plaster")
	MemoryKit.wall_strip(s, true, LO.z - 0.08, LO.x - 0.16, HI.x + 0.16, 0, SHAFT_TOP, [], "wall_paint")
	MemoryKit.wall_strip(s, true, HI.z + 0.08, LO.x - 0.16, HI.x + 0.16, 0, HI.y, [], "wall_paint")
	MemoryKit.wall_strip(s, false, LO.x - 0.08, LO.z, HI.z, 0, HI.y, [], "wall_paint")
	MemoryKit.wall_strip(s, false, HI.x + 0.08, LO.z, HI.z, 0, HI.y, [], "wall_paint")
	# the shaft's own walls above the ceiling, and light pouring down from the top
	MemoryKit.box(s, Vector3(x0 - 0.08, (HI.y + SHAFT_TOP) * 0.5, (LO.z + z1) * 0.5), Vector3(0.16, SHAFT_TOP - HI.y, z1 - LO.z), "wall_paint")
	MemoryKit.box(s, Vector3(x1 + 0.08, (HI.y + SHAFT_TOP) * 0.5, (LO.z + z1) * 0.5), Vector3(0.16, SHAFT_TOP - HI.y, z1 - LO.z), "wall_paint")
	MemoryKit.box(s, Vector3(0, (HI.y + SHAFT_TOP) * 0.5, z1 + 0.08), Vector3(x1 - x0 + 0.32, SHAFT_TOP - HI.y, 0.16), "wall_paint")
	var sky := MemoryKit.box(s, Vector3(0, SHAFT_TOP + 0.05, (LO.z + z1) * 0.5), Vector3(x1 - x0 + 0.3, 0.1, z1 - LO.z + 0.2),
		MemoryKit.flat(Color(0.8, 0.88, 1.0), 0.5, 0.0, Color(0.75, 0.85, 1.0), 3.0), true, false)
	sky.name = "Above"
	_top_light = MemoryKit.omni(s, Vector3(0, SHAFT_TOP - 0.8, (LO.z + z1) * 0.5), Color(0.8, 0.88, 1.0), 2.2, 9.0, true)
	MemoryKit.lamp(s, Vector3(1.2, HI.y - 0.45, 1.0), Color(0.9, 0.88, 0.8), 0.8, 4.5)


# ---------------------------------------------------------------- the ways up

## A flight of stairs up the shaft (walked; a hidden ramp carries her).
func _stairs() -> void:
	var steps := 13
	var rise := 0.25
	var run := 0.3
	var z_start := 0.7
	for i in steps:
		var z := z_start - run * (i + 0.5)
		MemoryKit.box(self, Vector3(0, rise * (i + 1) * 0.5, z), Vector3(1.3, rise * (i + 1), run), "floor_terrazzo", false)
	var length := Vector2(run * steps, rise * steps).length()
	var ramp := MemoryKit.collider(self, Vector3(0, rise * steps * 0.5 - 0.06, z_start - run * steps * 0.5), Vector3(1.3, 0.12, length))
	ramp.rotation.x = atan2(rise * steps, run * steps)
	# handrail
	MemoryKit.box(self, Vector3(-0.62, 0.9 + rise * steps * 0.5, z_start - run * steps * 0.5), Vector3(0.04, 0.04, length), "iron_paint", false).rotation.x = atan2(rise * steps, run * steps)
	# landing at the top
	var top := rise * steps
	_watch_height = top - 0.4


var _watch_height := INF


func _physics_process(_delta: float) -> void:
	if _watch_height == INF or _climbing or is_finished():
		return
	var p := player()
	if p and p.global_position.y > _watch_height:
		_climbing = true
		_reach_top()


## A ladder fixed to the shaft wall.
func _ladder() -> void:
	var z := LO.z + 0.12
	for x in [-0.25, 0.25]:
		MemoryKit.box(self, Vector3(x, 3.4, z), Vector3(0.04, 6.8, 0.05), "iron_paint", false)
	var y := 0.3
	var rungs: Array = []
	while y < 6.6:
		rungs.append(MemoryKit.cylinder(self, Vector3(0, y, z), 0.016, 0.5, "iron_paint"))
		(rungs[-1] as MeshInstance3D).rotation.z = PI * 0.5
		y += 0.3
	var it := MemoryKit.usable(self, Vector3(0, 1.2, z + 0.2), Vector3(0.8, 1.6, 0.5), "Climb the ladder", rungs.slice(0, 5))
	it.used.connect(func(_by): _climb(Vector3(0, 0, z + 0.45), 0.3, "footstep"))


## A thick rope hanging down the middle of the shaft.
func _rope() -> void:
	var at := Vector3(0, 0, (LO.z + SHAFT[3]) * 0.5)
	var rope := MemoryKit.cylinder(self, at + Vector3(0, 3.6, 0), 0.03, 7.0, MemoryKit.flat(Color(0.55, 0.45, 0.3), 0.95))
	MemoryKit.box(self, at + Vector3(0, 0.25, 0), Vector3(0.12, 0.25, 0.12), MemoryKit.flat(Color(0.5, 0.4, 0.27), 0.95), false)
	var it := MemoryKit.usable(self, at + Vector3(0, 1.3, 0), Vector3(0.6, 1.8, 0.6), "Climb the rope", [rope])
	it.used.connect(func(_by): _climb(at + Vector3(0, 0, 0.32), 0.55, "mem_rope_creak"))


## A small open cage lift with a lever.
func _lift() -> void:
	var cage := Node3D.new()
	cage.name = "Cage"
	cage.position = Vector3(0, 0, (LO.z + SHAFT[3]) * 0.5)
	add_child(cage)
	MemoryKit.box(cage, Vector3(0, 0.03, 0), Vector3(1.3, 0.06, 1.3), "elev_floor")
	for x in [-0.62, 0.62]:
		for z in [-0.62, 0.62]:
			MemoryKit.box(cage, Vector3(x, 1.1, z), Vector3(0.04, 2.2, 0.04), "iron_paint", false)
	MemoryKit.box(cage, Vector3(0, 2.2, 0), Vector3(1.3, 0.05, 1.3), "iron_paint", false)
	var lever := MemoryKit.box(cage, Vector3(0.5, 1.1, -0.5), Vector3(0.04, 0.3, 0.04), "brass", false)
	var it := MemoryKit.usable(cage, Vector3(0.5, 1.1, -0.45), Vector3(0.3, 0.5, 0.3), "Pull the lever", [lever])
	it.used.connect(func(_by): _ride(cage))


## Scripted climb: she takes hold and goes up hand over hand to the light.
func _climb(start: Vector3, step_seconds: float, sound: String) -> void:
	if _climbing:
		return
	_climbing = true
	var p := player()
	if p == null:
		return
	p.movement_enabled = false
	p.look_enabled = false
	p.set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(p, "global_position", start, 0.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(p.set_pitch, p.get_pitch(), deg_to_rad(40.0), 0.8)
	tw.parallel().tween_method(p.set_yaw, p.get_yaw(), 0.0 if start.z > LO.z + 0.3 else 0.0, 0.6)
	await tw.finished
	var up := create_tween()
	up.tween_property(p, "global_position:y", 5.6, 5.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var t := 0.0
	while t < 5.0:
		play_sound(sound, p.global_position + Vector3(0, 0.6, -0.2), {"gain_db": -4.0})
		await get_tree().create_timer(step_seconds).timeout
		t += step_seconds
	_reach_top()


func _ride(cage: Node3D) -> void:
	if _climbing:
		return
	var p := player()
	if p == null:
		return
	# only with her inside the cage
	if Vector2(p.global_position.x - cage.global_position.x, p.global_position.z - cage.global_position.z).length() > 0.75:
		thought("I'd have to be in it.", 2.5)
		return
	_climbing = true
	p.movement_enabled = false
	p.set_physics_process(false)
	play_sound("elev_start", cage.global_position + Vector3(0, 1.0, 0))
	var hum := loop_sound("elev_motor_loop", cage, {"fade_in": 1.0})
	var offset := p.global_position - cage.global_position
	var tw := create_tween()
	tw.tween_method(func(y: float):
		cage.position.y = y
		p.global_position = cage.global_position + offset, 0.0, 3.6, 5.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_reach_top()


func _reach_top() -> void:
	if is_finished():
		return
	var p := player()
	if p:
		p.movement_enabled = false
	if _top_light:
		create_tween().tween_property(_top_light, "light_energy", 6.0, 0.6)
	await get_tree().create_timer(0.5).timeout
	pass_memory({"elevation_change": 1, "stress_delta": -0.05})


func cleanup() -> void:
	var p := player()
	if p:
		p.set_physics_process(true)
	super.cleanup()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		_reach_top()
	else:
		finish(outcome)
