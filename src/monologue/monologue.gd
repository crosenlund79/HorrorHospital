class_name Monologue
extends Node
## Claire's inner monologue: short lines, each spoken at most once per session, with a
## subtitle ([MonologueSubtitles]) and an optional, replaceable recording.
##
## Lines come from [constant DATA] (id, text, ElevenLabs tags, logical sound name, cue,
## delay, priority). A recording is any variation of its sound name found by
## [AssetResolver] (custom/audio/ first); without one the subtitle is shown alone, for a
## time estimated from its length. Lines start from events ("cues"), wired here so the
## encounters and props need not know about the monologue:
## - [code]script[/code]: only by [method say] (opening sequence).
## - [code]encounter_finished:<Encounter node name>[/code]: after that encounter ends.
## - [code]interact:<node name>[/code]: the player used that node with E.
## - [code]locked_door[/code]: the player tried a locked door.
## - [code]power_off[/code]: the player switched the master fuse off.
## - [code]first_sight:mannequins[/code]: a mannequin is first clearly seen, close by.
## - [code]first_sight:elevator[/code] / [code]first_sight:mirrors[/code] (Operation 005):
##   the lift's landing doors, or a mirror's glass, first clearly seen close by.
## - [code]enter:<zone>[/code] (Operation 005): the player has stayed [code]dwell[/code]
##   seconds in a zone of [constant ZONES] (exploration observations).
## - any other name: sent by the game through [method cue] (the elevator, the basement,
##   the lighter: elevator_dead_button, elevator_descending, elevator_ascending,
##   arrive:basement, dark_idle, lighter_first_lit, pipe_knock).
##
## Restraint: a line never starts while an encounter runs (it waits, and is dropped if it
## has waited too long), observations (priority 0) keep [member min_gap] seconds apart,
## reactions (priority 1) only [constant REACTION_GAP], the opening's lines (priority 2)
## none, and the music dips a little under a voice.
##
## Operation 014 - lines belong to their moment: a queued line that has not started within
## [constant STALE] seconds of its time is dropped (scripted lines: [constant EXPIRE]); a
## sight or room line is only queued when it could start at once, is dropped if she has
## left the place (or turned from the thing) by its time, and stays armed for later when
## it could not be said. The voice has its
## own bus (Voice), untouched by the perception filter on the World bus.

signal line_started(id: String)
signal line_finished(id: String)

