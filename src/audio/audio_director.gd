class_name AudioDirector
extends Node
## One place for gameplay and encounter sound: spatial one-shots and loops at a position
## or attached to a node (Steam Audio through [SpatialEmitter]), emitters that travel
## along a path without any visible source, non-spatial layers (music, drones, "inside
## your head" sounds) with fades, a crossfaded music bed, and the perception filter on
## the World bus.
##
## Sounds are logical names resolved by [AssetResolver] (all variations, OGG/WAV/MP3,
## user files in custom/audio/). A missing sound is silent: every call still returns
## and nothing waits for audio, so encounters and gameplay never depend on it.
## Default levels live in [constant LEVELS]; every call can override them in [param opts]:
## volume_db, volume_variation_db, pitch, pitch_variation, delay, steam ("interior",
## "exterior", "none").

const GROUP := &"audio_director"
const STEAM_CONFIGS := {
	"interior": preload("res://assets/audio/steam_interior_source.tres"),
	"exterior": preload("res://assets/audio/steam_exterior_source.tres"),
}
const POOL_SIZE := 24
const MUSIC_BUS := &"Music"
const WORLD_BUS := &"World"

## Tuning table: default level (dB) and variation per logical sound. Absent = 0 dB.
const LEVELS := {
	"door_open": [-4.0, 2.0, 0.04], "door_close": [-3.0, 2.0, 0.04], "door_locked": [-2.0, 2.0, 0.05],
	"door_creak_slow": [-4.0, 1.0, 0.03], "door_slam": [2.0, 1.0, 0.03], "door_pound": [2.0, 2.0, 0.04],
	"pullcord_click": [-8.0, 2.0, 0.06], "bulb_hum": [-26.0, 0.0, 0.0], "light_flicker": [-12.0, 3.0, 0.05],
	"fuse_off": [-2.0, 0.0, 0.0], "fuse_on": [-2.0, 0.0, 0.0], "power_hum": [-22.0, 0.0, 0.0],
	"doll_interact": [-6.0, 1.0, 0.03], "doll_crier": [-8.0, 0.0, 0.0], "cane_interact": [-6.0, 1.0, 0.03],
	"crib_interact": [-5.0, 2.0, 0.04],
	"mq_head_detach": [-2.0, 2.0, 0.05], "mq_head_impact": [-2.0, 2.0, 0.08], "mq_head_roll": [-6.0, 0.0, 0.0],
	"mq_head_settle": [-6.0, 2.0, 0.05], "mq_collapse_clatter": [-1.0, 2.0, 0.05], "mq_collapse_heavy": [6.0, 1.0, 0.03],
	"spider_skitter": [-20.0, 4.0, 0.12], "roach_skitter": [-16.0, 4.0, 0.12], "roach_flutter": [-18.0, 3.0, 0.1],
	"enc_scream_man": [4.0, 2.0, 0.04], "enc_scream_woman": [4.0, 2.0, 0.04], "enc_scream_child": [3.0, 2.0, 0.04],
	"enc_run_adult": [0.0, 2.5, 0.06], "enc_run_child": [-4.0, 2.5, 0.06],
	"enc_fire_ignite": [6.0, 0.0, 0.0], "enc_fire_roar": [4.0, 0.0, 0.0], "enc_fire_crackle": [-2.0, 0.0, 0.0],
	"enc_scream_muffled": [-2.0, 1.0, 0.03],
	"enc_drain_scratch": [-6.0, 2.0, 0.05], "enc_spiders_porcelain": [-8.0, 0.0, 0.0], "enc_drain_gurgle": [-6.0, 0.0, 0.0],
	"amb_building_creak": [-14.0, 4.0, 0.08],
	# non-spatial layers
	"mus_drone_ward": [-20.0, 0.0, 0.0], "mus_encounter_swell": [-8.0, 0.0, 0.0], "mus_aftermath": [-16.0, 0.0, 0.0],
	"amb_room_tone": [-24.0, 0.0, 0.0], "enc_cane_impact_sub": [0.0, 0.0, 0.0], "enc_woozy": [-10.0, 0.0, 0.0],
}

var _pool: Array[SpatialEmitter] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _bed: Array[AudioStreamPlayer] = []
var _bed_name := ""
var _bed_db := 0.0
var _bed_timer: Timer
var _bed_crossfade := 6.0
var _bed_index := 0
var _duck_db := 0.0
var _filter_amount := 0.0


static func of(tree: SceneTree) -> AudioDirector:
	return tree.get_first_node_in_group(GROUP) as AudioDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	for i in POOL_SIZE:
		var e := _make_emitter("Pool%d" % i, false, "interior")
		_pool.append(e)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Bed%d" % i
		p.bus = _bus(MUSIC_BUS)
		add_child(p)
		_bed.append(p)
	_bed_timer = Timer.new()
	_bed_timer.one_shot = true
	_bed_timer.timeout.connect(_bed_next)
	add_child(_bed_timer)


