class_name OtherPresence
extends Node3D
## Operation 008: the Other Presence. Something unseen walks the ward, as lost as Claire,
## and tries to find her by sound. It cannot see her and never knows where she is: it hears
## what she does (footsteps, doors, switches, things she handles, the lighter, the lift)
## with distance and walls taken into account, guesses where the sound came from, and
## goes to look. It stops and listens, searches the rooms near the sound, and gives up.
##
## It is afraid of her. Each sound it hears without finding anyone raises its anxiety, a
## sound right beside it (or brushing against her) makes it bolt, and a long silence can
## frighten it further. Anxiety picks which of the recorded deliveries it speaks with
## (calm original, uneasy, frightened, panicked). It speaks rarely, with long and uneven
## silences, through a decaying-signal voice ([PresenceVoiceFX]); its footsteps are quiet
## and unprocessed. Both come from where it actually is, through Steam Audio.
## It cannot harm her. It never leaves the ward's floor and waits while Claire is below.

signal state_changed(state: int)
signal spoke(line: String, tier: int)
signal heard(at: Vector3, what: String, clarity: float)

enum State { DORMANT, IDLE, WANDER, LISTEN, INVESTIGATE, SEARCH, FLEE, HIDE }
const STATE_NAMES := ["Dormant", "Idle", "Wandering", "Listening", "Investigating", "Searching", "Fleeing", "Hiding"]
enum Tier { CALM, UNEASY, FRIGHTENED, PANICKED }
const TIER_NAMES := ["Calm", "Uneasy", "Frightened", "Panicked"]
## Anxiety above which each tier begins (Uneasy, Frightened, Panicked).
const TIER_AT := [0.22, 0.48, 0.74]

const LINES := ["anyone_there", "where_are_you", "i_can_hear_you", "youre_scaring_me", "please_answer"]
const LINE_TEXT := ["Anyone there?", "Where are you?", "I can hear you!", "You're scaring me.", "Please, please, just answer me!"]
## Logical sound names: the calm original, then the processed deliveries (numbered files;
## "_Uneasy", "_Frightened", "_Panicked" follow).
const LINE_FILES := {
	"anyone_there": ["Jeff_G_-_Anyone_there", "01_Anyone_there"],
	"where_are_you": ["Jeff_G_-_Where_are_you", "02_Where_are_you"],
	"i_can_hear_you": ["Jeff_G_-_I_can_hear_you", "03_I_can_hear_you"],
	"youre_scaring_me": ["Jeff_G_-_Youre_scaring_me", "04_Youre_scaring_me"],
	"please_answer": ["Jeff_G_-_Please_please_just_answer_me", "05_Please_please_just_answer_me"],
}
const TIER_SUFFIX := ["", "_Uneasy", "_Frightened", "_Panicked"]

const GROUP := &"other_presence"
const CONFIG_PATH := "user://other_presence.cfg"
const HEAD_HEIGHT := 1.62
## Claire below this height (the lift shaft, the basement) is out of its world.
const WARD_MIN_Y := -2.0
const WORLD_MASK := 1

## How loud each kind of noise is to it (0..1; the hearing range is 3 + 16 x this metres).
const LOUDNESS := {
	"footstep": 0.22, "door": 0.8, "switch": 0.4, "fuse": 0.95, "button": 0.5,
	"object": 0.45, "lighter": 0.22, "elevator": 0.85, "test": 0.8,
}

@export var enabled := true
@export var profile: int = PresenceVoiceFX.Profile.UNSETTLING
## Level of its voice at the source (dB; Steam Audio adds distance and walls).
@export var voice_db := -3.0
## Level of its footsteps at the source (Claire's are -3 dB).
@export var step_db := -16.0
@export var walk_speed := 0.8
@export var run_speed := 2.6
@export var stride := 0.6
## Seconds after the opening (or the start) before it begins to move.
@export var start_delay := Vector2(20.0, 45.0)
## Scales how often it speaks (1 = as designed: rarely).
@export var voice_frequency := 1.0
## How far its fear pushes the voice's processing (instability, static, distortion).
@export var fear_drives_signal := 0.35
## Scales how far it hears.
@export var hearing := 1.0
@export var steam_config: Resource = preload("res://assets/audio/steam_interior_source.tres")

