extends MemoryModule
## "The Stopped Clock" (R001 demonstration; one scene, several memories through their
## settings): a small, quiet parlour. On the wall a clock has stopped at an hour; on a
## table, three brass desk bells, each with a numeral on its plate. Ring the bell of the
## clock's hour and the clock starts again: the memory is passed (with the rewards from
## the definition's settings). Ring a wrong one and the room goes cold: the memory is
## failed. The way out behind Claire abandons it.
## Settings: hour (int), bells (Array of 3 ints), items, grant, recovered (Arrays).

const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]

var _hour := 4
var _done := false
var _minute_hand: Node3D
var _hour_hand: Node3D
var _ticking := false
var _lamps: Array[OmniLight3D] = []


func _on_begin() -> void:
	_hour = int(context.setting("hour", 4))
	var lo := Vector3(-2.6, 0.0, -2.2)
	var hi := Vector3(2.6, 2.7, 2.2)
	MemoryKit.environment(self, Color(0.5, 0.42, 0.36), 0.12, 0.01)
	MemoryKit.room(self, lo, hi, {"wall": "wall_paint", "floor": "floor_ward"})
	# a rug, a table, a chair, a cabinet; warm lamplight
	MemoryKit.box(self, Vector3(0, 0.005, -0.3), Vector3(2.2, 0.01, 1.6), MemoryKit.flat(Color(0.32, 0.1, 0.08), 1.0), false)
	MemoryKit.box(self, Vector3(0, 0.76, -0.6), Vector3(1.5, 0.05, 0.7), "wood_varnish")
	for lx in [-0.68, 0.68]:
		for lz in [-0.28, 0.28]:
			MemoryKit.box(self, Vector3(lx, 0.37, -0.6 + lz), Vector3(0.05, 0.74, 0.05), "wood_varnish", false)
	MemoryKit.collider(self, Vector3(0, 0.4, -0.6), Vector3(1.5, 0.8, 0.7))
	MemoryKit.box(self, Vector3(-2.3, 0.95, 0.8), Vector3(0.5, 1.9, 1.1), "wood_varnish")
	_lamps.append(MemoryKit.lamp(self, Vector3(0, 2.25, -0.4), Color(1.0, 0.72, 0.46), 1.4, 5.5))
	_lamps.append(MemoryKit.omni(self, Vector3(1.8, 1.4, 1.5), Color(1.0, 0.7, 0.45), 0.35, 3.5, false))
	_clock(Vector3(0, 1.75, lo.z + 0.02))
	var bells: Array = context.setting("bells", [2, 4, 7])
	for i in 3:
		_bell(Vector3(-0.45 + 0.45 * i, 0.785, -0.6), int(bells[i]))
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, hi.z - 0.2)))
	out.set_intensity(0.5)
	out.entered.connect(abandon)
	if context.previous_outcome == "fail":
		thought("The clock again. Look at it properly this time.", 4.0)


func _clock(at: Vector3) -> void:
	var c := Node3D.new()
	c.position = at
	add_child(c)
	MemoryKit.cylinder(c, Vector3(0, 0, 0.03), 0.36, 0.06, "wood_varnish").rotation.x = PI * 0.5
	MemoryKit.cylinder(c, Vector3(0, 0, 0.064), 0.31, 0.01, MemoryKit.flat(Color(0.9, 0.86, 0.76), 0.6)).rotation.x = PI * 0.5
	for h in range(1, 13):
		var a := deg_to_rad(h * 30.0)
		var p := Vector3(sin(a), cos(a), 0.0) * 0.25 + Vector3(0, 0, 0.072)
		MemoryKit.label(c, ROMAN[h], p, 0.0, 0.0011, Color(0.08, 0.07, 0.06), 64)
	_hour_hand = _hand(c, 0.15, 0.018)
	_minute_hand = _hand(c, 0.23, 0.011)
	_hour_hand.rotation.z = -deg_to_rad(_hour * 30.0)
	_minute_hand.rotation.z = 0.0


func _hand(parent: Node3D, length: float, width: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 0, 0.08)
	parent.add_child(pivot)
	MemoryKit.box(pivot, Vector3(0, length * 0.5, 0), Vector3(width, length, 0.006), MemoryKit.flat(Color(0.05, 0.05, 0.05), 0.5), false)
	return pivot


func _bell(at: Vector3, numeral: int) -> void:
	var b := Node3D.new()
	b.position = at
	add_child(b)
	var base := MemoryKit.cylinder(b, Vector3(0, 0.01, 0), 0.07, 0.02, "wood_varnish")
	var dome := MemoryKit.sphere(b, Vector3(0, 0.05, 0), 0.05, "brass")
	MemoryKit.box(b, Vector3(0, 0.02, 0.085), Vector3(0.09, 0.035, 0.004), "brass", false)
	MemoryKit.label(b, ROMAN[clampi(numeral, 0, 12)], Vector3(0, 0.02, 0.0875), 0.0, 0.0006, Color(0.05, 0.04, 0.03), 48)
	var it := MemoryKit.usable(b, Vector3(0, 0.05, 0), Vector3(0.18, 0.14, 0.18), "Ring the bell (%s)" % ROMAN[clampi(numeral, 0, 12)], [dome, base])
	it.used.connect(func(_by): _ring(numeral, b.global_position))


func _ring(numeral: int, at: Vector3) -> void:
	if _done:
		return
	_done = true
	play_sound("mem_bell", at)
	await get_tree().create_timer(0.9).timeout
	if numeral == _hour:
		_ticking = true
		thought("It's going again.", 3.0)
		await get_tree().create_timer(3.0).timeout
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", [])})
	else:
		play_sound("mem_wrong", at + Vector3(0, 0.6, -1.0))
		for l in _lamps:
			create_tween().tween_property(l, "light_energy", 0.05, 1.6)
		thought("No. That wasn't it.", 3.0)
		await get_tree().create_timer(2.6).timeout
		fail_memory()


func _process(delta: float) -> void:
	if _ticking and _minute_hand:
		_minute_hand.rotation.z -= delta * 1.2
		_hour_hand.rotation.z -= delta * 0.1


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", [])})
	else:
		finish(outcome)
