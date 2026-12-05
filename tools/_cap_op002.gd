extends SceneTree
var out := ""
var main: Node
var player: FirstPersonPlayer

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://src/app/main.tscn")
	_run.call_deferred()

func _view(pos: Vector3, yaw: float, pitch: float) -> void:
	player.global_position = pos
	player.set("_yaw", deg_to_rad(yaw))
	player.set("_pitch", deg_to_rad(pitch))
	player.call("_apply_view")

func _shot(n: String) -> void:
	await create_timer(3.0).timeout
	root.get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("saved ", n)

func _run() -> void:
	await create_timer(0.5).timeout
	main = current_scene
	player = main.get_node("Player")
	main.get_node("FootagePipeline").set_enabled(false)
	main.get_node("Creatures").set_process(false)
	for b in ["BulbCorridor2", "BulbCorridor3", "BulbRoomA"]:
		main.get_node("Room/Electric/" + b).set_switched(true)
	var stage := {"MannequinMale": [Vector3(7.62, 0, -0.38), 90.0, "escape_pound"],
		"MannequinFemale": [Vector3(7.42, 0, 0.36), 96.0, "escape_pull"],
		"MannequinChild": [Vector3(7.08, 0, -0.02), 62.0, "child_reach"]}
	for n in stage:
		main.get_node(n).place_scripted(stage[n][0], deg_to_rad(stage[n][1]), stage[n][2])
	_view(Vector3(5.0, 0, 0.75), -105.0, -6.0)
	await _shot("a_escape")
	_view(Vector3(6.2, 0, -0.75), -60.0, -12.0)
	await _shot("a2_escape_side")
	for n in stage:
		main.get_node(n).collapse(Vector3(randf_range(-1.5, -0.5), -7.0, randf_range(-0.6, 0.6)))
	await create_timer(4.0).timeout
	_view(Vector3(5.3, 0, 0.4), -100.0, -20.0)
	await _shot("b_collapsed")
	# sink spiders
	var enc = main.get_node("Encounters/Sink")
	var rng := RandomNumberGenerator.new()
	for i in 26:
		enc._release_spider(main.get_node("Creatures"), rng, i)
	await create_timer(0.2).timeout
	_view(Vector3(0.9, 0, -3.75), 90.0, -48.0)
	await _shot("c_sink")
	quit()