## The voice processing parameters in use (see [constant PresenceVoiceFX.PROFILES]).
var params: Dictionary = {}
var anxiety := 0.15
## -1: from anxiety; otherwise a forced [enum Tier].
var tier_override := -1
var state: int = State.DORMANT
var target_wp := ""
var last_heard := ""
var last_line := ""
## Footsteps it has taken (developer tools and checks).
var steps_taken := 0
## Shows where it is (developer tools).
var show_marker := false:
	set(v):
		show_marker = v
		if _marker:
			_marker.visible = v

var _nav: MannequinNav
var _player: Node3D
var _voice: SpatialEmitter
var _steps: SpatialEmitter
var _rng := RandomNumberGenerator.new()
var _started := false
var _path := PackedVector3Array()
var _path_i := 0
var _speed := 0.8
var _wait := 0.0
var _stride_acc := 0.0
var _next_stride := 0.6
var _left := false
var _search_left: Array[String] = []
var _search_center := Vector3.ZERO
var _failed := 0
var _step_evidence := 0.0
var _since_heard := 0.0
var _dread_at := 150.0
var _since_voice := 0.0
var _next_voice := 90.0
var _last_heard_t := -1000.0
var _clock := 0.0
var _touch_cool := 0.0
var _speaking := 0.0
var _job := -1
var _job_data: Dictionary = {}
var _marker: Node3D
var _marker_label: Label3D
var _target_marker: MeshInstance3D


static func of(tree: SceneTree) -> OtherPresence:
	return tree.get_first_node_in_group(GROUP) as OtherPresence


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	params = PresenceVoiceFX.profile(profile)
	load_settings()
	_voice = SpatialEmitter.new()
	_voice.name = "Voice"
	_voice.steam_config = steam_config
	_voice.position = Vector3(0.0, HEAD_HEIGHT, 0.0)
	add_child(_voice)
	_steps = SpatialEmitter.new()
	_steps.name = "Footsteps"
	_steps.steam_config = steam_config
	_steps.pitch_scale = 0.93
	_steps.pitch_variation = 0.05
	_steps.volume_variation_db = 2.5
	_steps.position = Vector3(0.0, 0.03, 0.0)
	add_child(_steps)
	_steps.set_sounds(PackedStringArray(["footstep"]))
	_build_marker()
	_begin.call_deferred()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


# ---------------------------------------------------------------- start

func _begin() -> void:
	_nav = get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	_connect_ears()
	var seq := get_parent().get_node_or_null("OpeningSequence")
	if seq and bool(seq.get("running")):
		await seq.finished
	await get_tree().create_timer(_rng.randf_range(start_delay.x, start_delay.y), false).timeout
	if _started:
		return
	_spawn()


## Places it somewhere on the ward's floor, out of Claire's earshot, and lets it go.
func _spawn() -> void:
	if _nav == null or _nav.waypoints.is_empty():
		push_warning("[OtherPresence] no route graph; the presence stays dormant")
		return
	_started = true
	var far: Array[String] = []
	for n in _nav.waypoints:
		if _player == null or _flat(_nav.waypoints[n]).distance_to(_flat(_player.global_position)) >= 9.0:
			far.append(n)
	if far.is_empty():
		far.assign(_nav.waypoints.keys())
	teleport(far[_rng.randi_range(0, far.size() - 1)])
	_next_voice = _rng.randf_range(70.0, 150.0)
	_dread_at = _rng.randf_range(120.0, 260.0)


