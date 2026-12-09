extends MemoryModule
## Memory #5219 "The Typed Page" (R001 demonstration): the woodland cabin of the old
## prologue ending, reused as this memory's environment ([CabinRoom]): rain on the
## window, the oil lamp, the typewriter. One sheet is in the machine. Reading it gives a
## clue to this floor's Wrong Turn room; leaving afterwards passes the memory.

var _read := false


func _on_begin() -> void:
	var room := get_node("Room") as Node3D
	# the cabin is built for a camera, not for walking: walls, desk and chair as colliders
	var h := CabinRoom.SIZE * 0.5
	MemoryKit.collider(self, Vector3(0, -0.1, 0), Vector3(CabinRoom.SIZE.x + 0.6, 0.2, CabinRoom.SIZE.z + 0.6))
	MemoryKit.collider(self, Vector3(h.x + 0.1, h.y, 0), Vector3(0.2, CabinRoom.SIZE.y, CabinRoom.SIZE.z))
	MemoryKit.collider(self, Vector3(-h.x - 0.1, h.y, 0), Vector3(0.2, CabinRoom.SIZE.y, CabinRoom.SIZE.z))
	MemoryKit.collider(self, Vector3(0, h.y, -h.z - 0.1), Vector3(CabinRoom.SIZE.x, CabinRoom.SIZE.y, 0.2))
	MemoryKit.collider(self, Vector3(0, h.y, h.z + 0.1), Vector3(CabinRoom.SIZE.x, CabinRoom.SIZE.y, 0.2))
	MemoryKit.collider(self, CabinRoom.DESK_POS + Vector3(0, 0.4, 0), Vector3(0.75, 0.8, 1.3))
	var top := Vector3(CabinRoom.DESK_POS.x - 0.19, 0.9, 0.0)
	var page := MemoryKit.usable(self, top + Vector3(0, 0.08, 0), Vector3(0.4, 0.35, 0.45), "Read the page in the typewriter")
	if room.get("paper") is Node3D:
		var meshes: Array = []
		for m in (room.get("paper") as Node3D).find_children("*", "MeshInstance3D", true, false):
			meshes.append(m)
		if room.get("paper") is MeshInstance3D:
			meshes.append(room.get("paper"))
		page.glow_meshes = meshes
	page.used.connect(func(_by):
		if _read:
			return
		_read = true
		page.prompt = ""
		play_sound("typewriter_key", top)
		thought("One line, typed over and over until the ribbon gave out:\n\"DON'T TAKE THE WRONG TURN.\"", 6.0))
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(1.55, 0, 1.72)))
	out.set_intensity(0.5)
	out.entered.connect(_leave)


func _leave() -> void:
	if _read:
		pass_memory({"clues": ["wrong_turn"]})
	else:
		abandon()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		_read = true
		_leave()
	else:
		finish(outcome)
