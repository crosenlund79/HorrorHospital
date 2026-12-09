extends MemoryModule
## Memory #4711 "Ward Rounds" (R001 demonstration): one doorway, a whole hospital floor
## behind it - the old ward (corridor, shared ward, patient rooms, bathroom, nurses'
## station) reused as this memory's environment, with none of its old encounters. Three
## faint fragments of light are scattered through the rooms; gathering all three before
## stepping back through the way out passes the memory (it grants access to the floor's way
## up). Leaving earlier abandons it.

const FRAGMENTS := [
	[Vector3(-5.6, 1.15, -3.6), "A trolley's wheel squeaking. Someone counting under their breath."],
	[Vector3(6.3, 1.15, -4.3), "A radio somewhere, too quiet to follow."],
	[Vector3(1.9, 1.15, 3.1), "Somebody said a name in here. It's gone again."],
]

var _found := 0
var _exit: MemoryPortal


func _on_begin() -> void:
	# The ward is reused as scenery only: none of the old hospital's systems are wired here,
	# and its antique camera pickup is removed so the legacy camera cannot be acquired.
	for n in find_children("*", "Node3D", true, false):
		if n is CameraPickup:
			n.queue_free()
	for f in FRAGMENTS:
		_fragment(f[0], f[1])
	_exit = MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(7.72, 0.0, 0.0)))
	_exit.set_intensity(0.45)
	_exit.start_hum()
	_exit.entered.connect(_leave)


func _fragment(at: Vector3, words: String) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var glow := MemoryKit.sphere(root, Vector3.ZERO, 0.07, MemoryKit.flat(Color(0.7, 0.85, 1.0), 0.2, 0.0, Color(0.6, 0.8, 1.0), 6.0))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := MemoryKit.omni(root, Vector3.ZERO, Color(0.6, 0.78, 1.0), 0.6, 2.4, false)
	var it := MemoryKit.usable(root, Vector3.ZERO, Vector3(0.5, 0.5, 0.5), "Reach for the light", [glow])
	# Bound to the glow itself: a looping tween owned by the memory would outlive the glow
	# once the fragment is gathered and freed, and an infinite tween whose target is gone
	# finishes every step instantly - an endless loop that froze the release build (R002).
	var tw := glow.create_tween().set_loops()
	tw.tween_property(glow, "position:y", 0.05, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "position:y", -0.05, 1.6).set_trans(Tween.TRANS_SINE)
	it.used.connect(func(_by):
		it.enabled = false
		play_sound("mem_chime", root.global_position)
		_found += 1
		thought(words, 4.0)
		tw.kill()
		var fade := create_tween().set_parallel()
		fade.tween_property(light, "light_energy", 0.0, 1.2)
		fade.tween_property(glow, "scale", Vector3.ONE * 0.01, 1.2)
		fade.chain().tween_callback(root.queue_free)
		if _found == FRAGMENTS.size():
			_exit.set_intensity(1.0)
			get_tree().create_timer(4.5).timeout.connect(func():
				if is_instance_valid(self) and is_inside_tree():
					thought("That's all of it. The way out is brighter now.", 4.0)))


func _leave() -> void:
	if _found >= FRAGMENTS.size():
		pass_memory({"recovered": ["ward_rounds"], "grant_access": context.setting("grants", [])})
	else:
		abandon()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		_found = FRAGMENTS.size()
		_leave()
	else:
		finish(outcome)