func _connect_ears() -> void:
	if _player:
		if _player.has_signal("footstep"):
			_player.connect("footstep", func(at: Vector3, gain_db: float):
				hear(at, LOUDNESS["footstep"] * db_to_linear(gain_db), "footstep"))
		var it := _player.get_node_or_null("Interactor")
		if it and it.has_signal("interacted"):
			it.connect("interacted", _on_interacted)
		for l in _player.find_children("*", "Lighter", true, false):
			l.connect("lit_changed", func(lit: bool):
				if lit:
					hear(_player.global_position + Vector3.UP * 1.3, LOUDNESS["lighter"], "lighter"))
	for d in get_tree().get_nodes_in_group(Door.GROUP):
		var door := d as Node3D
		door.connect("state_changed", func(_open: bool):
			hear(door.global_position + Vector3.UP * 1.0, LOUDNESS["door"], "door"))
	var lift := get_tree().get_first_node_in_group(&"elevator") as Node3D
	if lift:
		lift.connect("departed", func(f: int):
			if f == 3:
				hear(_lift_landing(lift), LOUDNESS["elevator"], "elevator"))
		lift.connect("arrived", func(f: int):
			if f == 3:
				hear(_lift_landing(lift), LOUDNESS["elevator"], "elevator"))


func _lift_landing(lift: Node3D) -> Vector3:
	var p := lift.global_position
	return Vector3(p.x, 1.2, p.z)


func _on_interacted(target: Node) -> void:
	if target is Door:
		return    # heard through its state_changed (doors also move by themselves)
	var what := "object"
	if target is HangingBulb or target is FixtureLamp:
		what = "switch"
	elif target is FuseBox:
		what = "fuse"
	elif target is ElevatorButton:
		what = "button"
	var at: Vector3 = (target as Node3D).global_position if target is Node3D else _player.global_position
	hear(at, LOUDNESS[what], what)


# ---------------------------------------------------------------- public (also dev tools)

func is_active() -> bool:
	return enabled and _started and state != State.DORMANT


func tier() -> int:
	if tier_override >= 0:
		return tier_override
	var t := 0
	for i in TIER_AT.size():
		if anxiety >= TIER_AT[i]:
			t = i + 1
	return t


func head_position() -> Vector3:
	return global_position + Vector3(0.0, HEAD_HEIGHT, 0.0)


func set_enabled(v: bool) -> void:
	enabled = v
	if not v:
		_stop_all()
		_set_state(State.DORMANT)
	elif not _started:
		_spawn()
	else:
		_set_state(State.IDLE)
		_wait = 2.0


## Puts it at waypoint [param wp] standing still.
func teleport(wp: String) -> void:
	if _nav == null or not _nav.waypoints.has(wp):
		return
	_started = true
	global_position = _nav.waypoints[wp]
	_path = PackedVector3Array()
	_stop_all()
	target_wp = wp
	_set_state(State.IDLE)
	_wait = _rng.randf_range(4.0, 12.0)


## Sends it to look at waypoint [param wp], as if it had heard something there.
func walk_to(wp: String) -> void:
	if _nav == null or not _nav.waypoints.has(wp):
		return
	_investigate(_nav.waypoints[wp], 0.7)


## A noise at [param at]: whether and how well it hears it depends on the distance and the
## walls between. [param loudness] 0..1 (see [constant LOUDNESS]).
func hear(at: Vector3, loudness: float, what: String) -> void:
	if not is_active() or state == State.FLEE:
		return
	var head := head_position()
	var d := head.distance_to(at)
	# (a sound at floor level is traced from a little above it, so the floor is no wall)
	var walls := _walls_between(head, Vector3(at.x, maxf(at.y, global_position.y + 0.4), at.z))
	var reach := (3.0 + 16.0 * loudness) * hearing * pow(0.5, walls)
	var clarity := 1.0 - d / maxf(reach, 0.01)
	if clarity <= 0.0:
		return
	if what == "footstep":
		# one step is easy to doubt; a few in a row are not
		_step_evidence += 0.25 + clarity * 0.8
		if _step_evidence < 1.0 and d > 2.2:
			return
		_step_evidence = 0.0
	heard.emit(at, what, clarity)
	_on_heard(at, clarity, what, d)


## Says [param line] (one of [constant LINES]) now, in tier [param t] (-1: its own).
func say(line: String, t := -1) -> void:
	_speak(line, tier() if t < 0 else t, true)


