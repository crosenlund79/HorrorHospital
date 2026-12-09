class_name OpeningSequence
extends Node
## The opening of a new game (Operation 013 — The Awakening; it replaces the hospital
## awakening of Operation 004). The menu's camera has flown across the lake into the lit
## cabin window ([MainMenu]); its warm glow gives way to Claire's own bathroom
## ([CabinBathroom]), seen through her eyes. She sits on the toilet, stands, goes to the
## washstand, looks at herself ("I look like I haven't slept in a week"), looks down,
## shakes her head and closes her eyes. When she opens them almost nothing has changed:
## a thread of frost in the mirror's corners and along the window panes, the lamps a shade
## colder, the room a little quieter. She turns, opens the door and walks out - into the
## hospital corridor. The door swings to behind her and is the hospital's again. She stops,
## looks left, right, back, round: "Wait... this isn't my cabin." A silence; then control.
## No cut, no effect, no sting: one continuous first-person shot.
##
## Plays only for a new game started from the menu ([member GameSettings.new_game]) or with
## [member force]; a missing recording just leaves its subtitle. The Other Presence waits
## for [signal finished] (it checks [member running]).
##
## R001.1: holding Space ([SkipPrompt]) skips it: every outstanding step and line is
## cancelled, her bathroom is handed back, and she stands where the opening leaves her, in
## control ([method skip]).

signal finished

@export var force := false

## The warm glow of the cabin window the menu's camera flies into (the menu ends on it).
const GLOW := Color(1.0, 0.74, 0.47)
## Eye height while sitting, and the eye's offset from where she will stand.
const SEATED_EYE := Vector3(0.0, 1.13, 0.44)
const LEAN_EYE := Vector3(0.0, 1.0, 0.2)
## Where she stops in the corridor, and the point before the door's swing.
const CORRIDOR_STOP := Vector3(1.06, 0.0, 0.14)
const BEFORE_DOOR := Vector3(1.06, 0.0, 2.45)
## Walking pace (share of her normal walking speed): unhurried, at home.
const PACE := 0.88

var running := false
var bathroom: CabinBathroom

var _layer: CanvasLayer
var _veil: ColorRect
var _lids: ColorRect
var _player: FirstPersonPlayer
var _body: Node3D
var _head_rest := Vector3(0.0, 1.54, 0.0)
var _cabin_tone: AudioStreamPlayer
var _cabin_tone_db := 0.0
var _emitters := {}          # SpatialEmitter -> volume before the opening
var _triggers: Array[EventTrigger] = []
var _crossed := false
var _skipped := false
var _tweens: Array[Tween] = []
var _prompt: SkipPrompt


func _ready() -> void:
	if not (force or GameSettings.new_game):
		return
	GameSettings.new_game = false
	running = true
	_prompt = SkipPrompt.new()
	_prompt.name = "SkipPrompt"
	add_child(_prompt)
	_prompt.skipped.connect(skip)
	_layer = CanvasLayer.new()
	_layer.layer = 105
	add_child(_layer)
	_veil = _rect(GLOW, 1.0)
	_lids = _rect(Color.BLACK, 0.0)
	_player = get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
	if _player:
		_player.movement_enabled = false
		_player.look_enabled = false
		_player.velocity = Vector3.ZERO
		_player.global_position = CabinBathroom.STAND_AT_TOILET
		_head_rest = _player.head.position
		_player.head.position = SEATED_EYE
		_player.set_yaw(deg_to_rad(6.0))
		_player.set_pitch(deg_to_rad(-5.0))
		_body = _player.get_node_or_null("Body") as Node3D
		if _body:
			_body.visible = false
	_setup.call_deferred()


