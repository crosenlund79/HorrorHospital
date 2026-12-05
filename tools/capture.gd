extends SceneTree
## Dev tool: renders screenshots of the main scene from given viewpoints.
## godot --path . --script tools/capture.gd -- out_dir "x,y,z,yaw_deg,pitch_deg[,ff][,flash]" ...
## ff: 1 = found-footage on (default), 0 = clean. flash: 1 = trigger lightning first.

var _shots: Array = []
var _out := "."


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	for i in range(1, args.size()):
		_shots.append(args[i])
	change_scene_to_file("res://src/app/main.tscn")
	_run.call_deferred()


func _run() -> void:
	await create_timer(0.5).timeout
	var main := current_scene
	var player: Node3D = main.get_node("Player")
	var footage = main.get_node("FootagePipeline")
	var idx := 0
	for s in _shots:
		var p: PackedStringArray = s.split(",")
		player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		player.set("_yaw", deg_to_rad(float(p[3])))
		player.get_node("Head").rotation.y = deg_to_rad(float(p[3]))
		player.get_node("Head/Mount").rotation.x = deg_to_rad(float(p[4]))
		player.set("_pitch", deg_to_rad(float(p[4])))
		footage.set_enabled(p.size() < 6 or p[5] != "0")
		var flash := p.size() > 6 and p[6] == "1"
		await create_timer(4.0).timeout
		if flash:
			main.get_node("Room/Storm").call("strike", 0.6)
			await create_timer(0.07).timeout
		var img := root.get_viewport().get_texture().get_image()
		var path := "%s/shot_%02d.png" % [_out, idx]
		img.save_png(path)
		print("saved ", path)
		idx += 1
	quit()