## The voice parameters with its fear applied (what the next line is rendered with).
func effective_params() -> Dictionary:
	var p := params.duplicate()
	var f := clampf(fear_drives_signal, 0.0, 1.0) * anxiety
	p["instability"] = clampf(float(p.get("instability", 0.3)) + f * 0.35, 0.0, 1.0)
	p["static"] = clampf(float(p.get("static", 0.3)) + f * 0.3, 0.0, 1.0)
	p["distortion"] = clampf(float(p.get("distortion", 0.2)) + f * 0.2, 0.0, 1.0)
	return p


func set_profile(p: int) -> void:
	profile = clampi(p, 0, PresenceVoiceFX.PROFILES.size() - 1)
	params = PresenceVoiceFX.profile(profile)


func status_text() -> String:
	var where := _nav.nearest_waypoint(global_position) if _nav else "?"
	var dist := global_position.distance_to(_player.global_position) if _player else -1.0
	return "%s · %s · anxiety %.2f\nat %s (%.1f m from Claire) → %s\nlast heard: %s · next call ≥ %.0f s · silent %.0f s%s" % [
		STATE_NAMES[state], TIER_NAMES[tier()], anxiety, where, dist, target_wp if target_wp != "" else "-",
		last_heard if last_heard != "" else "-", maxf(0.0, _next_voice - _since_voice), _since_heard,
		("\nspeaking: " + last_line) if _speaking > 0.0 or _job >= 0 else ""]


func save_settings() -> void:
	var c := ConfigFile.new()
	for k in params:
		c.set_value("voice", k, params[k])
	c.set_value("presence", "enabled", enabled)
	c.set_value("presence", "profile", profile)
	c.set_value("presence", "voice_db", voice_db)
	c.set_value("presence", "step_db", step_db)
	c.set_value("presence", "voice_frequency", voice_frequency)
	c.set_value("presence", "fear_drives_signal", fear_drives_signal)
	c.set_value("presence", "hearing", hearing)
	c.save(CONFIG_PATH)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(CONFIG_PATH) != OK:
		return
	profile = int(c.get_value("presence", "profile", profile))
	params = PresenceVoiceFX.profile(profile)
	for k in params:
		params[k] = float(c.get_value("voice", k, params[k]))
	enabled = bool(c.get_value("presence", "enabled", enabled))
	voice_db = float(c.get_value("presence", "voice_db", voice_db))
	step_db = float(c.get_value("presence", "step_db", step_db))
	voice_frequency = float(c.get_value("presence", "voice_frequency", voice_frequency))
	fear_drives_signal = float(c.get_value("presence", "fear_drives_signal", fear_drives_signal))
	hearing = float(c.get_value("presence", "hearing", hearing))


## The settings as text (to paste into a report).
func settings_text() -> String:
	var keys := params.keys()
	keys.sort()
	var parts: Array[String] = ["profile=%s" % PresenceVoiceFX.PROFILE_NAMES[profile]]
	for k in keys:
		parts.append("%s=%.3f" % [k, float(params[k])])
	parts.append("voice_db=%.1f step_db=%.1f voice_frequency=%.2f fear_drives_signal=%.2f hearing=%.2f" % [
		voice_db, step_db, voice_frequency, fear_drives_signal, hearing])
	return " ".join(parts)


# ---------------------------------------------------------------- behaviour

func _process(delta: float) -> void:
	_poll_voice()
	_update_marker()
	if not enabled or not _started:
		return
	var below := _player != null and _player.global_position.y < WARD_MIN_Y
	if below and state != State.DORMANT:
		_stop_all()
		_set_state(State.DORMANT)
	elif not below and state == State.DORMANT:
		_set_state(State.IDLE)
		_wait = _rng.randf_range(3.0, 10.0)
	if state == State.DORMANT:
		return
	_clock += delta
	_since_voice += delta
	_since_heard += delta
	_speaking = maxf(0.0, _speaking - delta)
	_touch_cool = maxf(0.0, _touch_cool - delta)
	_step_evidence = maxf(0.0, _step_evidence - 0.22 * delta)
	# its fear eases slowly towards a baseline unease
	if _since_heard > 20.0:
		anxiety = move_toward(anxiety, 0.15, 0.0028 * delta)
	_check_touch()
	_check_silence()
	if _speaking > 0.0 and state != State.FLEE:
		return    # it stands still while it calls out
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_on_wait_over()
		return
	if _path_i < _path.size():
		_walk(delta)
	else:
		_on_arrived()