func _rect(c: Color, alpha: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.modulate.a = alpha
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(r)
	return r


## Builds her bathroom over the hospital's and quiets the hospital (after the scene is ready).
func _setup() -> void:
	var main := get_parent()
	bathroom = CabinBathroom.new()
	bathroom.name = "CabinBathroom"
	main.add_child(bathroom)
	# (R001: the Hall of Memories hub names its own hallway as the room behind the door)
	var room: Node3D = main.call("opening_room") if main.has_method("opening_room") else main.get_node_or_null("Room")
	bathroom.conceal(room)
	var tree := get_tree()
	# the hospital's own sound waits: no drones, no music, no occurrences, no dripping tap
	var amb := AmbienceDirector.of(tree)
	if amb:
		amb.duck(-60.0, 0.05)
		amb.set_encounter_active(true)
	var music := MusicDirector.of(tree)
	if music:
		music.duck(-80.0, 0.05)
	for e in main.find_children("*", "SpatialEmitter", true, false):
		if _under(e, "Soundscape"):
			_emitters[e] = (e as SpatialEmitter).volume_db
	# no encounter or event fires while the opening runs
	for t in main.find_children("*", "EventTrigger", true, false):
		if (t as EventTrigger).enabled:
			(t as EventTrigger).enabled = false
			_triggers.append(t)
	_stage_mannequins(main)
	_start_cabin_tone()
	_run()


# ---------------------------------------------------------------- the sequence

func _run() -> void:
	var tree := get_tree()
	var mono := Monologue.of(tree)
	var breathing := _breathing()
	# Operation 014: about half the length it was; the same moments, fewer and shorter pauses
	await _wait(0.2)
	if _skipped:
		return
	# 1. the window's glow gives way to her bathroom, as her eyes take in the lamplight
	_fade(_veil, 0.0, 1.6)
	await _wait(1.5)
	if _skipped:
		return
	_creak(Vector3(CabinBathroom.X1, 2.2, 1.7), -4.0)
	# 2. sitting a moment longer: a glance down, back up at the door
	await _look(deg_to_rad(10.0), deg_to_rad(-17.0), 1.0)
	if _skipped:
		return
	await _wait(0.2)
	if _skipped:
		return
	# she stands: leans forward, rises
	if breathing:
		breathing.excite(0.35)
	await _head(LEAN_EYE, deg_to_rad(-24.0), 0.6, Tween.EASE_IN_OUT)
	if _skipped:
		return
	await _head(_head_rest, deg_to_rad(-9.0), 0.85, Tween.EASE_OUT)
	if _skipped:
		return
	if _body:
		_body.visible = true      # (for the mirror: the first-person view never draws it)
	await _wait(0.15)
	if _skipped:
		return
	# to the washstand, and her reflection
	await _walk_to(CabinBathroom.STAND_AT_SINK, deg_to_rad(90.0))
	if _skipped:
		return
	await _look(deg_to_rad(90.0), deg_to_rad(-3.0), 0.7)
	if _skipped:
		return
	await _wait(0.3)
	if _skipped:
		return
	if mono:
		# R001: her words to herself in the mirror
		await mono.say_and_wait("opening_bathroom")
		if _skipped:
			return
	await _wait(0.2)
	if _skipped:
		return
	# she looks down at the basin, gently shakes her head, closes her eyes
	await _look(deg_to_rad(91.0), deg_to_rad(-48.0), 0.9)
	if _skipped:
		return
	await _wait(0.2)
	if _skipped:
		return
	await _shake_head()
	if _skipped:
		return
	await _wait(0.15)
	if _skipped:
		return
	await _lids_to(1.0, 0.35)
	if _skipped:
		return
	# 3. while her eyes are closed: frost, a colder light, a quieter room (no transition)
	if bathroom:
		bathroom.set_frost(true)
		bathroom.set_cold(1.0)
	_diminish()
	await _wait(0.7)
	if _skipped:
		return
	await _lids_to(0.0, 0.55)
	if _skipped:
		return
	await _wait(0.3)
	if _skipped:
		return
	await _look(deg_to_rad(90.0), deg_to_rad(-4.0), 0.8)
	if _skipped:
		return
	await _wait(0.2)
	if _skipped:
		return
	# 4. she turns round and goes to the door, opens it and walks out
	await _walk_to(BEFORE_DOOR, deg_to_rad(2.0))
	if _skipped:
		return
	var door := bathroom.door() if bathroom else null
	if door:
		door.open(-1.0, 1.0, "door_open")
	await _wait(0.3)
	if _skipped:
		return
	await _walk_to(CORRIDOR_STOP, INF, _through_the_door.bind(door))
	if _skipped:
		return
	# she stops; behind her the door swings to and the room is the hospital's again (while
	# she is already looking round, away from it)
	_restore_when_closed(door)
	if breathing:
		breathing.excite(0.5)
	# she looks left, right, back over her shoulder, round
	await _look(deg_to_rad(76.0), deg_to_rad(-2.0), 1.1)
	if _skipped:
		return
	await _wait(0.3)
	if _skipped:
		return
	await _look(deg_to_rad(-84.0), deg_to_rad(1.0), 1.5)
	if _skipped:
		return
	await _wait(0.3)
	if _skipped:
		return
	_player.sway_amount = 0.12
	await _look(deg_to_rad(-170.0), deg_to_rad(-3.0), 1.2)
	if _skipped:
		return
	await _look(deg_to_rad(24.0), deg_to_rad(5.0), 1.6)
	if _skipped:
		return
	if mono:
		await mono.say_and_wait("opening_not_cabin")
		if _skipped:
			return
	# a silence, then she is the player's
	await _wait(0.8)
	if _skipped:
		return
	_finish()


## Called each physics frame of the walk out: crossing the threshold starts the hospital's
## sound; a step later she pulls the door to behind her.
func _through_the_door(at: Vector3, door: Door) -> void:
	if not _crossed and at.z < 1.2:
		_crossed = true
		_into_the_hospital()
	if door and door.is_open() and at.z < 0.62 and door.angle_deg > door.open_angle_deg - 1.0:
		door.close(1.3, "door_close")


func _finish() -> void:
	if _player:
		create_tween().tween_property(_player, "sway_amount", 0.0, 2.0)
		_player.look_enabled = true
		_player.movement_enabled = true
		_player.autopilot = Vector3.ZERO
	for t in _triggers:
		if is_instance_valid(t):
			t.enabled = true
	_triggers.clear()
	var music := MusicDirector.of(get_tree())
	if music:
		music.duck(0.0, 14.0)
	running = false
	if _prompt and is_instance_valid(_prompt):
		_prompt.queue_free()
	_prompt = null
	finished.emit()


## Skips the rest of the opening (held Space): cancels what is still to come, hands her
## bathroom back and leaves her at the opening's end, in control, after a short cut.
func skip() -> void:
	if not running or _skipped:
		return
	_skipped = true
	for tw in _tweens:
		if tw.is_valid():
			tw.kill()
	_tweens.clear()
	var tree := get_tree()
	var mono := Monologue.of(tree)
	if mono:
		mono.silence()
	if _lids:
		_lids.modulate.a = 1.0
	if _veil:
		_veil.modulate.a = 0.0
	var door := bathroom.door() if bathroom else null
	if bathroom:
		bathroom.restore()
		bathroom = null
	if door and is_instance_valid(door):
		door.close(0.05, "")
	if _cabin_tone and is_instance_valid(_cabin_tone):
		_cabin_tone.queue_free()
	_cabin_tone = null
	for e in _emitters:
		if is_instance_valid(e):
			(e as SpatialEmitter).set_volume(float(_emitters[e]))
	var amb := AmbienceDirector.of(tree)
	if amb:
		amb.duck(0.0, 1.5)
		amb.set_encounter_active(false)
	if _player:
		_player.autopilot = Vector3.ZERO
		_player.velocity = Vector3.ZERO
		_player.head.position = _head_rest
		_player.look_offset = Vector2.ZERO
		_player.sway_amount = 0.0
		if _body:
			_body.visible = true
		var main := get_parent()
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), CORRIDOR_STOP)
		if main and main.has_method("opening_start_transform"):
			xf = main.call("opening_start_transform")
		_player.global_position = xf.origin
		_player.set_yaw(xf.basis.get_euler().y)
		_player.set_pitch(0.0)
		_player.reset_physics_interpolation()
	await tree.physics_frame
	await tree.physics_frame
	_finish()
	if _lids:
		create_tween().tween_property(_lids, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)


