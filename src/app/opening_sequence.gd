class_name OpeningSequence
extends Node
## The opening of a new game (Operation 004): Claire comes to in the hospital. Her eyes
## open heavily (a blink or two), the picture is blurred and doubled and the world sounds
## muffled (the [VisionDistortion] also dulls the World bus); she breathes, mutters to
## herself, gently shakes her head and lifts it, and focus and sound come back. Control
## returns as her vision steadies. Plays only for a new game started from the menu
## ([member GameSettings.new_game]) or with [member force]; a missing recording just
## leaves its subtitle.

signal finished

@export var force := false
## Head hanging at the start (degrees below level).
@export var start_pitch_deg := 24.0

var running := false
var _black: ColorRect
var _player: FirstPersonPlayer


func _ready() -> void:
	if not (force or GameSettings.new_game):
		return
	GameSettings.new_game = false
	running = true
	var layer := CanvasLayer.new()
	layer.layer = 105
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)
	_player = get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
	if _player:
		_player.movement_enabled = false
		_player.look_enabled = false
		_player.set_pitch(-deg_to_rad(start_pitch_deg))
		_player.sway_amount = 0.7
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var vd := VisionDistortion.of(tree)
	if vd:
		vd.set_amount(1.0)
	var mono := Monologue.of(tree)
	var breathing := _breathing()
	await _wait(0.9)
	_play_own("claire_wake")
	if breathing:
		breathing.excite(0.75)
	# eyes open heavily, close again, then stay open
	await _eyes(0.45, 2.2)
	await _wait(0.5)
	await _eyes(0.9, 0.3)
	await _wait(0.4)
	_eyes(0.12, 1.6)
	if vd:
		vd.fade_to(0.75, 3.0)
	await _wait(1.8)
	if mono:
		await mono.say_and_wait("wake_01")
	await _wait(0.7)
	# a gentle shake of the head, then she lifts it
	await _shake_head()
	_eyes(0.0, 2.0)
	if vd:
		vd.fade_to(0.35, 2.6)
	if _player:
		var tw := create_tween()
		tw.tween_method(_player.set_pitch, _player.get_pitch(), -deg_to_rad(3.0), 2.6) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(_player, "sway_amount", 0.3, 2.6)
	await _wait(2.4)
	if mono:
		await mono.say_and_wait("wake_02")
	# focus and hearing settle; control returns as the picture steadies
	if vd:
		vd.fade_to(0.0, 3.2)
	if _player:
		_player.look_enabled = true
		create_tween().tween_property(_player, "sway_amount", 0.0, 3.2)
	await _wait(1.6)
	if _player:
		_player.movement_enabled = true
	await _wait(1.6)
	running = false
	finished.emit()


func _shake_head() -> void:
	if _player == null:
		return
	var tw := create_tween()
	for k in [Vector2(0.11, 0.02), Vector2(-0.12, -0.01), Vector2(0.07, 0.015), Vector2(-0.03, 0.0), Vector2.ZERO]:
		tw.tween_property(_player, "look_offset", k, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Eyelids: 0 = open, 1 = closed.
func _eyes(closed: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", closed, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _breathing() -> PlayerBreathing:
	var p := get_tree().get_first_node_in_group(&"player")
	if p == null:
		return null
	var found := p.find_children("*", "PlayerBreathing", true, false)
	return found[0] as PlayerBreathing if not found.is_empty() else null


## One of Claire's own sounds (close, non-spatial, Ambience bus, like her breathing).
func _play_own(sound: String) -> void:
	var set_ := AssetResolver.shared().get_audio_set(sound)
	if set_.is_empty():
		return
	var p := AudioStreamPlayer.new()
	p.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	p.stream = set_[randi() % set_.size()]
	p.volume_db = float(AudioDirector.level(sound)[0]) + AssetResolver.norm_db(p.stream)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
