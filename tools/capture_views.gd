extends SceneTree
## Operation 007: matched before/after captures. Renders a fixed set of views of the ward
## and the basement, each in the clean and the found-footage view, with the mannequins,
## creatures and lightning held still so the pictures compare. Prints render statistics per
## view (draw calls, objects, primitives, video and texture memory, mean frame time).
##
##   godot --path . --resolution 1280x720 --script tools/capture_views.gd -- <out_dir> [name ...]
##
## Frame times from a software rasteriser are only comparable with each other.

const VIEWS := {
	# name: [position, yaw (deg, 90 faces -X), pitch (deg)]
	"corridor": [Vector3(7.3, 0, 0.0), 90.0, -4.0],
	"ward": [Vector3(-0.7, 0, -3.9), 90.0, -6.0],
	"room_a": [Vector3(3.6, 0, -1.7), 30.0, -8.0],
	"bathroom": [Vector3(3.6, 0, 1.7), 135.0, -8.0],
	"nurses": [Vector3(-0.6, 0, 1.7), 135.0, -8.0],
	"burn_ward": [Vector3(4.6, 0, -1.7), -30.0, -8.0],
	"basement": [Vector3(5.2, -14.4, -1.6), 90.0, -5.0],
}

var _out := "."
var _names: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "."
	for i in range(1, args.size()):
		_names.append(args[i])
	if _names.is_empty():
		_names = VIEWS.keys()
	change_scene_to_file("res://src/app/main.tscn")
	_run.call_deferred()


func _still(main: Node) -> void:
	for t in main.find_children("*", "EventTrigger", true, false):
		t.process_mode = Node.PROCESS_MODE_DISABLED
	for n in ["OpeningSequence", "DarknessWatcher", "Creatures", "Encounters"]:
		var e := main.get_node_or_null(n)
		if e:
			e.process_mode = Node.PROCESS_MODE_DISABLED
	for c in main.get_node("Creatures").get_children():
		(c as Node3D).visible = false
	for n in main.find_children("*", "", true, false):
		var s = n.get_script()
		if s and String(s.resource_path).ends_with("storm.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED


func _run() -> void:
	await create_timer(0.5).timeout
	var main := current_scene
	_still(main)
	var player: Node3D = main.get_node("Player")
	var footage = main.get_node("FootagePipeline")
	var elevator = main.get_node("Elevator")
	print("view,mode,draw_calls,objects,primitives,video_mem_mb,texture_mem_mb,frame_ms,mean_lum,dark_frac")
	for nm in _names:
		var v: Array = VIEWS[nm]
		var bsm := String(nm).begins_with("basement")
		elevator.call("_show_level", -1 if bsm else 3)
		for m in get_nodes_in_group(&"mannequins"):
			(m as Node3D).visible = false
			(m as Node).process_mode = Node.PROCESS_MODE_DISABLED
		player.global_position = v[0]
		player.set("velocity", Vector3.ZERO)
		player.set("_yaw", deg_to_rad(v[1]))
		player.set("_pitch", deg_to_rad(v[2]))
		player.call("_apply_view")
		for ff in [false, true]:
			footage.set_enabled(ff)
			await create_timer(4.0).timeout
			var t0 := Time.get_ticks_usec()
			for i in 20:
				await process_frame
			var ms := (Time.get_ticks_usec() - t0) / 20000.0
			await RenderingServer.frame_post_draw
			var img := root.get_viewport().get_texture().get_image()
			var mode := "ff" if ff else "clean"
			img.save_png("%s/%s_%s.png" % [_out, nm, mode])
			var small := img.duplicate() as Image
			small.resize(128, 72)
			var lum := 0.0
			var dark := 0
			for y in 72:
				for x in 128:
					var l := small.get_pixel(x, y).get_luminance()
					lum += l
					if l < 0.04:
						dark += 1
			print("%s,%s,%d,%d,%d,%.1f,%.1f,%.1f,%.4f,%.3f" % [nm, mode,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				ms, lum / (128.0 * 72.0), dark / (128.0 * 72.0)])
	quit()
