class_name PrologueEnd
extends Node
## End of the hospital sequence (Operation 003): opening the door at the east end of the
## corridor (the former stairwell exit) ends the prologue - no objectives come first.
## Her hand takes the handle, the latch gives and the door begins to open; the picture
## fades to black, the sound with it, "End of Prologue" appears, and the cabin follows.

@export var door_path: NodePath
@export var next_scene := "res://src/cabin/cabin.tscn"
@export var fade_seconds := 2.6
@export var card_seconds := 5.0

var _done := false
var _black: ColorRect
var _card: Label


func _ready() -> void:
	var door := get_node_or_null(door_path)
	if door:
		door.set("opens", true)
		door.connect("interacted", _on_open)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 0.0
	layer.add_child(_black)
	_card = Label.new()
	_card.text = "End of Prologue"
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.add_theme_font_size_override("font_size", 30)
	_card.add_theme_color_override("font_color", Color(0.82, 0.82, 0.8))
	_card.add_theme_constant_override("outline_size", 0)
	_card.modulate.a = 0.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_card)


func _on_open(_by: Node) -> void:
	if _done:
		return
	_done = true
	var tree := get_tree()
	var p := tree.get_first_node_in_group(&"player")
	if p:
		p.set("movement_enabled", false)
		p.set("look_enabled", false)
	var door := get_node_or_null(door_path) as Node3D
	var ad := AudioDirector.of(tree)
	if ad and door:
		ad.play_at("door_open", door.global_position + Vector3(0, 1.0, 0), {"pitch": 0.86, "gain_db": 2.0})
	var music := MusicDirector.of(tree)
	if music:
		music.stop(fade_seconds + 1.0)
	var amb := AmbienceDirector.of(tree)
	if amb:
		amb.stop(fade_seconds + 1.0)
	var master := AudioServer.get_bus_index("Master")
	var start_db := AudioServer.get_bus_volume_db(master)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(_black, "modulate:a", 1.0, fade_seconds).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(v: float): AudioServer.set_bus_volume_db(master, lerpf(start_db, -60.0, v)),
			0.0, 1.0, fade_seconds + 0.6)
	tw.tween_interval(1.2)
	tw.tween_property(_card, "modulate:a", 1.0, 1.6)
	tw.tween_interval(card_seconds - 3.2)
	tw.tween_property(_card, "modulate:a", 0.0, 1.6)
	tw.tween_interval(1.0)
	tw.tween_callback(_next)


func _next() -> void:
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)
