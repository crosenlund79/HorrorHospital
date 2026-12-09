extends MemoryModule
## Memory #5203 "Three Lamps" (R001 demonstration): a dark sitting room with three standard
## lamps, their shades red, green and blue, and on the wall a small painting of three
## coloured lights in a row. Pull the cords in the painting's order and the room stays lit:
## passed (it grants access to this floor's way up). A wrong cord puts every lamp out; the
## second time, the memory is failed.

const COLORS := {"red": Color(0.85, 0.2, 0.15), "green": Color(0.2, 0.7, 0.3), "blue": Color(0.2, 0.4, 0.9)}

var _order: Array = ["green", "red", "blue"]
var _pulled: Array = []
var _mistakes := 0
var _lights := {}
var _busy := false


func _on_begin() -> void:
	_order = context.setting("order", _order)
	MemoryKit.environment(self, Color(0.3, 0.32, 0.42), 0.06, 0.008)
	MemoryKit.room(self, Vector3(-3.0, 0, -2.6), Vector3(3.0, 2.7, 2.6), {"floor": "floor_ward"})
	MemoryKit.box(self, Vector3(0, 0.005, 0), Vector3(2.6, 0.01, 1.8), MemoryKit.flat(Color(0.18, 0.16, 0.2), 1.0), false)
	MemoryKit.box(self, Vector3(-0.2, 0.42, 1.9), Vector3(2.0, 0.84, 0.8), MemoryKit.flat(Color(0.25, 0.2, 0.18), 0.95))
	MemoryKit.omni(self, Vector3(0, 2.4, 0), Color(0.6, 0.65, 0.8), 0.12, 6.0, false)
	var spots := [Vector3(-2.2, 0, -1.6), Vector3(0.0, 0, -2.1), Vector3(2.2, 0, -1.6)]
	var names: Array = ["red", "blue", "green"]
	for i in 3:
		_lamp(spots[i], names[i])
	_painting(Vector3(0, 1.6, 2.58))
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(2.85, 0, 0.9)))
	out.set_intensity(0.5)
	out.entered.connect(abandon)


func _lamp(at: Vector3, color_name: String) -> void:
	var c: Color = COLORS[color_name]
	var root := Node3D.new()
	root.position = at
	add_child(root)
	MemoryKit.cylinder(root, Vector3(0, 0.02, 0), 0.16, 0.04, "brass")
	MemoryKit.cylinder(root, Vector3(0, 0.75, 0), 0.015, 1.5, "brass")
	var shade := MemoryKit.cylinder(root, Vector3(0, 1.55, 0), 0.24, 0.32, MemoryKit.flat(c.darkened(0.3), 0.9, 0.0, c, 0.0), 0.14)
	MemoryKit.collider(root, Vector3(0, 0.8, 0), Vector3(0.3, 1.6, 0.3))
	var cord := MemoryKit.cylinder(root, Vector3(0.12, 1.2, 0), 0.004, 0.36, MemoryKit.flat(Color(0.7, 0.62, 0.45)))
	var knob := MemoryKit.sphere(root, Vector3(0.12, 1.02, 0), 0.015, "brass")
	var light := MemoryKit.omni(root, Vector3(0, 1.45, 0), c.lerp(Color.WHITE, 0.35), 0.0, 4.5, true)
	_lights[color_name] = [light, shade]
	var it := MemoryKit.usable(root, Vector3(0.12, 1.1, 0), Vector3(0.25, 0.4, 0.25), "Pull the cord", [knob, cord])
	it.used.connect(func(_by): _pull(color_name, root.global_position + Vector3(0, 1.2, 0)))


func _painting(at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = PI
	add_child(p)
	MemoryKit.box(p, Vector3(0, 0, -0.01), Vector3(0.9, 0.55, 0.03), "wood_varnish", false)
	MemoryKit.box(p, Vector3(0, 0, 0.006), Vector3(0.8, 0.45, 0.004), MemoryKit.flat(Color(0.1, 0.1, 0.12), 0.9), false)
	for i in 3:
		var c: Color = COLORS[_order[i]]
		MemoryKit.sphere(p, Vector3(-0.24 + 0.24 * i, 0.0, 0.012), 0.05, MemoryKit.flat(c, 0.6, 0.0, c, 0.8))
	MemoryKit.omni(p, Vector3(0, 0.5, 0.4), Color(0.9, 0.9, 1.0), 0.25, 1.6, false)


func _pull(color_name: String, at: Vector3) -> void:
	if _busy or is_finished() or _pulled.has(color_name):
		return
	play_sound("pullcord_click", at)
	_set_lamp(color_name, true)
	_pulled.append(color_name)
	if _pulled[_pulled.size() - 1] != _order[_pulled.size() - 1]:
		_busy = true
		_mistakes += 1
		await get_tree().create_timer(0.7).timeout
		play_sound("mem_wrong", Vector3(0, 1.6, 0))
		for n in _lights:
			_set_lamp(n, false)
		_pulled.clear()
		if _mistakes >= 2:
			thought("Everything goes dark at once, and stays dark.", 3.5)
			await get_tree().create_timer(2.5).timeout
			fail_memory()
			return
		thought("All of them, out. Not in that order, then.", 3.5)
		_busy = false
	elif _pulled.size() == _order.size():
		play_sound("mem_chime", Vector3(0, 1.6, 0))
		thought("There. That's how it was.", 3.0)
		await get_tree().create_timer(3.0).timeout
		pass_memory({"grant_access": context.setting("grant", [])})


func _set_lamp(color_name: String, on: bool) -> void:
	var l: OmniLight3D = _lights[color_name][0]
	var shade: MeshInstance3D = _lights[color_name][1]
	create_tween().tween_property(l, "light_energy", 1.1 if on else 0.0, 0.15)
	(shade.material_override as StandardMaterial3D).emission_energy_multiplier = 1.2 if on else 0.0


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		pass_memory({"grant_access": context.setting("grant", [])})
	else:
		finish(outcome)
