extends MemoryModule
## Memory #4713 "The Locked Cabinet" (R001 demonstration): its door only answers to
## someone carrying the brass key. Two small rooms - a cloakroom and an office beyond it -
## and in the office a tall cabinet. The key opens it; inside, one sheet of paper. Reading
## it is the memory: it carries a clue to this floor's Wrong Turn room (which room that is,
## the core game knows - this memory never does). Leaving after reading passes it.

var _read := false
var _open := false
var _doors: Array[Node3D] = []


func _on_begin() -> void:
	MemoryKit.environment(self, Color(0.36, 0.4, 0.5), 0.12, 0.012)
	# cloakroom (south) and office (north), joined by an open doorway
	MemoryKit.room(self, Vector3(-1.6, 0, 0.2), Vector3(1.6, 2.6, 3.0), {"floor": "floor_ward"},
		[{"wall": "n", "from": -0.45, "to": 0.45, "head": 2.1}])
	MemoryKit.room(self, Vector3(-2.4, 0, -3.6), Vector3(2.4, 2.8, 0.04), {"floor": "floor_terrazzo"},
		[{"wall": "s", "from": -0.45, "to": 0.45, "head": 2.1}])
	# coat hooks and an empty coat stand in the cloakroom
	for x in [-1.2, -0.7, 0.7, 1.2]:
		MemoryKit.box(self, Vector3(x, 1.7, 2.97), Vector3(0.03, 0.03, 0.08), "brass", false)
	MemoryKit.cylinder(self, Vector3(1.2, 0.9, 1.0), 0.025, 1.8, "wood_varnish")
	MemoryKit.lamp(self, Vector3(0, 2.15, 1.6), Color(0.95, 0.85, 0.7), 0.9, 4.0)
	# the office: a desk, a chair, the cabinet against the north wall
	MemoryKit.box(self, Vector3(-1.4, 0.75, -1.6), Vector3(1.2, 0.05, 0.7), "wood_varnish")
	MemoryKit.collider(self, Vector3(-1.4, 0.4, -1.6), Vector3(1.2, 0.8, 0.7))
	MemoryKit.lamp(self, Vector3(0.2, 2.3, -1.9), Color(0.85, 0.9, 1.0), 1.1, 5.0)
	_cabinet(Vector3(0.9, 0, -3.35))
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 2.8)))
	out.set_intensity(0.5)
	out.entered.connect(_leave)


func _cabinet(at: Vector3) -> void:
	var c := Node3D.new()
	c.position = at
	add_child(c)
	MemoryKit.box(c, Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 0.45), "wood_varnish")
	# two doors on hinges at the outer edges
	for side in [-1, 1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(0.5 * side, 0, 0.235)
		c.add_child(hinge)
		MemoryKit.box(hinge, Vector3(-0.25 * side, 1.0, 0.01), Vector3(0.49, 1.92, 0.025), "wood_varnish", false)
		MemoryKit.box(hinge, Vector3(-0.44 * side, 1.05, 0.035), Vector3(0.02, 0.1, 0.02), "brass", false)
		_doors.append(hinge)
	var keyhole := MemoryKit.box(c, Vector3(0, 1.05, 0.25), Vector3(0.03, 0.05, 0.01), "brass", false)
	var lock := MemoryKit.usable(c, Vector3(0, 1.05, 0.3), Vector3(1.0, 1.6, 0.2), "Try the cabinet", [keyhole])
	lock.used.connect(func(_by): _try(lock, c))


func _try(lock: MemoryInteractable, c: Node3D) -> void:
	if _open:
		return
	if not context.has_item("brass_key"):
		play_sound("door_locked", c.global_position + Vector3(0, 1.0, 0.3))
		thought("Locked.", 2.0)
		return
	_open = true
	lock.enabled = false
	lock.prompt = ""
	play_sound("mem_lock_click", c.global_position + Vector3(0, 1.0, 0.3), {"steam": "close"})
	for i in _doors.size():
		var side := -1.0 if i == 0 else 1.0
		create_tween().tween_property(_doors[i], "rotation:y", deg_to_rad(105.0) * side, 1.2).set_delay(0.4).set_trans(Tween.TRANS_SINE)
	# a single sheet inside, lit faintly
	var paper := MemoryKit.box(c, Vector3(0, 1.1, 0.12), Vector3(0.21, 0.29, 0.004), MemoryKit.flat(Color(0.86, 0.83, 0.74), 0.9), false)
	MemoryKit.omni(c, Vector3(0, 1.4, 0.15), Color(0.9, 0.9, 1.0), 0.2, 1.2, false)
	var read := MemoryKit.usable(c, Vector3(0, 1.1, 0.16), Vector3(0.3, 0.4, 0.12), "Read the page", [paper])
	read.used.connect(func(_by):
		if _read:
			return
		_read = true
		read.prompt = ""
		thought("\"One of the doors out there has no floor behind it. Remember its number.\"", 6.0))


func _leave() -> void:
	if _read:
		pass_memory({"clues": ["wrong_turn"], "recovered": ["cabinet_page"]})
	else:
		abandon()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		_read = true
		_leave()
	else:
		finish(outcome)
