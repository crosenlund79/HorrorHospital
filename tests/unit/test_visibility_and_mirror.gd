extends GutTest
## Visibility maths (view cone, peripheral margin, mirror paths) and the reflected mirror
## camera. Occlusion against real geometry is covered in the integration test.

const EPS := 0.0005


func _eye(pos: Vector3, look_at: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(look_at - pos, Vector3.UP), pos)


func test_in_view_cone_and_peripheral_margin() -> void:
	var eye := _eye(Vector3.ZERO, Vector3(0, 0, -1))
	var half := Vector2(deg_to_rad(45.0), deg_to_rad(30.0))
	assert_true(Visibility.in_view(eye, half, Vector3(0, 0, -5), 0.0), "straight ahead")
	assert_false(Visibility.in_view(eye, half, Vector3(0, 0, 5), 0.0), "behind")
	var p50 := Vector3(sin(deg_to_rad(50.0)), 0, -cos(deg_to_rad(50.0))) * 4.0
	assert_false(Visibility.in_view(eye, half, p50, 0.0), "outside the frame")
	assert_true(Visibility.in_view(eye, half, p50, deg_to_rad(9.0)), "inside the peripheral margin")


func test_half_fov_keep_height() -> void:
	var cam := Camera3D.new()
	cam.fov = 60.0
	var h := Visibility.half_fov(cam, 16.0 / 9.0)
	assert_almost_eq(h.y, deg_to_rad(30.0), EPS)
	assert_almost_eq(tan(h.x), tan(deg_to_rad(30.0)) * 16.0 / 9.0, EPS)
	cam.free()


func test_close_points_count_as_seen_even_behind() -> void:
	var eye := _eye(Vector3(0, 1.6, 0), Vector3(0, 1.6, -1))
	var half := Vector2(0.5, 0.4)
	var pts := PackedVector3Array([Vector3(0, 1.4, 0.3)])
	assert_true(Visibility.any_directly_seen(null, eye, half, 0.0, pts, []))


func test_reflect_point() -> void:
	var r := Visibility.reflect_point(Vector3(3, 1, 2), Vector3(1, 0, 0), Vector3(1, 0, 0))
	assert_almost_eq(r.distance_to(Vector3(-1, 1, 2)), 0.0, EPS)


func test_mirror_hit_inside_and_outside() -> void:
	# mirror in the plane x = 0 facing +x, 1 m wide (along z) and 1 m high, centred at y = 1.5
	var m := Vector3(0, 1.5, 0)
	var n := Vector3(1, 0, 0)
	var ax := Vector3(0, 0, -1)
	var ay := Vector3(0, 1, 0)
	var half := Vector2(0.5, 0.5)
	var eye := Vector3(2, 1.5, 1)
	var hit: Variant = Visibility.mirror_hit(eye, Vector3(2, 1.5, -1), m, n, ax, ay, half)
	assert_not_null(hit, "symmetric point is seen in the middle of the mirror")
	assert_almost_eq((hit as Vector3).distance_to(Vector3(0, 1.5, 0)), 0.0, EPS)
	assert_null(Visibility.mirror_hit(eye, Vector3(2, 1.5, -6), m, n, ax, ay, half), "reflection misses the glass")
	assert_null(Visibility.mirror_hit(Vector3(-1, 1.5, 0), Vector3(2, 1.5, 0), m, n, ax, ay, half), "eye behind the mirror")


func test_mirror_sight_needs_view_of_the_glass() -> void:
	var plane := {"centre": Vector3(0, 1.5, 0), "normal": Vector3(1, 0, 0), "axis_x": Vector3(0, 0, -1),
			"axis_y": Vector3(0, 1, 0), "half_size": Vector2(0.5, 0.5)}
	var pts := PackedVector3Array([Vector3(2, 1.5, -1)])
	var half := Vector2(0.6, 0.4)
	var towards := _eye(Vector3(2, 1.5, 1), Vector3(0, 1.5, 0))
	var away := _eye(Vector3(2, 1.5, 1), Vector3(4, 1.5, 2))
	assert_true(Visibility.any_seen_in_mirror(null, towards, half, 0.0, pts, plane, []))
	assert_false(Visibility.any_seen_in_mirror(null, away, half, 0.0, pts, plane, []))


func test_mirror_camera_is_reflected_off_axis_camera() -> void:
	var plane := {"centre": Vector3(0, 1.5, 0), "normal": Vector3(1, 0, 0), "axis_x": Vector3(0, 0, -1),
			"axis_y": Vector3(0, 1, 0), "half_size": Vector2(0.75, 0.33)}
	var eye := Vector3(2.0, 1.7, 0.4)
	var s := PlanarMirror.compute_camera(eye, plane, 0.66)
	var t: Transform3D = s["transform"]
	assert_almost_eq(t.origin.distance_to(Vector3(-2.0, 1.7, 0.4)), 0.0, EPS, "eye reflected through the plane")
	assert_almost_eq((-t.basis.z).distance_to(Vector3(1, 0, 0)), 0.0, EPS, "looks through the mirror")
	assert_almost_eq(float(s["near"]), 2.0, EPS, "near plane on the glass")
	# the mirror centre, seen from the reflected camera, sits at the frustum offset on the near plane
	var local := t.affine_inverse() * Vector3(0, 1.5, 0)
	var off: Vector2 = s["offset"]
	assert_almost_eq(local.x, off.x, EPS)
	assert_almost_eq(local.y, off.y, EPS)
	assert_almost_eq(-local.z, 2.0, EPS)
	assert_true(PlanarMirror.compute_camera(Vector3(-1, 1.5, 0), plane, 0.66).is_empty(), "eye behind mirror")


func test_mirror_image_matches_reflected_geometry() -> void:
	# A point seen in the mirror projects in the mirror camera to the same place on the
	# glass where the eye's line of sight hits it.
	var plane := {"centre": Vector3(0, 1.5, 0), "normal": Vector3(1, 0, 0), "axis_x": Vector3(0, 0, -1),
			"axis_y": Vector3(0, 1, 0), "half_size": Vector2(0.75, 0.33)}
	var eye := Vector3(1.6, 1.65, 0.7)
	var p := Vector3(2.5, 1.2, -0.9)
	var hit: Vector3 = Visibility.mirror_hit(eye, p, plane["centre"], plane["normal"], plane["axis_x"],
			plane["axis_y"], plane["half_size"])
	var s := PlanarMirror.compute_camera(eye, plane, 0.66)
	var t: Transform3D = s["transform"]
	var lp := t.affine_inverse() * p
	var near: float = s["near"]
	var on_near := Vector2(lp.x, lp.y) * (near / -lp.z)
	var lh := t.affine_inverse() * hit
	assert_almost_eq(on_near.x, lh.x, EPS)
	assert_almost_eq(on_near.y, lh.y, EPS)
