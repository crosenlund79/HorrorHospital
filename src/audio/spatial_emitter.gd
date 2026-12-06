class_name SpatialEmitter
extends Node3D
## One positional sound source with two interchangeable spatialisation backends.
##
## STEAM_AUDIO: a Nexus Resonance [code]ResonancePlayer[/code] (Steam Audio HRTF, distance,
## air absorption, occlusion/transmission and listener reverb send).
## NATIVE: a plain [AudioStreamPlayer3D] (Godot panning + distance attenuation, Area3D reverb).
## Loops run on both players in sync and the inactive one is muted, so F2 switches
## instantly without restarting a Steam source (a restarted source briefly plays before its
## first occlusion result settles). One-shots play only on the active backend.
## Sounds are requested by logical name through [AssetResolver] (dry mono assets).

enum Backend { STEAM_AUDIO, NATIVE }

const GROUP := &"spatial_emitters"
const STEAM_PLAYER_CLASS := "ResonancePlayer"
## Physics layer used by native-mode Area3D reverb zones (layer 20).
const NATIVE_AREA_MASK := 1 << 19
## Level of the inactive (muted) player of a looping sound.
const MUTED_DB := -80.0

static var current_backend: int = Backend.STEAM_AUDIO

## Logical sound names. Each name stands for all of its variations (name, name_1, name_2,
## ... see [method AssetResolver.get_audio_set]). Loops use the first stream found;
## one-shots pick one variation at random per play. Missing sounds play nothing.
@export var sounds: PackedStringArray = []
@export var looping := false
@export var autoplay := false
@export var volume_db := 0.0
@export var volume_variation_db := 0.0
@export var pitch_variation := 0.0
## Base pitch (1 = original); pitch_variation is applied around it.
@export var pitch_scale := 1.0
## Start loops at a random offset so several emitters with the same loop decorrelate.
@export var random_loop_offset := true
## Steam Audio source settings. Null = no Steam processing (backend falls back to native).
@export var steam_config: Resource
@export_group("Native backend")
@export var native_unit_size := 1.0
@export var native_max_distance := 0.0
## Level trim applied only in native mode (native mode has no occlusion/transmission loss).
@export var native_volume_offset_db := 0.0
@export_group("")
## Output bus of both backends ("World": spatial world sounds, filtered by perception effects).
@export var bus := &"World"
## When true, [member volume_db] is a loudness target: each stream is first brought to
## about 0 LUFS using its measured loudness ([method AssetResolver.norm_db]).
@export var normalize := false

var _steam: AudioStreamPlayer3D
var _native: AudioStreamPlayer3D
var _streams: Array[AudioStream] = []
var _rng := RandomNumberGenerator.new()
var _backend: int = -1
var _loop_offset := 0.0
var _loop_started_ms := 0
var _loop_pitch := 1.0
var _loop_vary_db := 0.0
var _norm_db := 0.0


## Switches every emitter in the tree (F2). Emitters created later pick it up in _ready.
static func set_global_backend(tree: SceneTree, backend: int) -> void:
	current_backend = backend
	tree.call_group(GROUP, "set_backend", backend)


static func steam_audio_available() -> bool:
	return ClassDB.class_exists(STEAM_PLAYER_CLASS)


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	_load_streams()
	_native = AudioStreamPlayer3D.new()
	_native.name = "Native"
	_native.unit_size = native_unit_size
	_native.max_distance = native_max_distance
	_native.max_db = 24.0
	_native.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_native.area_mask = NATIVE_AREA_MASK
	_native.bus = _bus_name()
	add_child(_native)
	if steam_config != null and steam_audio_available():
		_steam = ClassDB.instantiate(STEAM_PLAYER_CLASS)
		_steam.name = "SteamAudio"
		_steam.set("player_config", steam_config)
		_steam.max_db = 24.0
		_steam.area_mask = 0
		_steam.bus = _bus_name()
		add_child(_steam)
	_backend = current_backend
	if autoplay:
		play()


## Assigns logical sound names at runtime (before or after _ready).
func set_sounds(names: PackedStringArray) -> void:
	sounds = names
	if is_inside_tree():
		_load_streams()


## Plays [param stream] (one made at runtime) instead of logical sounds.
func set_stream(stream: AudioStream) -> void:
	sounds = PackedStringArray()
	_streams.clear()
	_streams.append(stream)


## True when at least one stream resolved for this emitter's sounds.
func has_sounds() -> bool:
	return not _streams.is_empty()


## Changes the level of this emitter, including sounds that are playing now.
func set_volume(db: float) -> void:
	volume_db = db
	for player in _players():
		if bool((player as Object).get("playing")):
			if looping:
				(player as Object).set("volume_db", _level_db(player))
			elif player == _active_player():
				(player as Object).set("volume_db", _effective_volume_db(player))


## Fades the level to [param db] over [param seconds]; stops playback afterwards when
## [param stop_after] is true.
func fade_to(db: float, seconds: float, stop_after := false) -> Tween:
	var tw := create_tween()
	tw.tween_method(set_volume, volume_db, db, maxf(seconds, 0.01))
	if stop_after:
		tw.tween_callback(stop)
	return tw


