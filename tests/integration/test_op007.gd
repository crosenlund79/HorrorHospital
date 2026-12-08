extends GutTest
## Operation 007 (visual fidelity) contracts in the shipped scene: the localised decay maps
## on the ward's surfaces, the enamel shades, the nurses' desk lamp following the fuse box
## and the darkness reminder counting it as light, and the new detail staying out of the
## physics and Steam Audio geometry.

var _main: Node


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)


func after_all() -> void:
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func test_ward_surfaces_use_the_decay_map() -> void:
	for name in ["wall_paint", "wall_bath", "floor_ward", "floor_terrazzo", "floor_mosaic", "ceiling_plaster"]:
		var m := load("res://assets/materials/%s.tres" % name) as ShaderMaterial
		assert_true(bool(m.get_shader_parameter("use_decay_map")), name)
		assert_not_null(m.get_shader_parameter("decay_map"), name)
	var wp := load("res://assets/materials/wall_paint.tres") as ShaderMaterial
	assert_true(bool(wp.get_shader_parameter("use_room_paint")))
	# the basement's materials keep their uniform behaviour
	var bsm := load("res://assets/materials/bsm_wall_paint.tres") as ShaderMaterial
	# unset there, so the shader default (false) applies
	assert_ne(bsm.get_shader_parameter("use_decay_map"), true)


func test_decay_map_separates_intact_and_decayed_rooms() -> void:
	var img := (load("res://assets/graphics/template_decay_map.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var px := func(x: float, z: float) -> Color:
		return img.get_pixel(int((x + 8.4) / 16.8 * img.get_width()), int((z + 7.0) / 12.0 * img.get_height()))
	assert_lt(px.call(2.0, -4.0).r, 0.25, "room A is intact")
	assert_gt(px.call(-6.8, -5.8).r, 0.6, "the shared ward's collapse corner is decayed")
	assert_gt(px.call(7.1, -4.3).b, 0.5, "the burn ward is scorched")
	assert_lt(px.call(-3.0, -3.0).b, 0.05, "no scorch in the shared ward")
	assert_gt(px.call(2.0, 3.5).g, 0.6, "the bathroom is wet")


func test_institutional_bulbs_have_enamel_shades() -> void:
	var shaded := 0
	for b in get_tree().get_nodes_in_group(&"bulbs"):
		if (b as HangingBulb).shade:
			shaded += 1
			assert_not_null(b.find_child("Shade", true, false), b.name)
	assert_eq(shaded, 14)   # + the children's ward (Op012)


func test_desk_lamp_follows_the_fuse_box() -> void:
	var lamp := _main.get_node("Room/Electric/NurseDeskLamp") as FixtureLamp
	var grid := PowerGrid.of(get_tree())
	assert_true(lamp.is_in_group(&"light_sources"))
	assert_true(lamp.is_lit())
	assert_true(lamp.light.visible)
	grid.set_powered(false)
	assert_false(lamp.is_lit())
	assert_false(lamp.light.visible)
	grid.set_powered(true)
	assert_true(lamp.light.visible)


func test_detail_adds_no_collision_or_acoustic_geometry() -> void:
	for path in ["Room/Details", "Room/CeilingCollapse", "Room/WardCurtain", "Room/Decals"]:
		var n := _main.get_node(path)
		assert_eq(n.find_children("*", "StaticBody3D", true, false).size(), 0, path)
		assert_eq(n.find_children("Acoustic", "", true, false).size(), 0, path)
