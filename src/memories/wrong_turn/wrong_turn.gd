extends MemoryModule
## The Wrong Turn room (R001; one scene shared by every elevation's Wrong Turn memory):
## an inviting little study with a fragment of light hanging over the rug, just like the
## ones that reward Claire elsewhere. The floor under the rug is false. When she steps onto
## it, it cracks and gives way and she falls - not to her death: the memory ends as a fail
## with an elevation change of -1, and the core game sets her down on the elevation below
## (on the lowest, back in the same hallway). The way out behind her abandons it.

const HOLE_LO := Vector2(-1.1, -1.5)
const HOLE_HI := Vector2(1.1, 0.7)

var _floor: Node3D
var _floor_body: StaticBody3D
var _falling := false


func _on_begin() -> void:
	var lo := Vector3(-2.5, 0, -2.8)
	var hi := Vector3(2.5, 2.7, 2.6)
	MemoryKit.environment(self, Color(0.45, 0.4, 0.36), 0.12, 0.01)
	var shell := Node3D.new()
	add_child(shell)
	MemoryKit.box(shell, Vector3(0, hi.y + 0.1, -0.1), Vector3(5.32, 0.2, 5.72), "ceiling_plaster")
	for w in ["n", "s", "e", "w"]:
		var along_x: bool = w == "n" or w == "s"
		var fixed: float = {"n": lo.z - 0.08, "s": hi.z + 0.08, "w": lo.x - 0.08, "e": hi.x + 0.08}[w]
		MemoryKit.wall_strip(shell, along_x, fixed, (lo.x - 0.16) if along_x else lo.z, (hi.x + 0.16) if along_x else hi.z, -8.0, hi.y, [], "wall_paint")
	# solid floor round the false part (four strips)
	var fm := "floor_ward"
	MemoryKit.box(shell, Vector3(0, -0.1, (lo.z + HOLE_LO.y) * 0.5), Vector3(5.0, 0.2, HOLE_LO.y - lo.z), fm)
	MemoryKit.box(shell, Vector3(0, -0.1, (HOLE_HI.y + hi.z) * 0.5), Vector3(5.0, 0.2, hi.z - HOLE_HI.y), fm)
	MemoryKit.box(shell, Vector3((lo.x + HOLE_LO.x) * 0.5, -0.1, (HOLE_LO.y + HOLE_HI.y) * 0.5), Vector3(HOLE_LO.x - lo.x, 0.2, HOLE_HI.y - HOLE_LO.y), fm)
	MemoryKit.box(shell, Vector3((HOLE_HI.x + hi.x) * 0.5, -0.1, (HOLE_LO.y + HOLE_HI.y) * 0.5), Vector3(hi.x - HOLE_HI.x, 0.2, HOLE_HI.y - HOLE_LO.y), fm)
	# the false floor: boards and a rug, one body
	_floor = Node3D.new()
	_floor.position = Vector3((HOLE_LO.x + HOLE_HI.x) * 0.5, 0, (HOLE_LO.y + HOLE_HI.y) * 0.5)
	add_child(_floor)
	var size := Vector3(HOLE_HI.x - HOLE_LO.x, 0.2, HOLE_HI.y - HOLE_LO.y)
	var boards := MemoryKit.box(_floor, Vector3(0, -0.1, 0), size, fm, false)
	MemoryKit.box(_floor, Vector3(0, 0.006, 0), Vector3(size.x - 0.3, 0.012, size.z - 0.3), MemoryKit.flat(Color(0.36, 0.14, 0.1), 1.0), false)
	_floor_body = MemoryKit.collider(_floor, Vector3(0, -0.1, 0), size)
	boards.name = "FalseFloor"
	# the dark below
	MemoryKit.box(self, Vector3(0, -8.1, -0.1), Vector3(5.0, 0.2, 5.4), MemoryKit.flat(Color(0, 0, 0), 1.0))
	# an armchair, a side table, a standard lamp; the fragment over the rug
	MemoryKit.box(self, Vector3(-1.9, 0.25, -2.3), Vector3(0.8, 0.5, 0.7), MemoryKit.flat(Color(0.3, 0.22, 0.16), 0.9))
	MemoryKit.box(self, Vector3(-1.9, 0.7, -2.6), Vector3(0.8, 0.5, 0.15), MemoryKit.flat(Color(0.3, 0.22, 0.16), 0.9))
	MemoryKit.box(self, Vector3(1.9, 0.6, -2.3), Vector3(0.5, 0.04, 0.5), "wood_varnish")
	MemoryKit.collider(self, Vector3(1.9, 0.3, -2.3), Vector3(0.5, 0.6, 0.5))
	MemoryKit.lamp(self, Vector3(0, 2.25, -0.4), Color(1.0, 0.75, 0.5), 1.2, 5.5)
	var glow := MemoryKit.sphere(self, Vector3(0, 1.15, -0.4), 0.07, MemoryKit.flat(Color(0.7, 0.85, 1.0), 0.2, 0.0, Color(0.6, 0.8, 1.0), 6.0))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MemoryKit.omni(self, Vector3(0, 1.15, -0.4), Color(0.6, 0.78, 1.0), 0.6, 2.4, false)
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, hi.z - 0.2)))
	out.set_intensity(0.5)
	out.entered.connect(abandon)


func _physics_process(_delta: float) -> void:
	if _falling or is_finished() or context == null:
		return
	var p := player()
	if p == null:
		return
	var at := p.global_position
	if at.x > HOLE_LO.x + 0.25 and at.x < HOLE_HI.x - 0.25 and at.z > HOLE_LO.y + 0.25 and at.z < HOLE_HI.y - 0.25 and at.y > -0.2:
		_give_way()


func _give_way() -> void:
	_falling = true
	play_sound("mem_floor_crack", _floor.global_position + Vector3(0, 0.2, 0))
	# a heartbeat of cracking under her feet, then nothing under them
	await get_tree().create_timer(0.35).timeout
	_floor_body.collision_layer = 0
	var tw := create_tween().set_parallel()
	tw.tween_property(_floor, "position:y", -9.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_floor, "rotation:x", deg_to_rad(28.0), 1.1)
	var p := player()
	if p:
		p.movement_enabled = false
		create_tween().tween_method(p.set_pitch, p.get_pitch(), deg_to_rad(55.0), 0.8).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.0).timeout
	fail_memory({"elevation_change": -1, "stress_delta": 0.15})


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.FAIL:
		fail_memory({"elevation_change": -1, "stress_delta": 0.15})
	else:
		finish(outcome)