func _walk(delta: float) -> void:
	var to := _path[_path_i]
	var here := global_position
	var flat := Vector3(to.x - here.x, 0.0, to.z - here.z)
	var dist := flat.length()
	var stepd := _speed * delta
	if dist <= stepd:
		global_position = Vector3(to.x, to.y, to.z)
		_path_i += 1
		_stride_acc += dist
	else:
		global_position += flat / dist * stepd
		_stride_acc += stepd
		look_at(global_position + flat, Vector3.UP)
	if _stride_acc >= _next_stride:
		_stride_acc = 0.0
		_footstep()
	# wandering, it sometimes stops for a while and listens
	if state == State.WANDER and _rng.randf() < delta / 9.0:
		_wait = _rng.randf_range(2.0, 7.0)
		_settle_step()


func _footstep() -> void:
	_left = not _left
	var running := state == State.FLEE
	var side := 0.1 if _left else -0.1
	_steps.position = Vector3(side, 0.03, 0.0)
	var lvl := step_db + (3.0 if running else 0.0)
	# a cautious foot now and then: lighter, and the next one a little late
	var cautious := not running and _rng.randf() < 0.18
	_steps.volume_db = lvl - (5.0 if cautious else 0.0)
	_steps.play()
	steps_taken += 1
	var base := stride * (1.6 if running else 1.0)
	_next_stride = base * _rng.randf_range(0.85, 1.2) * (1.35 if cautious else 1.0)


## The last foot coming down as it stops.
func _settle_step() -> void:
	if _stride_acc > _next_stride * 0.4:
		_stride_acc = 0.0
		_left = not _left
		_steps.volume_db = step_db - 4.0
		_steps.play()


func _set_state(s: int) -> void:
	if s == state:
		return
	state = s
	if s == State.FLEE:
		_steps.set_sounds(PackedStringArray(["enc_run_adult_step"]))
		if not _steps.has_sounds():
			_steps.set_sounds(PackedStringArray(["footstep"]))
	elif _steps.sounds.size() == 0 or _steps.sounds[0] != "footstep":
		_steps.set_sounds(PackedStringArray(["footstep"]))
	state_changed.emit(s)


func _stop_all() -> void:
	_path = PackedVector3Array()
	_path_i = 0
	_wait = 0.0
	_search_left.clear()


func _go(to_wp: String, speed: float) -> bool:
	if _nav == null:
		return false
	var from := _nav.nearest_waypoint(global_position)
	var pts := _nav.route(from, to_wp)
	if pts.is_empty():
		return false
	_path = pts
	_path_i = 0
	_speed = speed
	target_wp = to_wp
	return true


## Waypoints ordered by distance from [param p], reachable ones only, at most [param n].
func _reachable_near(p: Vector3, n: int, max_d := INF) -> Array[String]:
	var names: Array = _nav.waypoints.keys()
	names.sort_custom(func(a, b): return (_nav.waypoints[a] as Vector3).distance_squared_to(p) < (_nav.waypoints[b] as Vector3).distance_squared_to(p))
	var from := _nav.nearest_waypoint(global_position)
	var out: Array[String] = []
	for w in names:
		if out.size() >= n:
			break
		if _flat(_nav.waypoints[w]).distance_to(_flat(p)) > max_d:
			break
		if w == from or not _nav.route(from, w).is_empty():
			out.append(w)
	return out


