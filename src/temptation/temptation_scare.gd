class_name TemptationScare
extends Encounter
## Operation 011 (C004): what is occasionally waiting where a rolling object leads Claire.
## Started by [Temptation] when a mover chosen for it comes to rest; it waits until she
## has followed it close, then one of (chosen to fit the place, never the same twice in
## a row):
## - "door": the room's door swings shut behind her, hard;
## - "breath": a slow breath right behind her ear, the picture swimming for a moment;
## - "snatch": as she reaches for it, it rolls off again, fast, with a child's giggle,
##   and is simply gone when she looks for it (the only time one is lost);
## - "mannequin": a mannequin is standing in the doorway behind her when she turns;
## - "bulb": the room's light stutters and dies for a while, something shifting close by.
## Nothing harms her; the object (except after a snatch) can still be taken.

const VARIANTS := ["door", "breath", "snatch", "mannequin", "bulb"]

var variant := ""
var _item: Collectible
var _pursuit: Dictionary = {}
var _last := ""
var _now := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	once = false
	super._ready()
	_rng.randomize()


## Starts the scare around [param item] at the end of [param pursuit] (a
## [constant Temptation.PURSUITS] entry). [param v] "" = any that fits. [param now]:
## do not wait for Claire to come close (developer tools).
func begin(item: Collectible, pursuit: Dictionary, v := "", now := false) -> bool:
	if running:
		return false
	_item = item
	_pursuit = pursuit
	_now = now
	variant = v if v != "" else _choose()
	return start()


func _choose() -> String:
	var options: Array = []
	for v in VARIANTS:
		if v == _last:
			continue
		if v == "door" and _open_door() == null:
			continue
		if v == "snatch" and _item == null:
			continue
		if v == "bulb" and ctx.bulb(String(_pursuit.get("bulb", ""))) == null:
			continue
		if v == "mannequin" and ctx.mannequins().is_empty():
			continue
		options.append(v)
	return options[_rng.randi() % options.size()] if not options.is_empty() else "breath"


func _open_door() -> Door:
	for n: String in _pursuit.get("doors", []):
		var d := ctx.door(n) as Door
		if d and d.is_open():
			return d
	return null


func run() -> void:
	_last = variant
	var p := ctx.player()
	if p == null:
		return
	if not _now and _item and is_instance_valid(_item):
		# wait until she has followed it close (or given up on it)
		var t := 0.0
		var at := _item.global_position
		while t < 60.0:
			if p.global_position.distance_to(at) < (1.4 if variant == "snatch" else 2.2):
				break
			await ctx.wait(0.1)
			t += 0.1
		if t >= 60.0:
			return
	match variant:
		"door":
			await _door()
		"breath":
			await _breath()
		"snatch":
			await _snatch()
		"mannequin":
			await _mannequin()
		_:
			await _bulb()
	var m := Monologue.of(get_tree())
	if m:
		m.cue("temptation:scare")


func _door() -> void:
	var d := _open_door()
	if d == null:
		await _breath()
		return
	await ctx.wait(_rng.randf_range(0.8, 2.0))
	d.slam()
	Rumble.pulse(0.35, 0.6, 0.25)
	await ctx.wait(2.0)


func _behind_ear() -> Vector3:
	var p := ctx.player()
	var cam := get_viewport().get_camera_3d()
	var b := cam.global_transform.basis if cam else p.global_transform.basis
	return ctx.eye() + b.z * 0.28 + b.x * _rng.randf_range(-0.12, 0.12) + Vector3.UP * 0.02


func _breath() -> void:
	await ctx.wait(_rng.randf_range(0.6, 1.8))
	ctx.sound("amb_breathing", _behind_ear(), {"steam": "close", "volume_db": -27.0})
	ctx.distort_to(0.32, 0.8)
	await ctx.wait(2.2)
	ctx.distort_to(0.0, 2.5)
	await ctx.wait(2.0)


func _snatch() -> void:
	if _item == null or not is_instance_valid(_item):
		await _breath()
		return
	var from := _item.global_position
	var p := ctx.player()
	var away := Collectible._flat_dir(from - p.global_position)
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	# roll on, away from her, until just short of whatever is in the way (often under a bed)
	var reach := 2.5
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.05, from + Vector3.UP * 0.05 + away * reach,
		HospitalRoom.WORLD_LAYER)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		reach = maxf((hit["position"] as Vector3).distance_to(from + Vector3.UP * 0.05) - 0.12, 0.3)
	ctx.sound("amb_child_laughter", from + away * reach + Vector3.UP * 0.4, {"volume_db": -33.0})
	_item.flee(PackedVector3Array([from, from + away * reach]))
	await ctx.wait(3.0)
	var t := Temptation.of(get_tree())
	if t:
		t.spawn_stationary("", false)       # it is never really lost: another turns up


func _mannequin() -> void:
	var ms := ctx.mannequins()
	var p := ctx.player()
	var nav := get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	var m: Node3D = ms[_rng.randi() % ms.size()] if not ms.is_empty() else null
	if m == null or nav == null:
		await _breath()
		return
	# the doorway she came through (in the corridor: a little way behind her)
	var spot: Vector3 = nav.waypoints.get(String(_pursuit.get("doorway", "")), Vector3.INF)
	if spot == Vector3.INF or p.global_position.distance_to(spot) < 1.4:
		var back := Collectible._flat_dir(p.global_transform.basis.z)
		spot = p.global_position + back * 2.2
	if not await ctx.wait_unseen(PackedVector3Array([spot + Vector3.UP * 1.0, spot + Vector3.UP * 1.6]), 12.0):
		await _breath()
		return
	var was_scripted := bool(m.get("scripted"))
	ctx.override(m, true)
	var to_her := p.global_position - spot
	ctx.relocate(m, spot, rad_to_deg(atan2(to_her.x, to_her.z)), "stand")
	ctx.sound("mannequin_settle", spot + Vector3.UP * 1.0)
	# until she has seen it, then a while longer, then it is left to itself again
	var t := 0.0
	while t < 25.0 and not ctx.is_seen(PackedVector3Array([spot + Vector3.UP * 1.5]), 0.0):
		await ctx.wait(0.2)
		t += 0.2
	if t < 25.0:
		Sanity.apply(get_tree(), -3.0)
	await ctx.wait(_rng.randf_range(3.0, 6.0))
	if not was_scripted:
		ctx.override(m, false)


func _bulb() -> void:
	var name_ := String(_pursuit.get("bulb", ""))
	var b := ctx.bulb(name_)
	if b == null:
		await _breath()
		return
	var was_on := b.switched_on
	if was_on:
		b.flicker(1.3)
		await ctx.wait(1.3)
		b.set_switched(false)
	await ctx.wait(0.6)
	ctx.sound("mannequin_friction", ctx.eye() + Vector3.DOWN * 1.2 + (ctx.player().global_transform.basis.z * 1.2),
		{"volume_db": -30.0})
	await ctx.wait(_rng.randf_range(5.0, 8.0))
	if was_on:
		b.set_switched(true)
		b.flicker(0.7)