static func level(sound: String) -> Array:
	return LEVELS.get(sound, [0.0, 0.0, 0.0])


## True when any variation of [param sound] exists (packaged or user-supplied).
static func has_sound(sound: String) -> bool:
	return not AssetResolver.shared().get_audio_set(sound).is_empty()


# ---------------------------------------------------------------- spatial

## Plays one variation of [param sound] once at [param where] (a Vector3, or a Node3D the
## sound follows while it plays). Returns the emitter used, or null when the sound is
## missing.
func play_at(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	if not has_sound(sound):
		return null
	var delay: float = opts.get("delay", 0.0)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(play_at.bind(sound, where, _without(opts, "delay")))
		return null
	var e := _take_pooled()
	_configure(e, sound, opts)
	_place(e, where)
	e.play()
	return e


## Starts a looping sound at [param where] on its own emitter (not pooled). Stop it with
## [method release]. Returns null when the sound is missing.
func loop_at(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	if not has_sound(sound):
		return null
	var e := _make_emitter("Loop_" + sound, true, opts.get("steam", "interior"))
	_configure(e, sound, opts)
	_place(e, where)
	var target := e.volume_db
	var fade_in: float = opts.get("fade_in", 0.0)
	if fade_in > 0.0:
		e.volume_db = -60.0
	e.play()
	if fade_in > 0.0:
		e.fade_to(target, fade_in)
	return e


## Fades out and frees an emitter from [method loop_at] (safe with null).
func release(e: SpatialEmitter, fade := 0.5) -> void:
	if e == null or not is_instance_valid(e):
		return
	var tw := e.fade_to(-60.0, fade, true)
	tw.tween_callback(e.queue_free)


## An invisible sound source that travels along [param points] at [param speed] m/s,
## playing [param sound] every [param interval] seconds (one-shots, e.g. footsteps or
## screams) or continuously when [param interval] <= 0 (a loop). Returns the carrier
## Node3D; it frees itself at the end of the path (after [param linger] seconds).
func travel(sound: String, points: PackedVector3Array, speed: float, interval: float, opts := {}, linger := 2.0) -> Node3D:
	var carrier := Node3D.new()
	carrier.name = "Traveller_" + sound
	add_child(carrier)
	if points.is_empty():
		carrier.queue_free()
		return carrier
	carrier.global_position = points[0]
	var tw := carrier.create_tween()
	for i in range(1, points.size()):
		var d := points[i - 1].distance_to(points[i])
		tw.tween_property(carrier, "global_position", points[i], d / maxf(speed, 0.01))
	var loop: SpatialEmitter = null
	if interval <= 0.0:
		loop = loop_at(sound, carrier, opts)
	else:
		var jitter: float = opts.get("interval_jitter", 0.0)
		_repeat(carrier, sound, interval, jitter, opts)
	tw.tween_interval(linger)
	tw.tween_callback(func():
		if loop != null:
			release(loop, 0.3)
		carrier.queue_free())
	return carrier


func _repeat(carrier: Node3D, sound: String, interval: float, jitter: float, opts: Dictionary) -> void:
	if not is_instance_valid(carrier) or carrier.is_queued_for_deletion():
		return
	play_at(sound, carrier.global_position, opts)
	var t := interval + _rng.randf_range(-jitter, jitter)
	get_tree().create_timer(maxf(t, 0.05)).timeout.connect(_repeat.bind(carrier, sound, interval, jitter, opts))


# ---------------------------------------------------------------- non-spatial

## Plays a non-spatial (stereo) layer on the Music bus. Returns the player (null when
## missing); it frees itself when finished. Options: volume_db, fade_in, delay.
func play_2d(sound: String, opts := {}) -> AudioStreamPlayer:
	var set := AssetResolver.shared().get_audio_set(sound)
	if set.is_empty():
		return null
	var p := AudioStreamPlayer.new()
	p.name = "Layer_" + sound
	p.bus = _bus(MUSIC_BUS)
	p.stream = set[_rng.randi_range(0, set.size() - 1)]
	var target: float = opts.get("volume_db", level(sound)[0])
	var fade_in: float = opts.get("fade_in", 0.0)
	p.volume_db = -60.0 if fade_in > 0.0 else target
	add_child(p)
	p.finished.connect(p.queue_free)
	var delay: float = opts.get("delay", 0.0)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(func(): if is_instance_valid(p): p.play())
	else:
		p.play()
	if fade_in > 0.0:
		p.create_tween().tween_property(p, "volume_db", target, fade_in).set_delay(delay)
	return p


func stop_2d(p: AudioStreamPlayer, fade := 1.0) -> void:
	if p == null or not is_instance_valid(p):
		return
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, maxf(fade, 0.01))
	tw.tween_callback(p.queue_free)


## Starts (or switches to) a long music/drone bed that repeats with a crossfade, so the
## file need not loop seamlessly.
func start_bed(sound: String, fade_in := 4.0, crossfade := 6.0) -> void:
	var set := AssetResolver.shared().get_audio_set(sound)
	if set.is_empty():
		return
	if _bed_name != "":
		stop_bed(fade_in)
	_bed_name = sound
	_bed_db = level(sound)[0]
	_bed_crossfade = crossfade
	_bed_play(set[0], fade_in)


func stop_bed(fade := 3.0) -> void:
	_bed_name = ""
	_bed_timer.stop()
	for p in _bed:
		if p.playing:
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", -60.0, fade)
			tw.tween_callback(p.stop)


## Lowers (or restores, with 0) the music bed, e.g. under an encounter.
func duck_bed(db: float, seconds := 2.0) -> void:
	_duck_db = db
	for p in _bed:
		if p.playing:
			p.create_tween().tween_property(p, "volume_db", _bed_db + db, seconds)


func _bed_play(stream: AudioStream, fade_in: float) -> void:
	_bed_index = 1 - _bed_index
	var p := _bed[_bed_index]
	p.stream = stream
	p.volume_db = -60.0
	p.play()
	p.create_tween().tween_property(p, "volume_db", _bed_db + _duck_db, maxf(fade_in, 0.01))
	var length := stream.get_length()
	if length > _bed_crossfade * 2.0:
		_bed_timer.start(length - _bed_crossfade)
	elif length > 0.0:
		_bed_timer.start(length)


func _bed_next() -> void:
	if _bed_name == "":
		return
	var old := _bed[_bed_index]
	var tw := old.create_tween()
	tw.tween_property(old, "volume_db", -60.0, _bed_crossfade)
	tw.tween_callback(old.stop)
	var set := AssetResolver.shared().get_audio_set(_bed_name)
	if not set.is_empty():
		_bed_play(set[_rng.randi_range(0, set.size() - 1)], _bed_crossfade)


# ---------------------------------------------------------------- perception

## Muffles and smears the world (not the music): 0 = clear, 1 = strongly muffled.
func set_perception_filter(amount: float) -> void:
	_filter_amount = clampf(amount, 0.0, 1.0)
	var bus := AudioServer.get_bus_index(WORLD_BUS)
	if bus < 0:
		return
	var on := _filter_amount > 0.01
	AudioServer.set_bus_effect_enabled(bus, 0, on)
	AudioServer.set_bus_effect_enabled(bus, 1, _filter_amount > 0.3)
	var lp := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	if lp:
		lp.cutoff_hz = lerpf(18000.0, 650.0, pow(_filter_amount, 0.6))


func get_perception_filter() -> float:
	return _filter_amount


# ---------------------------------------------------------------- internals

func _make_emitter(n: String, looping: bool, steam: String) -> SpatialEmitter:
	var e := SpatialEmitter.new()
	e.name = n
	e.looping = looping
	e.random_loop_offset = true
	e.steam_config = STEAM_CONFIGS.get(steam, null)
	e.native_unit_size = 1.0
	add_child(e)
	return e


func _take_pooled() -> SpatialEmitter:
	for i in POOL_SIZE:
		var idx := (_next + i) % POOL_SIZE
		if not is_instance_valid(_pool[idx]) or _pool[idx].is_queued_for_deletion():
			_pool[idx] = _make_emitter("Pool%d" % idx, false, "interior")
		var e := _pool[idx]
		if not e.is_playing():
			_next = (_next + i + 1) % POOL_SIZE
			return e
	var e := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	return e


func _configure(e: SpatialEmitter, sound: String, opts: Dictionary) -> void:
	var lv := level(sound)
	e.set_sounds(PackedStringArray([sound]))
	e.volume_db = opts.get("volume_db", lv[0]) + opts.get("gain_db", 0.0)
	e.volume_variation_db = opts.get("volume_variation_db", lv[1])
	e.pitch_variation = opts.get("pitch_variation", lv[2])
	e.pitch_scale = opts.get("pitch", 1.0)


func _place(e: SpatialEmitter, where: Variant) -> void:
	if where is Node3D:
		if e.get_parent() != where:
			e.reparent(where, false)
		e.position = Vector3.ZERO
		# a pooled emitter returns to the director once its sound has finished
		if e in _pool:
			_return_later(e)
	elif where is Vector3:
		if e.get_parent() != self:
			e.reparent(self, false)
		e.global_position = where


func _return_later(e: SpatialEmitter) -> void:
	await get_tree().create_timer(0.25).timeout
	while is_instance_valid(e) and e.is_playing():
		await get_tree().create_timer(0.25).timeout
	if is_instance_valid(e) and e.get_parent() != self and is_instance_valid(self):
		var keep := e.global_position
		e.reparent(self, false)
		e.global_position = keep


static func _without(d: Dictionary, key: String) -> Dictionary:
	var c := d.duplicate()
	c.erase(key)
	return c


static func _bus(n: StringName) -> StringName:
	return n if AudioServer.get_bus_index(n) >= 0 else &"Master"