func play(from_position := -1.0) -> void:
	if _streams.is_empty():
		return
	var stream: AudioStream = _streams[0] if looping else _streams[_rng.randi_range(0, _streams.size() - 1)]
	var start := from_position
	if start < 0.0:
		start = _rng.randf_range(0.0, stream.get_length()) if (looping and random_loop_offset) else 0.0
	var vary := _rng.randf_range(-volume_variation_db, volume_variation_db)
	var pitch := pitch_scale * (1.0 + _rng.randf_range(-pitch_variation, pitch_variation))
	_norm_db = 0.0
	if normalize:
		_norm_db = minf(AssetResolver.norm_db(stream), AssetResolver.max_gain_db(stream, NORMALIZED_CEILING_DB) - volume_db)
	if looping:
		_set_loop(stream, true)
		_loop_vary_db = vary
		for player in _players():
			_start(player, stream, start, _level_db(player), pitch)
		_loop_offset = start
		_loop_started_ms = Time.get_ticks_msec()
		_loop_pitch = pitch
	else:
		if _fade_tw:
			_fade_tw.kill()
			_fade_tw = null
		var player := _active_player()
		_start(player, stream, start, _effective_volume_db(player) + vary, pitch)


## Starts a player through dynamic dispatch. ResonancePlayer overrides play()/stream in its
## GDExtension class; a call through a variable typed AudioStreamPlayer3D would bind to the
## base-class method and bypass Steam Audio, so the player is deliberately untyped here.
func _start(player: Object, stream: AudioStream, from_position: float, vol_db: float, pitch: float) -> void:
	var p: Variant = player
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play(from_position)


## Current position of a looping sound (tracked here: the Steam Audio wrapper playback
## does not report a playback position).
func get_loop_position() -> float:
	if _current_stream() == null:
		return 0.0
	var length := _current_stream().get_length()
	var elapsed := (Time.get_ticks_msec() - _loop_started_ms) / 1000.0 * _loop_pitch
	return fmod(_loop_offset + elapsed, length) if length > 0.0 else 0.0


## True when [param player] is the one currently heard.
func is_audible(player: AudioStreamPlayer3D) -> bool:
	return player == _active_player() and bool((player as Object).get("playing"))


func _current_stream() -> AudioStream:
	return _streams[0] if looping and not _streams.is_empty() else null


## Fades the one-shot that is playing now out over [param seconds] (no click) and stops
## it; the emitter's own level is untouched, so the next [method play] is at full level.
func fade_out_current(seconds := 0.06) -> void:
	if looping or not is_playing():
		return
	if _fade_tw and _fade_tw.is_valid():
		return
	var player: Object = _active_player()
	_fade_tw = create_tween()
	_fade_tw.tween_property(player, "volume_db", -60.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade_tw.tween_callback(func(): (player as Object).call("stop"))


var _fade_tw: Tween


func stop() -> void:
	if _fade_tw:
		_fade_tw.kill()
		_fade_tw = null
	_native.stop()
	if _steam:
		(_steam as Object).call("stop")


## Stops the emitter and frees its Steam Audio player now, while the scene's
## ResonanceRuntime still exists. Nexus Resonance only recycles a source handle when its
## player goes first; freeing the whole scene at once leaks every handle, and after
## about five ward rebuilds in one process new emitters stay dry. The emitter carries on
## natively. See [method release_all_steam].
func release_steam() -> void:
	stop()
	if _steam:
		_steam.queue_free()
		_steam = null


## Calls [method release_steam] on every emitter below [param root] (before a scene change).
static func release_all_steam(root: Node) -> void:
	for n in root.find_children("*", "", true, false):
		if n is SpatialEmitter:
			(n as SpatialEmitter).release_steam()


func is_playing() -> bool:
	return _native.playing or (_steam != null and (_steam as Object).get("playing"))


## Which backend this emitter actually uses (NATIVE when Steam Audio is unavailable/unconfigured).
func get_effective_backend() -> int:
	return Backend.STEAM_AUDIO if (_backend == Backend.STEAM_AUDIO and _steam != null) else Backend.NATIVE


func get_steam_player() -> AudioStreamPlayer3D:
	return _steam


func get_native_player() -> AudioStreamPlayer3D:
	return _native


func set_backend(backend: int) -> void:
	if backend == _backend:
		return
	_backend = backend
	if looping:
		for player in _players():
			(player as Object).set("volume_db", _level_db(player))
	# One-shots: a playing tail finishes on the old backend; the next play uses the new one.


func _players() -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = [_native]
	if _steam != null:
		out.append(_steam)
	return out


## Loop level for a player: its effective level when active, muted otherwise.
func _level_db(player: AudioStreamPlayer3D) -> float:
	return _effective_volume_db(player) + _loop_vary_db if player == _active_player() else MUTED_DB


func _active_player() -> AudioStreamPlayer3D:
	if _backend == Backend.STEAM_AUDIO and _steam != null:
		return _steam
	return _native


func _effective_volume_db(player: AudioStreamPlayer3D) -> float:
	return volume_db + _norm_db + (native_volume_offset_db if player == _native else 0.0)


## Peak ceiling at the source for normalised sounds (dBFS before distance attenuation).
const NORMALIZED_CEILING_DB := 4.0


func _load_streams() -> void:
	_streams.clear()
	var resolver := AssetResolver.shared()
	for n in sounds:
		_streams.append_array(resolver.get_audio_set(n))


func _bus_name() -> StringName:
	return bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"


static func _set_loop(stream: AudioStream, enabled: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = enabled
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		# keep loop points set on import (tools/audio/configure_imports.py)
		if enabled and w.loop_mode != AudioStreamWAV.LOOP_DISABLED and w.loop_end > w.loop_begin:
			return
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD if enabled else AudioStreamWAV.LOOP_DISABLED
		if enabled:
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = enabled
