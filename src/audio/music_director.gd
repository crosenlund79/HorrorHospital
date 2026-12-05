class_name MusicDirector
extends Node
## Soft, unhurried music: the themes ([member theme], all variations, e.g. mus_ward_1..3)
## play in random order (never the same one twice running), fading in and crossfading over
## 15-30 seconds. Sometimes a theme fades out into a long silence instead of the next one.
## Music has its own bus ("Music"), so its level is adjustable on its own (F3 quieter,
## F4 louder, F5 mute; remembered in user://settings.cfg). Encounters duck it.

const GROUP := &"music_director"
const BUS := &"Music"
const SETTINGS := "user://settings.cfg"
const STEP_DB := 3.0

@export var theme := "mus_ward"
## Loudness target of the music (LUFS): soft, well under the world.
@export var target := -33.0
@export var crossfade := Vector2(15.0, 30.0)
## Silence before the first theme.
@export var first_silence := Vector2(25.0, 60.0)
## Chance that a theme ends in silence instead of the next theme, and how long it lasts.
@export var silence_chance := 0.35
@export var silence := Vector2(60.0, 200.0)

var tracks: Array[AudioStream] = []
var _players: Array[AudioStreamPlayer] = []
var _fade: Array[float] = [0.0, 0.0]
var _idx := 0
var _last := -1
var _remaining := INF
var _xf := 20.0
var _duck := 0.0
var _rng := RandomNumberGenerator.new()
var _wait: Timer
var _stopped := false


static func of(tree: SceneTree) -> MusicDirector:
	return tree.get_first_node_in_group(GROUP) as MusicDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	_apply_saved_level()
	tracks = AssetResolver.shared().get_audio_set(theme)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Theme%d" % i
		p.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
		add_child(p)
		_players.append(p)
	_wait = Timer.new()
	_wait.one_shot = true
	_wait.timeout.connect(_next.bind(true))
	add_child(_wait)
	if not tracks.is_empty():
		_wait.start(_rng.randf_range(first_silence.x, first_silence.y))


func _process(delta: float) -> void:
	for i in 2:
		var p := _players[i]
		if p.playing:
			p.volume_db = linear_to_db(maxf(_fade[i], 0.0001)) + target + _duck + AssetResolver.norm_db(p.stream)
	if _stopped or not _players[_idx].playing:
		return
	_remaining -= delta * _players[_idx].pitch_scale
	if _remaining <= _xf:
		_remaining = INF
		if _rng.randf() < silence_chance:
			_fade_out(_idx, _xf)
			_wait.start(_xf + _rng.randf_range(silence.x, silence.y))
		else:
			_next(false)


## Starts the next theme: from silence ([param from_silence]) or crossfading.
func _next(from_silence: bool) -> void:
	if _stopped or tracks.is_empty():
		return
	var choice := _rng.randi_range(0, tracks.size() - 1)
	if tracks.size() > 1:
		while choice == _last:
			choice = _rng.randi_range(0, tracks.size() - 1)
	_last = choice
	_xf = _rng.randf_range(crossfade.x, crossfade.y)
	if not from_silence:
		_fade_out(_idx, _xf)
	_idx = 1 - _idx
	var p := _players[_idx]
	var stream := tracks[choice]
	var length := stream.get_length()
	# usually from the top, sometimes from somewhere inside the theme
	var start := 0.0 if _rng.randf() < 0.6 else _rng.randf_range(0.0, maxf(length * 0.4, 0.0))
	p.stream = stream
	_fade[_idx] = 0.0
	p.play(start)
	var i := _idx
	create_tween().tween_method(func(v: float): _fade[i] = v, 0.0, 1.0, _xf).set_trans(Tween.TRANS_SINE)
	_remaining = length - start


func _fade_out(i: int, seconds: float) -> void:
	var p := _players[i]
	if not p.playing:
		return
	var tw := create_tween()
	tw.tween_method(func(v: float): _fade[i] = v, _fade[i], 0.0, maxf(seconds, 0.05)).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(p.stop)


## Lowers (negative dB) or restores (0) the music, e.g. under an encounter.
func duck(db: float, seconds := 3.0) -> void:
	create_tween().tween_property(self, "_duck", db, maxf(seconds, 0.05))


## Fades the music out for good (scene change).
func stop(fade := 4.0) -> void:
	_stopped = true
	_wait.stop()
	for i in 2:
		_fade_out(i, fade)


# ---------------------------------------------------------------- level (F3/F4/F5)

static func bus_db() -> float:
	var b := AudioServer.get_bus_index(BUS)
	return AudioServer.get_bus_volume_db(b) if b >= 0 else 0.0


## Changes the music level by [param db] (clamped to -40..+12 dB) and remembers it.
static func adjust_level(db: float) -> float:
	return set_level(bus_db() + db)


static func set_level(db: float) -> float:
	var b := AudioServer.get_bus_index(BUS)
	if b < 0:
		return 0.0
	db = clampf(db, -40.0, 12.0)
	AudioServer.set_bus_volume_db(b, db)
	_save("music_db", db)
	return db


static func toggle_mute() -> bool:
	var b := AudioServer.get_bus_index(BUS)
	if b < 0:
		return false
	var muted := not AudioServer.is_bus_mute(b)
	AudioServer.set_bus_mute(b, muted)
	_save("music_muted", muted)
	return muted


func _apply_saved_level() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) != OK:
		return
	var b := AudioServer.get_bus_index(BUS)
	if b < 0:
		return
	AudioServer.set_bus_volume_db(b, clampf(float(cfg.get_value("audio", "music_db", 0.0)), -40.0, 12.0))
	AudioServer.set_bus_mute(b, bool(cfg.get_value("audio", "music_muted", false)))


static func _save(key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", key, value)
	cfg.save(SETTINGS)