func _on_heard(at: Vector3, clarity: float, what: String, d: float) -> void:
	last_heard = "%s, %.1f m (clarity %.2f)" % [what, d, clarity]
	var repeat := _clock - _last_heard_t < 40.0
	_last_heard_t = _clock
	_since_heard = 0.0
	_dread_at = _rng.randf_range(110.0, 260.0)
	if d < 1.9:
		_bolt("close")
		return
	anxiety = clampf(anxiety + 0.025 + 0.05 * clarity + (0.04 if repeat else 0.0), 0.0, 1.0)
	if state == State.HIDE:
		# hiding, it only listens, and its fear grows
		_maybe_respond("heard", 0.2)
		return
	# a frightened presence may back away from the sound instead
	var approach := 1.0 - 0.65 * clampf((anxiety - 0.5) / 0.5, 0.0, 1.0)
	if _rng.randf() > approach:
		_retreat_from(at)
		_maybe_respond("heard", 0.45)
		return
	# where it thinks the sound was: the further and fainter, the rougher the guess
	var err := d * (0.12 + 0.35 * (1.0 - clarity))
	var guess := at + Vector3(_rng.randf_range(-err, err), 0.0, _rng.randf_range(-err, err))
	_set_state(State.LISTEN)
	_stop_all()
	_settle_step()
	_wait = _rng.randf_range(1.2, 3.8) * (1.4 if anxiety > 0.6 else 1.0)
	_search_center = guess
	_maybe_respond("heard", 0.32)


func _investigate(at: Vector3, _clarity: float) -> void:
	_stop_all()
	_search_center = at
	var near := _reachable_near(at, 1)
	if near.is_empty():
		_set_state(State.IDLE)
		_wait = _rng.randf_range(5.0, 15.0)
		return
	_set_state(State.INVESTIGATE)
	var spd := walk_speed * lerpf(1.0, 1.45, anxiety) * _rng.randf_range(0.9, 1.1)
	if not _go(near[0], spd):
		_set_state(State.IDLE)
		_wait = _rng.randf_range(5.0, 15.0)


func _on_wait_over() -> void:
	match state:
		State.LISTEN:
			_investigate(_search_center, 1.0)
		State.SEARCH:
			_next_search()
		State.HIDE:
			_set_state(State.IDLE)
			_wait = _rng.randf_range(10.0, 40.0)
		State.IDLE:
			_maybe_respond("spontaneous", 0.4)
			if _speaking <= 0.0 and _job < 0:
				_choose_idle()
			else:
				_wait = _rng.randf_range(3.0, 8.0)
		State.WANDER:
			pass    # carries on along its path


func _on_arrived() -> void:
	match state:
		State.INVESTIGATE:
			# search the rooms around the sound
			_set_state(State.SEARCH)
			_search_left = _reachable_near(_search_center, _rng.randi_range(2, 4), 7.0)
			_search_left.shuffle()
			_wait = _rng.randf_range(2.5, 6.0)
			_settle_step()
		State.SEARCH:
			_wait = _rng.randf_range(2.0, 6.5)
			_settle_step()
		State.FLEE:
			_set_state(State.HIDE)
			_wait = _rng.randf_range(40.0, 110.0)
		State.WANDER:
			_set_state(State.IDLE)
			_settle_step()
			_wait = _rng.randf_range(8.0, 40.0) if _rng.randf() < 0.7 else _rng.randf_range(60.0, 150.0)
		_:
			if _wait <= 0.0:
				_wait = _rng.randf_range(3.0, 10.0)


func _next_search() -> void:
	while not _search_left.is_empty():
		var w: String = _search_left.pop_front()
		if _go(w, walk_speed * _rng.randf_range(0.75, 1.0)):
			return
	# nobody there
	_failed += 1
	anxiety = clampf(anxiety + 0.05 + 0.03 * minf(_failed, 4), 0.0, 1.0)
	_set_state(State.IDLE)
	_wait = _rng.randf_range(10.0, 35.0)
	_maybe_respond("failed", 0.4)


func _choose_idle() -> void:
	if _rng.randf() < 0.3:
		# stays where it is, silent, for a long time
		_wait = _rng.randf_range(25.0, 90.0)
		return
	var here := global_position
	var options: Array[String] = []
	for w in _nav.waypoints:
		var dd := _flat(_nav.waypoints[w]).distance_to(_flat(here))
		if dd > 3.5 and dd < 16.0:
			options.append(w)
	options.shuffle()
	for w in options:
		if _go(w, walk_speed * _rng.randf_range(0.7, 0.95)):
			_set_state(State.WANDER)
			return
	_wait = _rng.randf_range(10.0, 30.0)


