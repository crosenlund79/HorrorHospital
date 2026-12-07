class_name LockedRoom
extends Node3D
## Operation 011 (C001): the mortuary at the west end of the basement corridor. Its double
## doors are chained and padlocked and never open; nobody ever sees what is inside.
##
## E knocks (one knock per press; Claire's knuckles). A pause of [constant SEQUENCE_GAP]
## seconds ends her knocking, and whatever is inside may answer: her exact rhythm knocked
## back, a delayed and hesitant knock from low down, fingernails drawn down the inside of
## the door, something heavy dragged across the floor deeper inside, a whisper asking her
## to go away, a sudden and disproportionately violent hammering, or nothing at all.
##
## The answer is weighed each time (see [method choose]): nothing repeats back to back,
## the first answers are the quiet ones, persistent knocking makes it agitated (and the
## hammering likelier), after hammering it stays silent for a while, and after enough
## knocking it may fall silent for good. Every sound comes from behind the doors
## (Steam Audio, occluded by the doors and the walls), deeper sounds from further in.
## Placed with its origin at the doors' outer face, centred, on the floor; local -X is
## the inside.

signal responded(kind: int)

enum Response { ECHO, HESITANT, SCRATCH, DRAG, GO_AWAY, HAMMER, SILENCE }
const RESPONSE_NAMES := ["Her rhythm knocked back", "Hesitant knock", "Fingernails", "Dragging", "Go away",
	"Violent hammering", "Silence"]
const GROUP := &"locked_room"
## Quiet after Claire's last knock that ends her knocking (s).
const SEQUENCE_GAP := 1.25
const MAX_KNOCKS := 12
## Interaction zone: the two leaves (local, centred on the doors).
const ZONE := Vector3(0.14, 2.1, 1.55)
## Just behind the leaves.
const INSIDE_X := -0.14

## After this many answered knockings it may go silent for good (rolled per session).
var silence_after := 9
var sequences := 0
var agitation := 0.0
var silent_forever := false
var hammers := 0
var voices := 0
var said_name := false
var history: Array[int] = []
## Developer tools: the next answer (-1 = chosen as usual).
var forced := -1
var responding := false

var _knocks := PackedFloat64Array()
var _last_knock := -100.0
var _last_answer := -100.0
var _quiet_until := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()


static func of(tree: SceneTree) -> LockedRoom:
	return tree.get_first_node_in_group(GROUP) as LockedRoom if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	silence_after = _rng.randi_range(8, 13)
	Interactor.make_zone(self, ZONE, Vector3(ZONE.x * 0.5, ZONE.y * 0.5, 0.0))


func interaction_prompt() -> String:
	return "Knock"


## (the leaves are part of the basement's mesh: nothing of its own to mark)
func highlight_parts() -> Dictionary:
	return {}


func interact(by: Node) -> void:
	if _knocks.size() >= MAX_KNOCKS:
		return
	var z := 0.0
	if by is Node3D:
		z = clampf(to_local((by as Node3D).global_position).z, -0.55, 0.55)
	_sound("lr_knock_claire", Vector3(0.09, _rng.randf_range(1.28, 1.42), z + _rng.randf_range(-0.04, 0.04)))
	_knocks.append(_time)
	_last_knock = _time


func status_text() -> String:
	var s := "Answers %d · agitation %.2f · hammered %d" % [sequences, agitation, hammers]
	if silent_forever:
		s += " · SILENT FOR GOOD"
	elif _time < _quiet_until:
		s += " · quiet for %.0f s" % (_quiet_until - _time)
	if not history.is_empty():
		s += "\nLast: " + RESPONSE_NAMES[history[-1]]
	return s


func _process(delta: float) -> void:
	_time += delta
	agitation = maxf(agitation - delta * 0.004, 0.0)
	if not _knocks.is_empty() and _time - _last_knock > SEQUENCE_GAP and not responding:
		var k := _knocks
		_knocks = PackedFloat64Array()
		_answer(k)


