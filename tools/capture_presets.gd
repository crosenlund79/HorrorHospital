extends SceneTree
## Operation 009: renders fixed views of the ward under each graphics preset and prints
## render statistics (draw calls, objects, primitives, video and texture memory, frame time)
## per view and preset. The player's settings file is restored afterwards.
##
##   godot --path . --resolution 1280x720 --script tools/capture_presets.gd -- <out_dir> <presets> [views]
##   presets: comma-separated indices (0 Performance .. 4 Ultra); views: corridor,bathroom
##
## Frame times from a software rasteriser compare only with each other.

const VIEWS := {
	"corridor": [Vector3(7.3, 0, 0.0), 90.0, -4.0],
	"bathroom": [Vector3(3.6, 0, 1.7), 135.0, -8.0],
	"ward": [Vector3(-0.7, 0, -3.9), 90.0, -6.0],
}

var _out := "."
var _presets: Array = []
var _views: Array = ["corridor"]
var _saved := PackedByteArray()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "."
	_presets = Array(args[1].split(",")).map(func(x): return int(x)) if args.size() > 1 else [3, 0]
	if args.size() > 2:
		_views = Array(args[2].split(","))
	if FileAccess.file_exists(GameSettings.PATH):
		_saved = FileAccess.get_file_as_bytes(GameSettings.PATH)
	change_scene_to_file("res://src/app/main.tscn")
	_run.call_deferred()


func _run() -> void:
	await create_timer(0.5).timeout
	var main := current_scene
	for n in ["OpeningSequence", "DarknessWatcher", "Creatures", "Encounters", "OtherPresence"]:
		var e := main.get_node_or_null(n)
		if e:
			e.process_mode = Node.PROCESS_MODE_DISABLED
	for c in main.get_node("Creatures").get_children():
		(c as Node3D).visible = false
	for m in get_nodes_in_group(&"mannequins"):
		(m as Node3D).visible = false
		(m as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node3D = main.get_node("Player")
	print("renderer ", RenderingServer.get_current_rendering_method())
	print("view,preset,draw_calls,objects,primitives,video_mem_mb,texture_mem_mb,frame_ms,mean_lum")
	for nm in _views:
		var v: Array = VIEWS[nm]
		player.global_position = v[0]
		player.set("velocity", Vector3.ZERO)
		player.set("_yaw", deg_to_rad(v[1]))
		player.set("_pitch", deg_to_rad(v[2]))
		player.call("_apply_view")
		for p in _presets:
			GraphicsSettings.set_preset(p)
			GameSettings.apply(self)
			await create_timer(5.0).timeout
			var t0 := Time.get_ticks_usec()
			for i in 12:
				await process_frame
			var ms := (Time.get_ticks_usec() - t0) / 12000.0
			await RenderingServer.frame_post_draw
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [_out, nm, GraphicsSettings.PRESET_NAMES[p]])
			var small := img.duplicate() as Image
			small.resize(128, 72)
			var lum := 0.0
			for y in 72:
				for x in 128:
					lum += small.get_pixel(x, y).get_luminance()
			print("%s,%s,%d,%d,%d,%.1f,%.1f,%.1f,%.4f" % [nm, GraphicsSettings.PRESET_NAMES[p],
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				ms, lum / (128.0 * 72.0)])
	if _saved.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	else:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_buffer(_saved)
		f.close()
	await main.call("shutdown_audio")
	quit()
