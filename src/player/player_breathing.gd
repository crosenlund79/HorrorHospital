class_name PlayerBreathing
extends Node
## The player's own breathing: very soft, close (non-spatial, Ambience bus), the
## variations of claire_breathing crossfading into each other so they never seam.
## A little heavier while walking, clearly heavier during and for a while after an
## encounter, then it settles again. Missing audio simply means silence.

const SOUND := "claire_breathing"
## Operation 005: heavier, faster breathing used while she is frightened.
const HEAVY := "claire_breathing_heavy"
const CROSSFADE := 3.0
## Extra level (dB) during an encounter, and how long the heavier breathing lasts after.
const ENCOUNTER_DB := 9.0
const SETTLE_SECONDS := 28.0

var body: Node3D
var _set: Array[AudioStream] = []
var _heavy: Array[AudioStream] = []
var _players: Array[AudioStreamPlayer] = []
var _fade: Array[float] = [0.0, 0.0]
var _idx := 0
var _remaining := 0.0
var _excite := 0.0          # 0..1
var _move := 0.0
var _last_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_set = AssetResolver.shared().get_audio_set(SOUND)
	_heavy = AssetResolver.shared().get_audio_set(HEAVY)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Breath%d" % i
		p.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
		add_child(p)
		_players.append(p)
	if body:
		_last_pos = body.global_position
	if not _set.is_empty():
		_start(true)


## Raises the breathing at once to [param amount] (0..1) of its encounter level; it
## settles again by itself (e.g. on waking).
func excite(amount: float) -> void:
	_excite = maxf(_excite, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	if _set.is_empty():
		return
	var ad := AudioDirector.of(get_tree())
	var active := ad != null and ad.is_encounter_active()
	if active:
		_excite = move_toward(_excite, 1.0, delta / 2.0)
	else:
		_excite = move_toward(_excite, 0.0, delta / SETTLE_SECONDS)
	if body:
		var v := (body.global_position - _last_pos).length() / maxf(delta, 0.0001)
		_last_pos = body.global_position
		_move = lerpf(_move, clampf(v / 1.4, 0.0, 1.0), 1.0 - exp(-delta * 1.5))
	var base: float = AudioDirector.level(SOUND)[0] + _move * 2.5 + _excite * ENCOUNTER_DB
	for i in 2:
		var p := _players[i]
		if p.playing:
			p.volume_db = base + linear_to_db(maxf(_fade[i], 0.0001)) + minf(AssetResolver.norm_db(p.stream), 6.0)
			p.pitch_scale = 1.0 + _excite * 0.06
	_remaining -= delta * (1.0 + _excite * 0.06)
	if _remaining <= CROSSFADE:
		_start(false)


func _start(first: bool) -> void:
	var old := _idx
	_idx = 1 - _idx
	var p := _players[_idx]
	var pool := _heavy if (_excite > 0.45 and not _heavy.is_empty()) else _set
	p.stream = pool[_rng.randi_range(0, pool.size() - 1)]
	var length := p.stream.get_length()
	var start := _rng.randf_range(0.0, maxf(length * 0.5, 0.0)) if first else 0.0
	p.play(start)
	_remaining = maxf(length - start, CROSSFADE * 2.0 + 0.1)
	var i := _idx
	_fade[i] = 0.0
	create_tween().tween_method(func(v: float): _fade[i] = v, 0.0, 1.0, 6.0 if first else CROSSFADE)
	if not first:
		var q := _players[old]
		var tw := create_tween()
		tw.tween_method(func(v: float): _fade[old] = v, _fade[old], 0.0, CROSSFADE)
		tw.tween_callback(q.stop)
