class_name AmbienceDirector
extends Node
## The living background of a place.
##
## Beds: non-spatial layers (room tone, low/mid/high drones, cabin air, forest) that each
## repeat with long crossfades and drift independently in level, slowly and unpredictably,
## sometimes sinking almost to nothing, so the mix never settles into a pattern.
##
## Occurrences: rare one-off positional sounds (building creaks, pipes, distant bangs,
## and much rarer whispers, sobbing, laughter or footsteps) placed at random spots out of
## sight through Steam Audio, independently of any real danger. They pause while an
## [Encounter] runs and for a while after it.
##
## Everything is resolved by logical name; any missing sound is simply skipped.

const GROUP := &"ambience_director"
const BUS := &"Ambience"

enum Preset { WARD, CABIN }

## Bed: [logical name, base loudness target (LUFS), lowest drift (dB), highest drift (dB),
## shortest hold (s), longest hold (s)]
const BEDS := {
	Preset.WARD: [
		["amb_room_tone", -45.0, -4.0, 2.0, 25.0, 70.0],
		["amb_drone_low", -49.0, -18.0, 3.0, 20.0, 80.0],
		["amb_drone_mid", -54.0, -22.0, 2.0, 15.0, 70.0],
		["amb_drone_high", -60.0, -26.0, 1.0, 15.0, 60.0],
	],
	Preset.CABIN: [
		["amb_cabin_room", -41.0, -3.0, 2.0, 25.0, 60.0],
		["amb_forest_night", -42.0, -5.0, 3.0, 20.0, 60.0],
	],
}
## Occurrence pools: [names, shortest gap (s), longest gap (s), distance min, max (m)]
const POOLS := {
	Preset.WARD: {
		"environment": [["amb_building_creak", "amb_pipe_knocking", "amb_distance_bang", "amb_distance_scrape",
				"amb_air_whistle"], 18.0, 55.0, 4.0, 14.0],
		"supernatural": [["amb_whisper", "amb_sobbing", "amb_child_laughter", "amb_breathing", "amb_phantom_steps"],
				80.0, 220.0, 4.0, 11.0],
	},
	Preset.CABIN: {
		"environment": [["amb_cabin_wood_creak"], 9.0, 26.0, 1.5, 5.0],
	},
}
## Sounds placed far beyond the walls (heard through them), not in the rooms.
const DISTANT := ["amb_distance_bang", "amb_distance_scrape"]
## Sounds that come from up in the pipes and ceiling.
const HIGH := ["amb_pipe_knocking", "amb_air_whistle"]
const BED_CROSSFADE := 9.0

@export var preset: Preset = Preset.WARD
## Seconds before the first occurrence.
@export var first_occurrence := 25.0
## Quiet time after an encounter before occurrences resume.
@export var after_encounter := 40.0
## Fallback spots for occurrences when there is no route graph (world positions).
@export var spots := PackedVector3Array()

var beds: Array[_Bed] = []
var _rng := RandomNumberGenerator.new()
var _timers := {}
var _last := {}
var _quiet_until_ms := 0
var _paused := false


class _Bed:
	extends Node
	var sound := ""
	var base := 0.0
	var lo := 0.0
	var hi := 0.0
	var hold := Vector2(20, 60)
	var drift := 0.0          # current drift in dB
	var players: Array[AudioStreamPlayer] = []
	var idx := 0
	var stream: AudioStream
	var rng := RandomNumberGenerator.new()
	var _drift_tw: Tween
	var _next := 0.0
	var _remaining := 0.0
	var _gain := 0.0          # ducking offset

	func setup(row: Array, bus: StringName) -> bool:
		sound = row[0]
		base = row[1]
		lo = row[2]
		hi = row[3]
		hold = Vector2(row[4], row[5])
		name = "Bed_" + sound
		rng.randomize()
		var set := AssetResolver.shared().get_audio_set(sound)
		if set.is_empty():
			return false
		stream = set[rng.randi_range(0, set.size() - 1)]
		for i in 2:
			var p := AudioStreamPlayer.new()
			p.bus = bus
			p.volume_db = -80.0
			add_child(p)
			players.append(p)
		drift = rng.randf_range(lo * 0.5, hi)
		return true

	func level() -> float:
		return base + AssetResolver.norm_db(stream) + drift + _gain

	func start(fade_in: float) -> void:
		var length := stream.get_length()
		_play(rng.randf_range(0.0, maxf(length - BED_CROSSFADE * 2.0, 0.0)), fade_in)
		_new_drift()

	## Starts the other player at [param from] and fades it in over [param fade].
	func _play(from: float, fade: float) -> void:
		idx = 1 - idx
		var p := players[idx]
		p.stream = stream
		p.set_meta("fade", 0.0)
		p.play(from)
		p.create_tween().tween_method(func(v: float): p.set_meta("fade", v), 0.0, 1.0, maxf(fade, 0.05))
		_remaining = stream.get_length() - from

	func _process(delta: float) -> void:
		for p in players:
			if p.playing:
				p.volume_db = linear_to_db(maxf(float(p.get_meta("fade", 0.0)), 0.0001)) + level()
		_remaining -= delta
		if _remaining <= BED_CROSSFADE and _remaining + delta > BED_CROSSFADE:
			var old := players[idx]
			var tw := old.create_tween()
			tw.tween_method(func(v: float): old.set_meta("fade", v), float(old.get_meta("fade", 1.0)), 0.0, BED_CROSSFADE)
			tw.tween_callback(old.stop)
			_play(rng.randf_range(0.0, minf(4.0, stream.get_length() * 0.2)), BED_CROSSFADE)
		_next -= delta
		if _next <= 0.0:
			_new_drift()

	func _new_drift() -> void:
		# an occasional deep dip makes the layer all but vanish for a while
		var target := rng.randf_range(lo, hi) if rng.randf() > 0.18 else lo - rng.randf_range(4.0, 12.0)
		var glide := rng.randf_range(12.0, 45.0)
		if _drift_tw:
			_drift_tw.kill()
		_drift_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_drift_tw.tween_property(self, "drift", target, glide)
		_next = glide + rng.randf_range(hold.x, hold.y)

	func duck(db: float, seconds: float) -> void:
		create_tween().tween_property(self, "_gain", db, maxf(seconds, 0.05))

	func stop(fade: float) -> void:
		_remaining = INF
		for p in players:
			if p.playing:
				var tw := p.create_tween()
				tw.tween_method(func(v: float): p.set_meta("fade", v), float(p.get_meta("fade", 1.0)), 0.0, maxf(fade, 0.05))
				tw.tween_callback(p.stop)


