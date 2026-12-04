extends GutTest
## Event placement: scratches stay on the exterior face of the glass; thunder is placed
## outside the window, delayed by distance and voiced by distance.

const PANES: Array[Rect2] = [Rect2(-0.685, 0.945, 0.795, 1.21), Rect2(0.19, 0.945, 0.795, 1.21)]


func _scratches() -> GlassScratches:
	var g := GlassScratches.new()
	g.panes = PANES
	g.surface_z = -0.03
	var e := SpatialEmitter.new()
	e.name = "Emitter"
	g.add_child(e)
	g.emitter_path = NodePath("Emitter")
	add_child_autofree(g)
	return g


func _on_a_pane(p: Vector3) -> bool:
	for r in PANES:
		if r.grow(0.001).has_point(Vector2(p.x, p.y)):
			return true
	return false


func test_scratch_points_lie_on_exterior_glass() -> void:
	var g := _scratches()
	for i in range(300):
		var p := g.pick_point(i % 3 != 0)
		assert_true(_on_a_pane(p), "point %s off the glass" % p)
		assert_almost_eq(p.z, -0.03, 0.0001)


func test_scratch_positions_vary() -> void:
	var g := _scratches()
	var xs := {}
	for i in range(50):
		xs[snappedf(g.pick_point(false).x, 0.05)] = true
	assert_gt(xs.size(), 5)


func test_scratch_event_moves_emitter_and_schedules_next() -> void:
	var g := _scratches()
	var before := (g.get_node("Emitter") as Node3D).position
	g._on_timeout()
	assert_ne((g.get_node("Emitter") as Node3D).position, before)
	assert_false(g._timer.is_stopped())


func _storm() -> Storm:
	var s := Storm.new()
	var thunder := SpatialEmitter.new()
	thunder.name = "Thunder"
	s.add_child(thunder)
	s.thunder_emitter_path = NodePath("Thunder")
	add_child_autofree(s)
	return s


func test_thunder_is_outside_the_window_at_radius() -> void:
	var s := _storm()
	for i in range(20):
		s.strike(2.0)
		var p := (s.get_node("Thunder") as Node3D).position
		assert_almost_eq(p.length(), s.thunder_radius_m, 0.01)
		assert_lt(p.z, 0.0, "thunder must be on the window (outward) side")
		assert_gt(p.y, 0.0, "thunder comes from above the horizon")


func test_thunder_voice_follows_distance() -> void:
	var s := _storm()
	var t := s.get_node("Thunder") as SpatialEmitter
	s.strike(0.8)
	assert_eq(t.sounds, PackedStringArray(["thunder_b"]))
	s.strike(2.0)
	assert_eq(t.sounds, PackedStringArray(["thunder_a"]))
	s.strike(5.0)
	assert_eq(t.sounds, PackedStringArray(["thunder_c"]))
	s.strike(0.6)
	var near_db := t.volume_db
	s.strike(5.5)
	assert_gt(near_db, t.volume_db, "near thunder is louder")