func was_skipped() -> bool:
	return _skipped


# ---------------------------------------------------------------- moving her

## Walks her to [param to] (floor point) at [constant PACE], turning to the way she goes
## (first on the spot, if it is far round); near the end she turns to [param final_yaw]
## unless it is INF. [param each] is called every physics frame with her position.
func _walk_to(to: Vector3, final_yaw: float, each := Callable()) -> void:
	if _player == null:
		return
	var tree := get_tree()
	var from := _player.global_position
	var heading := atan2(-(to.x - from.x), -(to.z - from.z))
	var turn := absf(wrapf(heading - _player.get_yaw(), -PI, PI))
	if turn > deg_to_rad(55.0):
		await _look(heading, deg_to_rad(-8.0), 0.35 + turn * 0.32)
	var limit := 2.0 + Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() * 4.0
	var t := 0.0
	while t < limit:
		await tree.physics_frame
		if tree.paused:
			continue
		var dt := 1.0 / Engine.physics_ticks_per_second
		t += dt
		var p := _player.global_position
		var d := Vector3(to.x - p.x, 0.0, to.z - p.z)
		var dist := d.length()
		if each.is_valid():
			each.call(p)
		if dist < 0.05 or _skipped:
			break
		var share := PACE * clampf(dist / 0.45, 0.28, 1.0)
		_player.autopilot = d / dist * share
		var want := atan2(-d.x, -d.z)
		if dist < 0.3 and final_yaw != INF:
			want = final_yaw
		var k := 1.0 - exp(-dt * 3.2)
		_player.set_yaw(lerp_angle(_player.get_yaw(), want, k))
		_player.set_pitch(lerpf(_player.get_pitch(), deg_to_rad(-6.0), k))
	_player.autopilot = Vector3.ZERO
	# let her come to rest
	var w := 0.0
	while _player.ground_speed() > 0.05 and w < 0.4 and not _skipped:
		await tree.physics_frame
		w += 1.0 / Engine.physics_ticks_per_second
		if each.is_valid():
			each.call(_player.global_position)