static func of(tree: SceneTree) -> AmbienceDirector:
	return tree.get_first_node_in_group(GROUP) as AmbienceDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	var bus := BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
	for row in BEDS.get(preset, []):
		var b := _Bed.new()
		if b.setup(row, bus):
			add_child(b)
			b.start(6.0)
			beds.append(b)
		else:
			b.free()
	var pools: Dictionary = POOLS.get(preset, {})
	for k in pools:
		var t := Timer.new()
		t.one_shot = true
		t.timeout.connect(_occur.bind(k))
		add_child(t)
		_timers[k] = t
		t.start(first_occurrence + _rng.randf_range(0.0, pools[k][2] * (0.5 if k == "environment" else 1.0)))


## Lowers (negative dB) or restores (0) every bed, e.g. under a scene change.
func duck(db: float, seconds := 2.0) -> void:
	for b in beds:
		b.duck(db, seconds)


## Stops beds and occurrences (scene change).
func stop(fade := 2.0) -> void:
	_paused = true
	for b in beds:
		b.stop(fade)
	for t in _timers.values():
		(t as Timer).stop()


## Called by encounters: occurrences pause while one runs and for a while after it.
func set_encounter_active(active: bool) -> void:
	if active:
		_quiet_until_ms = 1 << 62
	else:
		_quiet_until_ms = Time.get_ticks_msec() + int(after_encounter * 1000.0)


func _occur(pool: String) -> void:
	var row: Array = POOLS[preset][pool]
	(_timers[pool] as Timer).start(_rng.randf_range(row[1], row[2]))
	if _paused or Time.get_ticks_msec() < _quiet_until_ms:
		return
	var names: Array = (row[0] as Array).duplicate()
	names.erase(_last.get(pool, ""))
	names = names.filter(func(n): return AudioDirector.has_sound(n))
	if names.is_empty():
		return
	var sound: String = names[_rng.randi_range(0, names.size() - 1)]
	_last[pool] = sound
	var ad := AudioDirector.of(get_tree())
	var listener := _listener()
	if ad == null or listener == null:
		return
	var at := _spot(listener, row[3], row[4], DISTANT.has(sound), HIGH.has(sound))
	if sound == "amb_phantom_steps":
		_walk(ad, sound, listener, at)
	else:
		ad.play_at(sound, at)


## A few unseen footsteps that move a little while they play.
func _walk(ad: AudioDirector, sound: String, listener: Node3D, from: Vector3) -> void:
	var side := (from - listener.global_position) * Vector3(1, 0, 1)
	var dir := Vector3(-side.z, 0, side.x).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var carrier := Node3D.new()
	carrier.name = "PhantomSteps"
	ad.add_child(carrier)
	carrier.global_position = from
	var tw := carrier.create_tween()
	tw.tween_property(carrier, "global_position", from + dir * _rng.randf_range(3.0, 6.0), 6.2)
	tw.tween_callback(carrier.queue_free)
	ad.play_at(sound, carrier)


func _listener() -> Node3D:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam:
		return cam
	return get_tree().get_first_node_in_group(&"player") as Node3D


## A random spot between [param near] and [param far] metres from the listener, preferring
## spots behind or beside the view (out of sight). Distant sounds go well beyond the walls.
func _spot(listener: Node3D, near: float, far: float, distant: bool, high: bool) -> Vector3:
	var origin := listener.global_position
	var fwd := -listener.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var candidates := PackedVector3Array()
	var nav := get_tree().get_first_node_in_group(MannequinNav.GROUP) as MannequinNav
	if nav:
		for n in nav.waypoints:
			candidates.append(nav.waypoints[n])
	candidates.append_array(spots)
	var best := Vector3.INF
	var best_score := -INF
	for i in 12:
		var p: Vector3
		if candidates.is_empty() or distant:
			var a := _rng.randf_range(0.0, TAU)
			p = origin + Vector3(cos(a), 0, sin(a)) * (_rng.randf_range(12.0, 22.0) if distant else _rng.randf_range(near, far))
		else:
			p = candidates[_rng.randi_range(0, candidates.size() - 1)]
			p += Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
		var to := (p - origin) * Vector3(1, 0, 1)
		var d := to.length()
		var score := -absf(d - (near + far) * 0.5) * 0.3
		if not distant and (d < near or d > far):
			score -= 20.0
		score -= maxf(fwd.dot(to.normalized()), 0.0) * 4.0   # in front of the view: less likely
		score += _rng.randf_range(0.0, 2.5)
		if score > best_score:
			best_score = score
			best = p
	best.y = (_rng.randf_range(2.2, 2.6) if high else _rng.randf_range(0.6, 1.7))
	return best