## Runs from [param reason]: something right beside it.
func _bolt(reason: String) -> void:
	anxiety = clampf(anxiety + (0.35 if reason == "touch" else 0.25), 0.0, 1.0)
	_failed = 0
	_stop_all()
	_set_state(State.FLEE)
	var best := ""
	var best_d := 0.0
	var here := global_position
	var from := _nav.nearest_waypoint(here)
	for w in _nav.waypoints:
		var dd := _flat(_nav.waypoints[w]).distance_to(_flat(here))
		if dd > best_d and dd < 22.0 and not _nav.route(from, w).is_empty():
			best = w
			best_d = dd
	if best == "" or not _go(best, run_speed * _rng.randf_range(0.9, 1.1)):
		_set_state(State.HIDE)
		_wait = _rng.randf_range(30.0, 80.0)
	if _rng.randf() < 0.6:
		_speak(["youre_scaring_me", "please_answer"][_rng.randi_range(0, 1)], maxi(tier(), Tier.FRIGHTENED), false)


func _retreat_from(at: Vector3) -> void:
	var here := global_position
	var away := _flat(here - at).normalized()
	var best := ""
	var best_s := -INF
	for w in _nav.waypoints:
		var off := _flat(_nav.waypoints[w]) - _flat(here)
		if off.length() < 3.0 or off.length() > 12.0:
			continue
		var s := off.normalized().dot(away) + _rng.randf_range(0.0, 0.3)
		if s > best_s:
			best_s = s
			best = w
	_stop_all()
	if best != "" and _go(best, walk_speed * 1.3):
		_set_state(State.WANDER)
	else:
		_set_state(State.IDLE)
		_wait = _rng.randf_range(15.0, 45.0)


func _check_touch() -> void:
	if _player == null or _touch_cool > 0.0 or state == State.FLEE:
		return
	var a := _player.global_position
	if absf(a.y - global_position.y) < 1.2 and _flat(a).distance_to(_flat(global_position)) < 0.7:
		_touch_cool = 30.0
		last_heard = "brushed against her"
		_bolt("touch")


## A long silence weighs on it: sometimes it grows more afraid and calls out.
func _check_silence() -> void:
	if _since_heard < _dread_at:
		return
	_since_heard = 0.0
	_dread_at = _rng.randf_range(120.0, 280.0)
	if _rng.randf() < 0.45:
		anxiety = clampf(anxiety + _rng.randf_range(0.1, 0.2), 0.0, 1.0)
		_maybe_respond("dread", 0.7)
	elif _since_voice > _next_voice:
		_maybe_respond("spontaneous", 0.5)


# ---------------------------------------------------------------- voice

## Speaks for [param context] with [param chance] (once the silence since its last line
## has lasted long enough).
func _maybe_respond(context: String, chance: float) -> void:
	var f := maxf(voice_frequency, 0.05)
	var min_gap := 35.0 / f if context != "spontaneous" else _next_voice
	if _since_voice < min_gap or _rng.randf() > chance:
		return
	var t := tier()
	var pick: Array = []
	match context:
		"heard":
			pick = ["i_can_hear_you", "i_can_hear_you", "where_are_you", "anyone_there"] if t < Tier.PANICKED else ["i_can_hear_you", "youre_scaring_me", "where_are_you"]
		"failed":
			pick = ["where_are_you", "anyone_there"] if t <= Tier.UNEASY else ["please_answer", "youre_scaring_me", "where_are_you"]
		"dread":
			pick = ["anyone_there", "where_are_you"] if t < Tier.PANICKED else ["please_answer", "where_are_you", "anyone_there"]
		_:
			pick = ["anyone_there", "anyone_there", "where_are_you"] if t <= Tier.UNEASY else ["where_are_you", "anyone_there", "please_answer"]
	if pick.count(last_line) < pick.size():
		while pick.has(last_line):
			pick.erase(last_line)
	_speak(pick[_rng.randi_range(0, pick.size() - 1)], t, false)