## Turns the view to [param yaw], [param pitch] (radians) over [param seconds], the way a
## head turns: eased in and out, the shortest way round.
func _look(yaw: float, pitch: float, seconds: float) -> void:
	if _player == null:
		return
	var y0 := _player.get_yaw()
	var y1 := y0 + wrapf(yaw - y0, -PI, PI)
	var p0 := _player.get_pitch()
	var tw := _tween()
	tw.tween_method(func(v: float):
		_player.set_yaw(lerpf(y0, y1, v))
		_player.set_pitch(lerpf(p0, pitch, v)), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Moves her eyes (the head's offset from where she stands) and pitch: sitting, rising.
func _head(offset: Vector3, pitch: float, seconds: float, ease: int) -> void:
	if _player == null:
		return
	var tw := _tween().set_parallel()
	tw.tween_property(_player.head, "position", offset, seconds).set_trans(Tween.TRANS_SINE).set_ease(ease)
	tw.tween_method(_player.set_pitch, _player.get_pitch(), pitch, seconds).set_trans(Tween.TRANS_SINE).set_ease(ease)
	await tw.finished


func _shake_head() -> void:
	if _player == null:
		return
	var tw := _tween()
	for k in [Vector2(0.075, 0.0), Vector2(-0.085, 0.006), Vector2(0.05, 0.0), Vector2(-0.02, 0.0), Vector2.ZERO]:
		tw.tween_property(_player, "look_offset", k, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Eyelids: 0 = open, 1 = closed.
func _lids_to(closed: float, seconds: float) -> void:
	var tw := _tween()
	tw.tween_property(_lids, "modulate:a", closed, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _fade(r: ColorRect, to: float, seconds: float) -> void:
	_tween().tween_property(r, "modulate:a", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _tween() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	return tw


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _restore_when_closed(door: Door) -> void:
	await _wait_door_closed(door)
	if bathroom:
		bathroom.restore()
		bathroom = null


func _wait_door_closed(door: Door) -> void:
	var t := 0.0
	while door and is_instance_valid(door) and door.angle_deg > 0.5 and t < 4.0:
		await get_tree().process_frame
		t += get_process_delta_time()


# ---------------------------------------------------------------- sound

## Her cabin's quiet room tone (the cabin's own bed), from the first frame.
func _start_cabin_tone() -> void:
	var set_ := AssetResolver.shared().get_audio_set("amb_cabin_room")
	if set_.is_empty():
		return
	_cabin_tone = AudioStreamPlayer.new()
	_cabin_tone.name = "CabinTone"
	_cabin_tone.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	_cabin_tone.stream = set_[0]
	_cabin_tone_db = float(AudioDirector.level("amb_cabin_room")[0]) + AssetResolver.norm_db(_cabin_tone.stream)
	_cabin_tone.volume_db = _cabin_tone_db - 24.0
	_cabin_tone.finished.connect(_cabin_tone.play)
	add_child(_cabin_tone)
	_cabin_tone.play()
	create_tween().tween_property(_cabin_tone, "volume_db", _cabin_tone_db, 2.5)


## A log of the cabin settling, once (warm, ordinary).
func _creak(at: Vector3, gain_db: float) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("amb_cabin_wood_creak", at, {"gain_db": gain_db})


## Eyes closed: the room is a little quieter when she opens them (no fade to notice).
func _diminish() -> void:
	if _cabin_tone:
		_cabin_tone.volume_db = _cabin_tone_db - 3.5
	for e in _emitters:
		if is_instance_valid(e):
			(e as SpatialEmitter).set_volume(float(_emitters[e]) - 2.5)


## Over the threshold: the cabin's sound is gone behind her, the hospital's comes up.
func _into_the_hospital() -> void:
	if _cabin_tone:
		var tw := create_tween()
		tw.tween_property(_cabin_tone, "volume_db", _cabin_tone_db - 30.0, 2.2).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(_cabin_tone.queue_free)
	for e in _emitters:
		if is_instance_valid(e):
			(e as SpatialEmitter).fade_to(float(_emitters[e]), 3.5)
	var amb := AmbienceDirector.of(get_tree())
	if amb:
		amb.duck(0.0, 5.0)
		amb.set_encounter_active(false)


# ---------------------------------------------------------------- the ward around her

## The mannequin that waits beside the bathroom door starts in the shared ward instead
## (nothing stands in her way, nothing distracts from the corridor itself), and none of
## them moves before she has looked round.
func _stage_mannequins(main: Node) -> void:
	for m in main.find_children("*", "Mannequin", true, false):
		var mq := m as Mannequin
		if mq.nav and String(mq.anchor.get("name", "")) == "CorridorMid":
			var i := mq.nav.anchor_index("WardWindow")
			if i >= 0:
				mq._place_at_anchor(mq.nav.anchors[i])
				mq._apply()
		mq.dwell = maxf(mq.dwell, 150.0)


func _breathing() -> PlayerBreathing:
	if _player == null:
		return null
	var found := _player.find_children("*", "PlayerBreathing", true, false)
	return found[0] as PlayerBreathing if not found.is_empty() else null


static func _under(n: Node, ancestor: String) -> bool:
	var p := n.get_parent()
	while p != null:
		if String(p.name) == ancestor:
			return true
		p = p.get_parent()
	return false