## Answers a finished knocking (times in seconds).
func _answer(knocks: PackedFloat64Array) -> void:
	sequences += 1
	agitation = clampf(agitation + 0.05 * knocks.size() + (0.2 if _time - _last_answer < 12.0 else 0.0), 0.0, 1.0)
	var kind := forced if forced >= 0 else choose(knocks.size())
	forced = -1
	await respond(kind, knocks)


## Picks the answer to a knocking of [param count] knocks.
func choose(count: int) -> int:
	if silent_forever or _time < _quiet_until:
		return Response.SILENCE
	if hammers >= 2 or (sequences >= silence_after and _rng.randf() < 0.35):
		silent_forever = true
		return Response.SILENCE
	var w := {}
	if sequences <= 1:
		w = {Response.ECHO: 5.0, Response.HESITANT: 3.0, Response.SILENCE: 2.0}
	else:
		w[Response.ECHO] = 1.2 if count >= 2 else 0.5
		w[Response.HESITANT] = 1.0
		w[Response.SCRATCH] = 0.9
		w[Response.DRAG] = 0.8
		w[Response.SILENCE] = 0.55 + 0.07 * sequences
		if sequences >= 3:
			w[Response.GO_AWAY] = 0.7 if voices < 3 else 0.2
			w[Response.HAMMER] = 0.08 + agitation * 1.3
	# no repeats back to back, and the last few are less likely
	for i in range(history.size()):
		var h := history[history.size() - 1 - i]
		if i >= 3 or not w.has(h):
			continue
		w[h] = float(w[h]) * (0.0 if i == 0 else 0.4)
	var total := 0.0
	for k in w:
		total += float(w[k])
	if total <= 0.0:
		return Response.SILENCE
	var r := _rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return int(k)
	return Response.SILENCE


## Plays answer [param kind]; [param knocks] is Claire's knocking (times in seconds).
func respond(kind: int, knocks := PackedFloat64Array()) -> void:
	responding = true
	if knocks.size() == 0:
		knocks = PackedFloat64Array([0.0, 0.42, 0.78])
	match kind:
		Response.ECHO:
			await _wait(_rng.randf_range(1.4, 3.2))
			var z := _rng.randf_range(-0.35, 0.35)
			for i in knocks.size():
				if i > 0:
					await _wait(knocks[i] - knocks[i - 1])
				_sound("lr_knock_inside", Vector3(INSIDE_X, 1.33, z))
		Response.HESITANT:
			await _wait(_rng.randf_range(4.0, 9.0))
			var at := Vector3(INSIDE_X, _rng.randf_range(0.55, 0.8), _rng.randf_range(-0.5, 0.5))
			_sound("lr_knock_inside", at, {"volume_db": -27.0})
			if _rng.randf() < 0.45:
				await _wait(_rng.randf_range(2.0, 4.5))
				_sound("lr_knock_inside", at + Vector3(0, -0.08, 0.05), {"volume_db": -31.0})
		Response.SCRATCH:
			await _wait(_rng.randf_range(0.8, 2.5))
			var y0 := _rng.randf_range(1.1, 1.75)
			var z0 := _rng.randf_range(-0.55, 0.55)
			await _moving("lr_scratch_inside", Vector3(INSIDE_X, y0, z0),
				Vector3(INSIDE_X, y0 - _rng.randf_range(0.5, 0.9), z0 + _rng.randf_range(-0.15, 0.15)), 5.5)
		Response.DRAG:
			await _wait(_rng.randf_range(0.4, 2.0))
			var far := Vector3(-_rng.randf_range(2.0, 3.5), 0.35, _rng.randf_range(-1.6, 1.6))
			var near := Vector3(-_rng.randf_range(0.6, 1.2), 0.35, _rng.randf_range(-0.8, 0.8))
			var toward := _rng.randf() < 0.6
			await _moving("lr_drag_furniture", far if toward else near, near if toward else far, 4.5)
		Response.GO_AWAY:
			await _wait(_rng.randf_range(3.0, 6.0))
			var line := "lr_voice_go_away"
			if voices >= 2 and not said_name and _rng.randf() < 0.5:
				line = "lr_voice_go_away_claire"    # (her name, once)
				said_name = true
			voices += 1
			_sound(line, Vector3(INSIDE_X - 0.05, _rng.randf_range(1.35, 1.55), _rng.randf_range(-0.2, 0.2)))
			_whisper_subtitle(line)
			_cue("locked_room:voice", 2.0)
		Response.HAMMER:
			await _wait(_rng.randf_range(0.25, 1.0))
			_sound("lr_hammer", Vector3(INSIDE_X, 1.3, 0.0))
			hammers += 1
			agitation = 0.0
			_quiet_until = _time + _rng.randf_range(45.0, 100.0)
			_shock()
			_cue("locked_room:hammer", 2.5)
		_:
			pass
	if kind != Response.SILENCE:
		_cue("locked_room:first", 1.6)
		if kind != Response.HAMMER:
			Sanity.apply(get_tree(), -1.5)
	history.append(kind)
	if history.size() > 8:
		history.remove_at(0)
	_last_answer = _time
	responding = false
	responded.emit(kind)