## Renders [param line] for tier [param t] off the main thread; it plays when ready.
func _speak(line: String, t: int, forced: bool) -> void:
	if _job >= 0:
		return
	if not forced and _encounter_running():
		return
	var files: Array = LINE_FILES.get(line, [])
	if files.is_empty():
		return
	var logical: String = files[0] if t <= Tier.CALM else String(files[1]) + TIER_SUFFIX[clampi(t, 0, 3)]
	var set_ := AssetResolver.shared().get_audio_set(logical)
	if set_.is_empty():
		push_warning("[OtherPresence] missing voice line: " + logical)
		return
	var src := PresenceVoiceFX.decode(set_[0])
	if src.is_empty():
		return
	var rate := PresenceVoiceFX.work_rate()
	var p := effective_params()
	var data := {"src": src, "rate": rate, "params": p, "seed": _rng.randi(), "line": line, "tier": t}
	_job_data = data
	last_line = line
	_since_voice = 0.0
	var f := maxf(voice_frequency, 0.05)
	_next_voice = (_rng.randf_range(50.0, 150.0) if _rng.randf() < 0.75 else _rng.randf_range(180.0, 360.0)) / f
	_job = WorkerThreadPool.add_task(func():
		var out := PresenceVoiceFX.render(data["src"], data["rate"], data["params"], data["seed"])
		data["stream"] = PresenceVoiceFX.to_stream(out, data["rate"]), false, "OtherPresence voice")


func _poll_voice() -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job):
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	var stream: AudioStream = _job_data.get("stream")
	if stream == null:
		return
	_voice.set_stream(stream)
	_voice.volume_db = voice_db
	_voice.play()
	_speaking = stream.get_length() + 0.8
	_since_voice = 0.0
	spoke.emit(String(_job_data["line"]), int(_job_data["tier"]))


func _encounter_running() -> bool:
	for e in get_tree().get_nodes_in_group(Encounter.GROUP):
		if bool(e.get("running")):
			return true
	return false


## Updates the level of whatever it is saying now (developer tools).
func apply_voice_level() -> void:
	_voice.set_volume(voice_db)


# ---------------------------------------------------------------- senses

## Solid things between [param a] and [param b] (up to two; closed doors count).
func _walls_between(a: Vector3, b: Vector3) -> int:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	var from := a
	var walls := 0
	for i in 2:
		var q := PhysicsRayQueryParameters3D.create(from, b, WORLD_MASK, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		walls += 1
		var dir := (b - from).normalized()
		from = (hit["position"] as Vector3) + dir * 0.35
		if (b - from).dot(dir) <= 0.0:
			break
	return walls


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# ---------------------------------------------------------------- marker (developer tools)

func _build_marker() -> void:
	_marker = Node3D.new()
	_marker.name = "DevMarker"
	_marker.top_level = true
	add_child(_marker)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.25, 0.2, 0.35)
	mat.no_depth_test = true
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = 1.7
	body.mesh = cap
	body.position.y = 0.85
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(body)
	_marker_label = Label3D.new()
	_marker_label.position.y = 2.05
	_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker_label.no_depth_test = true
	_marker_label.pixel_size = 0.0035
	_marker_label.modulate = Color(1.0, 0.6, 0.5)
	_marker.add_child(_marker_label)
	_target_marker = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.12
	sph.height = 0.24
	_target_marker.mesh = sph
	var tmat := mat.duplicate() as StandardMaterial3D
	tmat.albedo_color = Color(1.0, 0.85, 0.2, 0.6)
	_target_marker.material_override = tmat
	_target_marker.top_level = true
	_marker.add_child(_target_marker)
	_marker.visible = show_marker


func _update_marker() -> void:
	if not show_marker or _marker == null:
		return
	_marker.global_position = global_position
	_marker_label.text = "%s · %s · %.2f" % [STATE_NAMES[state], TIER_NAMES[tier()], anxiety]
	_target_marker.visible = _nav != null and _nav.waypoints.has(target_wp)
	if _target_marker.visible:
		_target_marker.global_position = (_nav.waypoints[target_wp] as Vector3) + Vector3(0.0, 0.15, 0.0)
