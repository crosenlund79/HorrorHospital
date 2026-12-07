class_name PerformanceOverlay
extends CanvasLayer
## Operation 009: optional developer overlay (Settings > Display, or F9): current, average
## and 1% low frame rate, frame time, CPU and GPU time of the 3D view where the renderer
## measures them, the rendering method and driver, the graphics preset and the internal 3D
## resolution. Averages cover the last few seconds. Added by the main menu and the game.

const LAYER := 125
const GROUP := &"performance_overlay"
const WINDOW := 600          # frames kept for the average and the 1% low

var _label: Label
var _times := PackedFloat32Array()
var _head := 0
var _count := 0
var _refresh := 0.0
var _rid: RID


func _ready() -> void:
	layer = LAYER
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.62)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_label)
	_times.resize(WINDOW)
	_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_rid, true)
	refresh_visibility()


## Follows the setting (display/overlay).
func refresh_visibility() -> void:
	visible = bool(GameSettings.get_value("display", "overlay"))


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F9:
		GameSettings.set_value("display", "overlay", not visible)
		refresh_visibility()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_times[_head] = delta
	_head = (_head + 1) % WINDOW
	_count = mini(_count + 1, WINDOW)
	if not visible:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.25
	_label.text = _text(delta)


func _text(delta: float) -> String:
	var n := _count
	var sorted := _times.slice(0, n) if n < WINDOW else _times.duplicate()
	var total := 0.0
	for t in sorted:
		total += t
	sorted.sort()
	var worst := maxi(1, n / 100)
	var worst_total := 0.0
	for i in worst:
		worst_total += sorted[n - 1 - i]
	var avg_fps := n / maxf(total, 1e-6)
	var low_fps := worst / maxf(worst_total, 1e-6)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(_rid) + RenderingServer.get_frame_setup_time_cpu()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(_rid)
	var script_ms := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var internal := Vector2i(Vector2(get_viewport().get_visible_rect().size) * get_viewport().scaling_3d_scale)
	var preset: String = GraphicsSettings.PRESET_NAMES[clampi(GraphicsSettings.preset(), 0, 5)]
	var lines := PackedStringArray([
		"FPS %d   avg %.0f   1%% low %.0f" % [Engine.get_frames_per_second(), avg_fps, low_fps],
		"Frame %.2f ms" % (delta * 1000.0),
		"CPU %.2f ms render + %.2f ms game" % [cpu, script_ms],
		("GPU %.2f ms" % gpu) if gpu > 0.0 else "GPU n/a (not measured by this renderer)",
		"%s · %s" % [GraphicsSettings.current_renderer_name(), RenderingServer.get_current_rendering_driver_name()],
		"Preset %s · 3D %dx%d" % [preset, internal.x, internal.y],
	])
	if Engine.max_fps > 0:
		lines.append("FPS cap %d" % Engine.max_fps)
	return "\n".join(lines)