## Developer tools: knocks as Claire, as if she had (a short three-knock rhythm).
func knock_pattern(times: PackedFloat64Array) -> void:
	for i in times.size():
		if i > 0:
			await _wait(times[i] - times[i - 1])
		interact(get_tree().get_first_node_in_group(&"player"))


## Developer tools: forgets everything (as at the start of a session).
func reset() -> void:
	sequences = 0
	agitation = 0.0
	silent_forever = false
	hammers = 0
	voices = 0
	said_name = false
	history.clear()
	_quiet_until = 0.0
	silence_after = _rng.randi_range(8, 13)


func _shock() -> void:
	Rumble.pulse(0.5, 0.9, 0.55)
	var ad := AudioDirector.of(get_tree())
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p and p.global_position.distance_to(global_position) < 6.0:
		if ad:
			ad.play_2d("claire_gasp", {"delay": 0.15})
		var tw := p.create_tween()
		tw.tween_property(p, "look_offset", Vector2(_rng.randf_range(-0.02, 0.02), -0.035), 0.06)
		tw.tween_property(p, "look_offset", Vector2.ZERO, 0.7)
	Sanity.apply(get_tree(), -8.0)


func _sound(sound: String, local: Vector3, opts := {}) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound, to_global(local), opts)


## A sound that moves (scratching down the door, something dragged) for [param seconds].
func _moving(sound: String, from: Vector3, to: Vector3, seconds: float) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad == null:
		return
	var m := Node3D.new()
	m.name = "Moving_" + sound
	add_child(m)
	m.position = from
	var e := ad.play_at(sound, m)
	var tw := m.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(m, "position", to, seconds)
	await _wait(seconds + 0.3)
	if e and is_instance_valid(e) and e.is_playing():
		await _wait(1.5)
	m.queue_free()


func _cue(name: String, delay: float) -> void:
	var mono := Monologue.of(get_tree())
	if mono:
		get_tree().create_timer(delay).timeout.connect(mono.cue.bind(name))


func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout


## Until a recording of the occupant's words exists, an unintelligible whisper stands in
## (see [constant AudioDirector.ALIASES]); the subtitle then says what it whispers.
func _whisper_subtitle(line: String) -> void:
	if AudioDirector.has_sound(line) or not is_inside_tree():
		return
	var m := Monologue.of(get_tree())
	if m == null or m.subtitles == null or not bool(GameSettings.get_value("game", "subtitles")):
		return
	var text := "(behind the door, whispering) Go away, Claire." if line.ends_with("claire") else "(behind the door, whispering) ...go away."
	get_tree().create_timer(0.4).timeout.connect(func(): if is_instance_valid(m): m.subtitles.show_line(text, 2.6))
