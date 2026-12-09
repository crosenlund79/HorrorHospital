class_name HallMap
extends Node3D
## The wall-mounted floor plan of the Hall of Memories (R001): headed "CLAIRE", it shows
## the hallway and every memory door, identified only by its numerical memory ID. With
## Cheat Mode on it adds each door's internal name, room type (ordinary / GOAL / WRONG
## TURN, colour-coded), access and completion status, from the memories' metadata only.
## Drawn once into a SubViewport (redrawn when something changes); E shows it up close.

signal examined

const SIZE := Vector2(1.3, 0.86)
const PX := Vector2i(1560, 1032)

var data := {}          # set by the hallway: see [method Hallway._map_data]
var _vp: SubViewport
var _canvas: _MapCanvas
var _overlay: CanvasLayer


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = PX
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.disable_3d = true
	add_child(_vp)
	_canvas = _MapCanvas.new()
	_canvas.size = Vector2(PX)
	_canvas.map = self
	_vp.add_child(_canvas)
	# frame, backing board, the sheet under glass
	MemoryKit.box(self, Vector3(0, 0, -0.012), Vector3(SIZE.x + 0.1, SIZE.y + 0.1, 0.022), MemoryKit.flat(Color(0.16, 0.11, 0.07), 0.55), false)
	var quad := QuadMesh.new()
	quad.size = SIZE
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = quad
	sheet.position = Vector3(0, 0, 0.0015)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _vp.get_texture()
	m.roughness = 0.42
	m.metallic_specular = 0.6
	sheet.material_override = m
	add_child(sheet)
	var it := MemoryKit.usable(self, Vector3(0, 0, 0.06), Vector3(SIZE.x, SIZE.y, 0.12), "Examine map")
	it.used.connect(func(_by): _examine())


func redraw() -> void:
	if _canvas:
		_canvas.queue_redraw()
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _examine() -> void:
	examined.emit()
	if _overlay:
		return
	_overlay = CanvasLayer.new()
	_overlay.layer = 60
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.6)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(veil)
	var tr := TextureRect.new()
	tr.texture = _vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 80
	tr.offset_right = -80
	tr.offset_top = 60
	tr.offset_bottom = -60
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(tr)
	add_child(_overlay)
	var p := get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
	if p:
		p.movement_enabled = false
		p.look_enabled = false
	# any key / button / E closes it (a moment later, so the E that opened it doesn't)
	_opened_at = Time.get_ticks_msec()


var _opened_at := 0


func _input(event: InputEvent) -> void:
	if _overlay == null or Time.get_ticks_msec() - _opened_at < 300:
		return
	var close: bool = event.is_action_pressed("interact") or event.is_action_pressed("quit") \
		or event.is_action_pressed("move_forward") or event.is_action_pressed("move_back") \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed)
	if close:
		get_viewport().set_input_as_handled()
		close_overlay()


func close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null
		var p := get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
		if p:
			p.movement_enabled = true
			p.look_enabled = true


func _exit_tree() -> void:
	close_overlay()


## The plan itself.
class _MapCanvas extends Control:
	var map: HallMap
	const PAPER := Color(0.86, 0.83, 0.74)
	const INK := Color(0.14, 0.13, 0.12)
	const FAINT := Color(0.14, 0.13, 0.12, 0.35)

	func _draw() -> void:
		var d: Dictionary = map.data
		var font := ThemeDB.fallback_font
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		# foxing and a fold
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711
		for i in 40:
			draw_circle(Vector2(rng.randf() * w, rng.randf() * h), rng.randf_range(3, 22), Color(0.55, 0.42, 0.25, rng.randf_range(0.02, 0.07)))
		draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Color(0, 0, 0, 0.05), 3)
		draw_rect(Rect2(Vector2(24, 24), size - Vector2(48, 48)), INK, false, 3)
		draw_string(font, Vector2(0, 118), "CLAIRE", HORIZONTAL_ALIGNMENT_CENTER, w, 96, INK)
		draw_line(Vector2(w * 0.36, 140), Vector2(w * 0.64, 140), INK, 2)
		var cheat: bool = d.get("cheat", false)
		if d.get("elevation_label", "") != "":
			draw_string(font, Vector2(0, 178), String(d["elevation_label"]), HORIZONTAL_ALIGNMENT_CENTER, w, 26, FAINT)
		if d.is_empty():
			return
		var x0: float = d["x_west"]
		var x1: float = d["x_east"]
		var margin := 110.0
		var sx := (w - margin * 2) / (x1 - x0)
		var cy := h * 0.56
		var half := 70.0
		var X := func(x: float) -> float: return margin + (x - x0) * sx
		# corridor walls
		var top := cy - half
		var bot := cy + half
		draw_rect(Rect2(Vector2(X.call(x0), top), Vector2((x1 - x0) * sx, half * 2)), Color(1, 1, 1, 0.12))
		draw_line(Vector2(X.call(x0), top), Vector2(X.call(x1), top), INK, 5)
		draw_line(Vector2(X.call(x0), bot), Vector2(X.call(x1), bot), INK, 5)
		draw_line(Vector2(X.call(x0), top), Vector2(X.call(x0), bot), INK, 5)
		draw_line(Vector2(X.call(x1), top), Vector2(X.call(x1), bot), INK, 5)
		# the door she came through
		var ex: Vector2 = d["entry"]
		draw_rect(Rect2(Vector2(X.call(ex.x), bot - 4), Vector2((ex.y - ex.x) * sx, 8)), PAPER)
		draw_line(Vector2(X.call(ex.x), bot + 2), Vector2(X.call(ex.y), bot + 2), FAINT, 2)
		# you are here (the map's own place on the north wall)
		var here := Vector2(X.call(float(d["here"])), top + 26)
		draw_circle(here, 9, Color(0.55, 0.08, 0.06))
		draw_string(font, here + Vector2(-120, 36), "YOU ARE HERE", HORIZONTAL_ALIGNMENT_CENTER, 240, 18, Color(0.55, 0.08, 0.06))
		for door in d["doors"]:
			var north: bool = door["north"]
			var a: float = X.call(float(door["x0"]))
			var b: float = X.call(float(door["x1"]))
			var yw := top if north else bot
			draw_rect(Rect2(Vector2(a, yw - 5), Vector2(b - a, 10)), PAPER)
			# the room behind: a small box
			var box_h := 54.0
			var r := Rect2(Vector2(a, yw - box_h - 4), Vector2(b - a, box_h)) if north else Rect2(Vector2(a, yw + 4), Vector2(b - a, box_h))
			draw_rect(r, INK, false, 3)
			var id_y := r.position.y + 37
			draw_string(font, Vector2(r.position.x - 40, id_y), "#%d" % int(door["id"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80, 30, INK)
			if cheat:
				var col: Color = door["type_color"]
				var lines: PackedStringArray = door["cheat"]
				var ty := (r.position.y - 16 - 26.0 * (lines.size() - 1)) if north else (r.end.y + 30)
				for i in lines.size():
					draw_string(font, Vector2(r.get_center().x - 160, ty + i * 26.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 320, 20 if i > 0 else 22, col if i < 2 else INK)
		if cheat:
			draw_string(font, Vector2(0, h - 44), "CHEAT MODE — memory metadata shown", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.6, 0.1, 0.05))
