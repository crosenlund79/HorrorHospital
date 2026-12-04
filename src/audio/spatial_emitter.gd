class_name SpatialEmitter
extends Node3D
## One positional sound source with two interchangeable spatialisation backends.
##
## STEAM_AUDIO: a Nexus Resonance [code]ResonancePlayer[/code] (Steam Audio HRTF, distance,
## air absorption, occlusion/transmission and listener reverb send).
## NATIVE: a plain [AudioStreamPlayer3D] (Godot panning + distance attenuation, Area3D reverb).
## Only one backend plays at a time; looping sounds keep their playback position across switches.
## Sounds are requested by logical name through [AssetResolver] (dry mono assets).

enum Backend { STEAM_AUDIO, NATIVE }

const GROUP := &"spatial_emitters"
const STEAM_PLAYER_CLASS := "ResonancePlayer"
## Physics layer used by native-mode Area3D reverb zones (layer 20).
const NATIVE_AREA_MASK := 1 << 19

static var current_backend: int = Backend.STEAM_AUDIO

## Logical asset names. Loops use the first; one-shots pick one at random per play.
@export var sounds: PackedStringArray = []
@export var looping := false
@export var autoplay := false
@export var volume_db := 0.0
@export var volume_variation_db := 0.0
@export var pitch_variation := 0.0
## Start loops at a random offset so several emitters with the same loop decorrelate.
@export var random_loop_offset := true
## Steam Audio source settings. Null = no Steam processing (backend falls back to native).
@export var steam_config: Resource
@export_group("Native backend")
@export var native_unit_size := 1.0
@export var native_max_distance := 0.0
## Level trim applied only in native mode (native mode has no occlusion/transmission loss).
@export var native_volume_offset_db := 0.0

var _steam: AudioStreamPlayer3D
var _native: AudioStreamPlayer3D
var _streams: Array[AudioStream] = []
var _rng := RandomNumberGenerator.new()
var _backend: int = -1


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
	add_child(_native)
	if steam_config != null and steam_audio_available():
		_steam = ClassDB.instantiate(STEAM_PLAYER_CLASS)
		_steam.name = "SteamAudio"
		_steam.set("player_config", steam_config)
		_steam.max_db = 24.0
		_steam.area_mask = 0
		add_child(_steam)
	_backend = current_backend
	if autoplay:
		play()


## Assigns logical sound names at runtime (before or after _ready).
func set_sounds(names: PackedStringArray) -> void:
	sounds = names
	if is_inside_tree():
		_load_streams()


func play(from_position := -1.0) -> void:
	if _streams.is_empty():
		return
	var player := _active_player()
	var stream: AudioStream = _streams[0] if looping else _streams[_rng.randi_range(0, _streams.size() - 1)]
	if looping:
		_set_loop(stream, true)
	player.stream = stream
	player.volume_db = _effective_volume_db(player) + _rng.randf_range(-volume_variation_db, volume_variation_db)
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_variation, pitch_variation)
	var start := from_position
	if start < 0.0:
		start = _rng.randf_range(0.0, stream.get_length()) if (looping and random_loop_offset) else 0.0
	player.play(start)


func stop() -> void:
	_native.stop()
	if _steam:
		_steam.stop()


func is_playing() -> bool:
	return _native.playing or (_steam != null and _steam.playing)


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
	var was := _active_player()
	var was_playing := was.playing
	var pos := was.get_playback_position() if was_playing else 0.0
	_backend = backend
	var now := _active_player()
	if now == was:
		return
	if looping and was_playing:
		was.stop()
		now.stream = was.stream
		now.pitch_scale = was.pitch_scale
		now.volume_db = _effective_volume_db(now)
		now.play(pos)
	# One-shots: let a playing tail finish on the old backend; next play uses the new one.


func _active_player() -> AudioStreamPlayer3D:
	if _backend == Backend.STEAM_AUDIO and _steam != null:
		return _steam
	return _native


func _effective_volume_db(player: AudioStreamPlayer3D) -> float:
	return volume_db + (native_volume_offset_db if player == _native else 0.0)


func _load_streams() -> void:
	_streams.clear()
	var resolver := AssetResolver.shared()
	for n in sounds:
		var s := resolver.get_audio(n)
		if s != null:
			_streams.append(s)


static func _set_loop(stream: AudioStream, enabled: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = enabled
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if enabled else AudioStreamWAV.LOOP_DISABLED
		if enabled:
			(stream as AudioStreamWAV).loop_end = int((stream as AudioStreamWAV).get_length() * (stream as AudioStreamWAV).mix_rate)