const GROUP := &"monologue"
const DATA := "res://assets/dialogue/claire_monologue.json"
const BUS := &"Voice"
## Loudness target (LUFS at 0 dB bus) of the recordings.
const VOICE_LUFS := -21.0
## Queued lines older than this are dropped (the moment has passed).
const EXPIRE := 40.0
## Operation 014: a reaction or observation that cannot start within this many seconds of
## its time is dropped; reactions need only this much quiet after the previous line.
const STALE := 7.0
const REACTION_GAP := 4.0
## Mannequin first-sight distance (m).
const SIGHT_RANGE := 5.5
## Observation zones (world AABBs) for the enter:<zone> cues.
const ZONES := {
	"Ward": AABB(Vector3(-8.0, -0.5, -6.6), Vector3(7.9, 3.5, 5.35)),
	"Nurses": AABB(Vector3(-4.0, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"Bathroom": AABB(Vector3(0.1, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"CorridorWest": AABB(Vector3(-8.0, -0.5, -1.1), Vector3(2.6, 3.5, 2.2)),
	"BsmBoiler": AABB(Vector3(-7.0, -14.9, 0.0), Vector3(7.0, 3.5, 6.5)),
	"BsmTunnel": AABB(Vector3(-14.0, -14.9, -2.2), Vector3(13.0, 3.5, 2.0)),
	"BsmStorage": AABB(Vector3(-14.0, -14.9, 0.0), Vector3(6.8, 3.5, 5.0)),
	# Operation 012: the children's ward
	"CWCorridor": AABB(Vector3(-24.0, -0.5, -1.1), Vector3(15.6, 3.5, 2.2)),
	"CWDorm": AABB(Vector3(-16.9, -0.5, -6.6), Vector3(8.5, 3.5, 5.35)),
	"CWObs": AABB(Vector3(-19.4, -0.5, -6.6), Vector3(2.35, 3.5, 5.35)),
	"CWPlay": AABB(Vector3(-24.0, -0.5, -6.6), Vector3(4.45, 3.5, 5.35)),
	"CWBath": AABB(Vector3(-12.3, -0.5, 1.25), Vector3(3.9, 3.5, 3.35)),
	"CWSide1": AABB(Vector3(-15.2, -0.5, 1.25), Vector3(2.75, 3.5, 3.35)),
	"CWSide3": AABB(Vector3(-21.0, -0.5, 1.25), Vector3(2.75, 3.5, 3.35)),
	"CWStore": AABB(Vector3(-24.0, -0.5, 1.25), Vector3(2.85, 3.5, 3.35)),
}

## R001: false in the Hall of Memories, where only scripted lines are said (the ward's
## sight, zone and interaction cues belong to the old hospital's world coordinates).
@export var auto_cues := true

var lines: Dictionary = {}
var min_gap := 25.0
var spoken: Dictionary = {}
var speaking := ""
var subtitles: MonologueSubtitles

var _queue: Array[Dictionary] = []
var _player: AudioStreamPlayer
var _last_end_s := -1000.0
var _ctx: EventContext
var _sight_cues: Array[String] = []
var _sight_t := 0.0
var _thing_cues := {}        # "elevator" / "mirrors" -> [line ids]
var _zone_cues := {}         # zone -> [line ids]
var _zone_time := {}
var _gen := 0                # R001.1: bumped by [method silence]
## R001.1: where Claire is. In "hall" (the Hall of Memories) only lines marked
## [code]"hall": true[/code] in the dialogue file may be said - the old hospital's
## observations stay out of the hallways; elsewhere ("" or "memory") every line may be said
## (memory modules choose theirs).
var context := ""


static func of(tree: SceneTree) -> Monologue:
	return tree.get_first_node_in_group(GROUP) as Monologue if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_load()
	# (the sight test needs a 3D owner in the world)
	var probe := Node3D.new()
	probe.name = "SightProbe"
	add_child(probe)
	_ctx = EventContext.new(probe)
	_player = AudioStreamPlayer.new()
	_player.name = "Voice"
	_player.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
	add_child(_player)
	subtitles = MonologueSubtitles.new()
	subtitles.name = "Subtitles"
	add_child(subtitles)
	_wire.call_deferred()


func _load() -> void:
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		push_warning("Monologue: %s missing" % DATA)
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		push_warning("Monologue: %s is not valid JSON" % DATA)
		return
	min_gap = float(d.get("min_gap_seconds", min_gap))
	for l in d.get("lines", []):
		lines[String(l["id"])] = l


## Queues line [param id]. Returns false when it is unknown or was already spoken.
## [param opts]: delay (s, overrides the line's own).
## [param opts]: delay (s, overrides the line's own); valid (Callable -> bool, checked
## when the line is due: false drops it, the moment has passed).
func say(id: String, opts := {}) -> bool:
	if not lines.has(id) or spoken.has(id) or _queue.any(func(q): return q["id"] == id):
		return false
	var l: Dictionary = lines[id]
	if context == "hall" and not bool(l.get("hall", false)):
		return false
	var now := _now()
	var entry := {"id": id, "at": now + float(opts.get("delay", l.get("delay", 0.0))), "queued": now}
	if opts.has("valid"):
		entry["valid"] = opts["valid"]
	_queue.append(entry)
	return true


## Operation 014: true when a line of [param priority] could start now (nothing spoken or
## waiting, no encounter running, the gap kept).
func can_start(priority: int) -> bool:
	if speaking != "" or not _queue.is_empty():
		return false
	var ad := AudioDirector.of(get_tree())
	if ad != null and ad.is_encounter_active():
		return false
	return _now() - _last_end_s >= _gap(priority)


func _gap(priority: int) -> float:
	return 0.0 if priority >= 2 else (REACTION_GAP if priority == 1 else min_gap)


## Says [param id] and waits until it has finished (or was dropped).
func say_and_wait(id: String, opts := {}) -> void:
	if not say(id, opts):
		return
	while is_inside_tree() and (speaking == id or _queue.any(func(q): return q["id"] == id)):
		await get_tree().process_frame


## Withdraws line [param id] if it is still waiting in the queue (not yet spoken), so a
## later cue can queue it again.
func withdraw(id: String) -> void:
	for i in range(_queue.size() - 1, -1, -1):
		if _queue[i]["id"] == id:
			_queue.remove_at(i)


## R001.1: drops every waiting line and cuts the one being said (voice and subtitle), e.g.
## when the introduction is skipped or Claire leaves an environment.
func silence() -> void:
	_queue.clear()
	_gen += 1
	if _player:
		_player.stop()
	if subtitles:
		subtitles.hide_now()
	if speaking != "":
		line_finished.emit(speaking)
	speaking = ""
	var music := MusicDirector.of(get_tree())
	if music:
		music.duck(0.0, 2.5)


func is_speaking() -> bool:
	return speaking != ""


## Says every line whose cue is [param name] (events from the game, see the class notes).
func cue(name: String) -> void:
	for id in lines:
		if String(lines[id].get("cue", "")) == name:
			say(id)


func _process(delta: float) -> void:
	if auto_cues:
		_watch_sight(delta)
		_watch_zones(delta)
	if speaking != "" or _queue.is_empty():
		return
	var now := _now()
	var ad := AudioDirector.of(get_tree())
	var busy := ad != null and ad.is_encounter_active()
	for i in _queue.size():
		var q: Dictionary = _queue[i]
		var l: Dictionary = lines[q["id"]]
		var pri := int(l.get("priority", 0))
		var limit := EXPIRE if pri >= 2 else STALE
		if now - float(q["at"]) > limit:
			_queue.remove_at(i)
			return
		if now < float(q["at"]):
			continue
		if q.has("valid") and not (q["valid"] as Callable).call():
			_queue.remove_at(i)
			return
		if pri < 2 and (busy or now - _last_end_s < _gap(pri)):
			continue
		_queue.remove_at(i)
		_speak(q["id"])
		return


func _speak(id: String) -> void:
	var l: Dictionary = lines[id]
	var gen := _gen
	speaking = id
	spoken[id] = true
	var text := String(l.get("text", ""))
	var set_ := AssetResolver.shared().get_audio_set(String(l.get("sound", "")))
	var seconds := estimate_seconds(text)
	if not set_.is_empty():
		var s: AudioStream = set_[randi() % set_.size()]
		_player.stream = s
		_player.volume_db = VOICE_LUFS + AssetResolver.norm_db(s)
		_player.play()
		seconds = maxf(s.get_length(), 0.5)
	if bool(GameSettings.get_value("game", "subtitles")):
		subtitles.show_line(text, seconds + 0.5)
	var music := MusicDirector.of(get_tree())
	if music:
		music.duck(-5.0, 0.6)
	line_started.emit(id)
	await get_tree().create_timer(seconds + 0.2, false).timeout
	if gen != _gen:
		return       # (cut short by silence())
	if music and is_instance_valid(music):
		music.duck(0.0, 2.5)
	speaking = ""
	_last_end_s = _now()
	line_finished.emit(id)


## Reading time for a subtitle without a recording (about 2.6 words a second, which is
## also how fast these lines are spoken, plus a pause for the ellipses).
static func estimate_seconds(text: String) -> float:
	var words := text.split(" ", false).size()
	return clampf(0.6 + words / 2.6 + text.count("...") * 0.45, 1.6, 8.0)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ---------------------------------------------------------------- cues

func _wire() -> void:
	if not auto_cues:
		return
	var tree := get_tree()
	for id in lines:
		var cue := String(lines[id].get("cue", "script"))
		var kind := cue.get_slice(":", 0)
		var arg := cue.get_slice(":", 1) if cue.contains(":") else ""
		match kind:
			"encounter_finished":
				for e in tree.get_nodes_in_group(Encounter.GROUP):
					if String(e.name) == arg:
						e.connect("finished", say.bind(id, {}))
			"first_sight":
				if arg == "mannequins" or arg == "":
					_sight_cues.append(id)
				else:
					_thing_cues[arg] = _thing_cues.get(arg, []) + [id]
			"enter":
				_zone_cues[arg] = _zone_cues.get(arg, []) + [id]
	var p := tree.get_first_node_in_group(&"player")
	if p:
		for it in p.find_children("*", "Interactor", true, false):
			(it as Interactor).interacted.connect(_on_interacted)


func _on_interacted(target: Node) -> void:
	if target == null:
		return
	for id in lines:
		var cue := String(lines[id].get("cue", ""))
		if cue == "interact:" + String(target.name):
			say(id)
		elif cue == "locked_door" and _is_locked(target):
			say(id)
		elif cue == "power_off" and target is FuseBox:
			var grid := PowerGrid.of(get_tree())
			if grid and not grid.powered:
				say(id)


static func _is_locked(target: Node) -> bool:
	if target is Door:
		return (target as Door).locked
	if target is LockedDoor:
		return not bool(target.get("opens"))
	return false


func _watch_zones(delta: float) -> void:
	if _zone_cues.is_empty():
		return
	var pl := _ctx.player()
	if pl == null or not pl.movement_enabled:
		return
	var at := pl.global_position + Vector3(0, 0.5, 0)
	for zone in _zone_cues.keys():
		if not ZONES.has(zone):
			continue
		if (ZONES[zone] as AABB).has_point(at):
			_zone_time[zone] = float(_zone_time.get(zone, 0.0)) + delta
			for id in _zone_cues[zone]:
				if float(_zone_time[zone]) >= float(lines[id].get("dwell", 0.0)) and can_start(int(lines[id].get("priority", 0))):
					say(id, {"valid": _in_zone.bind(zone)})
		else:
			_zone_time[zone] = 0.0


func _in_zone(zone: String) -> bool:
	var pl := _ctx.player()
	return pl != null and (ZONES[zone] as AABB).grow(0.5).has_point(pl.global_position + Vector3(0, 0.5, 0))


## Still near (within [param reach] m of) [param point], and facing it more or less.
func _near(point: Vector3, reach: float) -> bool:
	var eye := _ctx.eye()
	return eye.distance_to(point) <= reach and _ctx.is_seen(PackedVector3Array([point]), 15.0)


## Things other than mannequins: the elevator's landing doors, a mirror's glass.
func _watch_things() -> void:
	if _thing_cues.is_empty():
		return
	var eye := _ctx.eye()
	for thing in _thing_cues.keys():
		var points := PackedVector3Array()
		# Operation 014: close by (the lift was remarked on from far down the corridor and
		# the line came out in the nurses' station)
		var reach := 3.6
		if thing == "elevator":
			var e := Elevator.of(get_tree())
			if e and e.floor == 3 and not e.moving:
				points.append(e.to_global(Vector3(0, 1.4, -0.02)))
		elif thing == "mirrors":
			reach = 2.6
			for m in get_tree().get_nodes_in_group(PlanarMirror.GROUP):
				if (m as PlanarMirror).is_rendering():
					points.append((m as Node3D).global_position + (m as Node3D).global_basis.z.normalized() * 0.06)
		var ids: Array = _thing_cues[thing]
		if ids.is_empty() or not can_start(int(lines[ids[0]].get("priority", 0))):
			continue
		for p in points:
			if p.distance_to(eye) <= reach and _ctx.is_seen(PackedVector3Array([p]), -10.0):
				for id in ids:
					say(id, {"valid": _near.bind(p, reach + 1.5)})
				_thing_cues.erase(thing)
				break


func _watch_sight(delta: float) -> void:
	if _sight_cues.is_empty() and _thing_cues.is_empty():
		return
	var pl := _ctx.player()
	if pl == null or not pl.movement_enabled:
		return
	_sight_t += delta
	if _sight_t < 0.3:
		return
	_sight_t = 0.0
	_watch_things()
	if _sight_cues.is_empty():
		return
	var eye := _ctx.eye()
	if not can_start(int(lines[_sight_cues[0]].get("priority", 0))):
		return
	for m in _ctx.mannequins():
		var n := m as Node3D
		if n == null or n.global_position.distance_to(eye) > SIGHT_RANGE:
			continue
		var head := n.global_position + Vector3(0, 1.35, 0)
		if _ctx.is_seen(PackedVector3Array([head, n.global_position + Vector3(0, 0.9, 0)]), -10.0):
			for id in _sight_cues:
				say(id, {"valid": _near.bind(head, SIGHT_RANGE + 1.5)})
			_sight_cues.clear()
			return
