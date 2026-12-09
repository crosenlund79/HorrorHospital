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
## volume_db, volume_variation_db, pitch, pitch_variation, delay, from (start offset in
## seconds), steam ("interior", "exterior", "glass" (a pane radiating into the room),
## "close" (no distance roll-off within 3 m and no reverb send), "none").

const GROUP := &"audio_director"
const STEAM_CONFIGS := {
	"interior": preload("res://assets/audio/steam_interior_source.tres"),
	"exterior": preload("res://assets/audio/steam_exterior_source.tres"),
	"glass": preload("res://assets/audio/steam_glass_source.tres"),
	"close": preload("res://assets/audio/steam_close_source.tres"),
}
## Most one-shot emitters alive at once. They are created on demand and freed when their
## sound ends, so idle ones never hold a Steam Audio simulation source.
const POOL_SIZE := 16
const MUSIC_BUS := &"Music"
## Non-spatial layers other than music (drones, encounter layers, "inside the head").
const LAYER_BUS := &"Ambience"
const WORLD_BUS := &"World"

## Tuning table: loudness target (LUFS at the source, before distance and occlusion),
## volume variation (dB) and pitch variation per logical sound. Each variation is first
## brought to about 0 LUFS from its measured loudness (assets/audio/loudness.cfg, see
## [method AssetResolver.norm_db]), so the targets compare sounds, not files. Absent
## names use [constant DEFAULT_TARGET].
const DEFAULT_TARGET := -24.0
const LEVELS := {
	# R001: the Hall of Memories
	"mem_portal_hum": [-40.0, 0.0, 0.0], "mem_lock_click": [-24.0, 1.0, 0.04], "mem_chime": [-28.0, 1.0, 0.03],
	"mem_whoosh": [-30.0, 1.0, 0.05], "mem_floor_crack": [-14.0, 1.0, 0.03], "mem_fall_land": [-16.0, 1.0, 0.03],
	"mem_bell": [-24.0, 0.5, 0.01], "mem_wrong": [-22.0, 1.0, 0.02], "mem_rope_creak": [-26.0, 2.0, 0.05],
	# R002: the first memories
	"m1_wind_open": [-24.0, 0.0, 0.0], "m1_gust": [-25.0, 2.0, 0.06], "m1_fall_rush": [-17.0, 0.0, 0.0],
	"m1_rope_strain": [-27.0, 2.0, 0.08], "m2_skitter_mass": [-29.0, 0.0, 0.0],
	"m5_water_pour": [-22.0, 0.0, 0.0], "m5_water_lap": [-28.0, 0.0, 0.0], "m5_underwater": [-23.0, 0.0, 0.0],
	"m5_bubbles": [-27.0, 2.0, 0.1], "m5_heartbeat": [-21.0, 0.0, 0.0], "m5_valve": [-23.0, 1.0, 0.05],
	"m6_bell_high": [-27.0, 1.0, 0.0], "m6_chime_low": [-26.0, 1.0, 0.0], "m6_bare_step": [-31.0, 2.0, 0.06],
	"mem_tape_hiss": [-32.0, 0.0, 0.0], "mem_origin_personal": [-31.0, 0.0, 0.0], "mem_origin_fictional": [-31.0, 0.0, 0.0],
	# doors, switches, electricity
	"door_open": [-21.0, 1.5, 0.04], "door_close": [-20.0, 1.5, 0.04], "door_locked": [-21.0, 1.5, 0.05],
	"door_creak_slow": [-25.0, 1.0, 0.03], "door_slam": [-12.0, 1.0, 0.03], "door_pound": [-13.0, 1.5, 0.04],
	"pullcord_click": [-27.0, 1.5, 0.06], "bulb_hum": [-46.0, 0.0, 0.0], "light_flicker": [-30.0, 2.0, 0.05],
	"fuse_off": [-19.0, 0.0, 0.02], "fuse_on": [-19.0, 0.0, 0.02], "power_hum": [-40.0, 0.0, 0.0],
	# props
	"doll_interact": [-27.0, 1.0, 0.03], "doll_crier": [-22.0, 0.0, 0.0], "cane_interact": [-26.0, 1.0, 0.03],
	"crib_interact": [-26.0, 1.5, 0.04],
	# mannequins (template_ sounds included)
	"mannequin_step": [-22.0, 2.0, 0.04], "mannequin_creak": [-24.0, 2.0, 0.05], "mannequin_friction": [-27.0, 2.0, 0.05],
	"mannequin_settle": [-25.0, 2.0, 0.04],
	"mq_head_detach": [-18.0, 1.5, 0.05], "mq_head_impact": [-20.0, 2.0, 0.08], "mq_head_roll": [-25.0, 0.0, 0.0],
	"mq_head_settle": [-23.0, 1.5, 0.05], "mq_collapse_clatter": [-16.0, 1.5, 0.05], "mq_collapse_heavy": [-9.0, 1.0, 0.03],
	# creatures
	"spider_skitter": [-41.0, 3.0, 0.12], "roach_skitter": [-37.0, 3.0, 0.12], "roach_flutter": [-38.0, 2.0, 0.1],
	# encounters
	"enc_scream_man": [-11.0, 1.5, 0.04], "enc_scream_woman": [-11.0, 1.5, 0.04], "enc_scream_child": [-12.0, 1.5, 0.04],
	"enc_run_adult_step": [-15.0, 2.0, 0.05], "enc_run_child_step": [-19.0, 2.0, 0.05],
	"enc_fire_ignite": [-9.0, 0.0, 0.0], "enc_fire_roar": [-15.0, 0.0, 0.0], "enc_fire_crackle": [-21.0, 0.0, 0.0],
	"enc_scream_muffled": [-18.0, 1.0, 0.03],
	"enc_drain_scratch": [-27.0, 1.5, 0.05], "enc_spiders_porcelain": [-29.0, 0.0, 0.0], "enc_drain_gurgle": [-22.0, 1.0, 0.04],
	"enc_carnival_distant": [-24.0, 0.0, 0.0], "enc_carnival_rise": [-8.0, 0.0, 0.0], "enc_clown_horn": [-11.0, 0.0, 0.0],
	"enc_clown_laughter": [-13.0, 0.0, 0.0],
	# ambience: rare positional sounds (see [Soundscape])
	"amb_building_creak": [-32.0, 3.0, 0.08], "amb_pipe_knocking": [-31.0, 3.0, 0.06], "amb_distance_bang": [-27.0, 2.0, 0.05],
	"amb_distance_scrape": [-31.0, 2.0, 0.05], "amb_air_whistle": [-37.0, 2.0, 0.04], "amb_phantom_steps": [-31.0, 2.0, 0.03],
	"amb_child_laughter": [-35.0, 1.5, 0.03], "amb_whisper": [-35.0, 1.5, 0.03], "amb_sobbing": [-37.0, 1.5, 0.03],
	"amb_breathing": [-38.0, 1.5, 0.03],
	# player body
	"player_cloth_rustle": [-37.0, 3.0, 0.08],
	# cabin
	"typewriter_key": [-17.0, 1.0, 0.02], "typewriter_mechanism": [-22.0, 1.0, 0.02], "whiskey_ice": [-31.0, 1.0, 0.03],
	"amb_cabin_wood_creak": [-33.0, 2.0, 0.05],
	# non-spatial layers (absolute LUFS; no distance)
	"mus_encounter_swell": [-22.0, 0.0, 0.0], "mus_aftermath": [-32.0, 0.0, 0.0],
	"amb_room_tone": [-44.0, 0.0, 0.0], "enc_cane_impact_sub": [-15.0, 0.0, 0.0], "enc_woozy": [-28.0, 0.0, 0.0],
	"claire_breathing": [-47.0, 0.0, 0.0], "claire_wake": [-30.0, 0.0, 0.0],
	"amb_cabin_room": [-40.0, 0.0, 0.0], "amb_forest_night": [-42.0, 0.0, 0.0],
	# Operation 005: Claire (non-spatial, her own breath), the elevator, the hands, the
	# lighter, the basement
	"claire_gasp": [-24.0, 1.5, 0.03], "claire_breathing_heavy": [-36.0, 0.0, 0.0],
	"elev_motor_loop": [-27.0, 0.0, 0.0], "elev_rattle_loop": [-31.0, 0.0, 0.0], "elev_start": [-20.0, 1.0, 0.02],
	"elev_stop": [-20.0, 1.0, 0.02], "elev_door_open": [-22.0, 1.0, 0.03], "elev_door_close": [-22.0, 1.0, 0.03],
	"elev_bell": [-26.0, 0.5, 0.01], "elev_button": [-31.0, 2.0, 0.05], "elev_halt_screech": [-10.0, 0.5, 0.02],
	"elev_doors_forced": [-17.0, 1.0, 0.03], "elev_door_strain": [-20.0, 2.0, 0.06],
	"elev_door_slam_violent": [-8.0, 0.5, 0.02], "elev_restart": [-18.0, 0.5, 0.02],
	"enc_beyond_doors": [-14.0, 0.0, 0.0], "enc_hands_dissolve": [-22.0, 0.5, 0.02],
	"lighter_open": [-27.0, 1.5, 0.04], "lighter_close": [-26.0, 1.5, 0.04], "lighter_strike": [-25.0, 1.5, 0.05],
	"lighter_strike_fail": [-27.0, 1.5, 0.05], "lighter_flame_loop": [-44.0, 0.0, 0.0],
	"bsm_drip_puddle": [-33.0, 3.0, 0.1], "bsm_pipe_groan": [-29.0, 2.0, 0.05], "drip": [-38.0, 0.0, 0.0],
	# the Carnival Window: what is left of the fair outside (far off, through the glass),
	# the taps on the pane, the mannequin (its laugh is levelled by the encounter itself)
	"carnival_ambience_loop": [-17.0, 0.0, 0.0], "carnival_music_loop": [-19.0, 0.0, 0.0],
	"carnival_laughter_children": [-15.0, 3.0, 0.03], "carnival_laughter_clown_distant": [-17.0, 2.5, 0.02],
	"carnival_window_claw_tap_01": [-27.0, 0.0, 0.0], "carnival_window_claw_tap_02": [-17.0, 0.0, 0.0],
	"carnival_mannequin_emergence": [-12.0, 0.0, 0.0], "carnival_mannequin_disintegration": [-20.0, 0.0, 0.0],
	# Operation 006: the camera's glimpses and the staff quarters' projector
	"mannequin_subtle_joint_creak": [-38.0, 2.0, 0.06], "projector_8mm_loop": [-27.0, 0.0, 0.0],
	# Operation 011: the locked room, the red candles, the Temptation
	"lr_knock_claire": [-20.0, 1.5, 0.05], "lr_knock_inside": [-18.0, 1.5, 0.04],
	"lr_scratch_inside": [-24.0, 1.0, 0.03], "lr_drag_furniture": [-22.0, 1.0, 0.03],
	"lr_hammer": [-7.0, 0.5, 0.02], "lr_voice_go_away": [-26.0, 0.0, 0.0], "lr_voice_go_away_claire": [-26.0, 0.0, 0.0],
	"cnd_heavy_impact": [-6.0, 0.5, 0.02], "cnd_impact_sub": [-9.0, 0.0, 0.0],
	"cnd_ignite": [-31.0, 1.5, 0.05], "cnd_flames_out": [-30.0, 0.0, 0.0],
	"tmp_roll_glass": [-31.0, 0.0, 0.0], "tmp_roll_pen": [-33.0, 0.0, 0.0],
	"tmp_pickup_pills": [-27.0, 1.5, 0.04], "tmp_pickup_pen": [-29.0, 1.5, 0.04], "tmp_pickup_paper": [-29.0, 1.5, 0.04],
	# Operation 012: the children's ward (the ball, the music box, the rocking horse, toys)
	"cw_ball_roll": [-30.0, 0.0, 0.0], "cw_ball_bounce": [-27.0, 1.5, 0.04], "cw_ball_tap": [-28.0, 1.5, 0.04],
	"cw_music_box": [-31.0, 1.0, 0.0], "cw_rock_creak": [-31.0, 2.0, 0.05], "cw_toy_scrape": [-33.0, 2.0, 0.05],
}

## Operation 011: existing sounds that stand in for a logical sound that has no files of
## its own (yet). The stand-in plays at the logical sound's level; files supplied later
## under the logical name (template_, _inbox or custom/) take over automatically.
const ALIASES := {
	"lr_scratch_inside": ["enc_drain_scratch", "scratch"],
	"lr_drag_furniture": ["amb_distance_scrape"],
	"lr_hammer": ["door_pound"],
	"lr_voice_go_away": ["amb_whisper"],
	"lr_voice_go_away_claire": ["amb_whisper"],
	"cnd_heavy_impact": ["mq_collapse_heavy"],
	"cnd_impact_sub": ["enc_cane_impact_sub"],
	"cnd_ignite": ["lighter_strike"],
	"cnd_flames_out": ["lighter_close"],
	"tmp_pickup_pen": ["player_hand_contact"],
	"cw_ball_roll": ["tmp_roll_glass"],
	"cw_ball_bounce": ["player_hand_contact"],
	"cw_ball_tap": ["player_hand_contact"],
	"cw_rock_creak": ["amb_cabin_wood_creak", "mannequin_subtle_joint_creak"],
	"cw_toy_scrape": ["amb_distance_scrape"],
	# R001 - the Hall of Memories (until dedicated recordings exist)
	"mem_floor_crack": ["mq_collapse_heavy", "amb_building_creak"],
	"mem_fall_land": ["mq_collapse_heavy", "enc_cane_impact_sub"],
	"mem_bell": ["elev_bell"],
	"mem_wrong": ["fuse_off", "door_locked"],
	"mem_rope_creak": ["amb_cabin_wood_creak", "mannequin_subtle_joint_creak"],
	"mem_lock_click": ["pullcord_click"],
	"mem_portal_hum": ["power_hum"],
	"mem_chime": ["elev_bell"],
	"mem_whoosh": ["enc_woozy"],
	# R002 - the first memories (procedural stand-ins in assets/audio; these name fallbacks)
	"m1_wind_open": ["wind", "amb_air_whistle"],
	"m1_gust": ["wind", "amb_air_whistle"],
	"m1_fall_rush": ["wind"],
	"m1_rope_strain": ["mem_rope_creak", "amb_cabin_wood_creak"],
	"m2_skitter_mass": ["enc_spiders_porcelain", "spider_skitter"],
	"m5_water_pour": ["bsm_drip_puddle", "drip"],
	"m5_water_lap": ["bsm_drip_puddle", "drip"],
	"m5_underwater": ["amb_drone_low"],
	"m5_bubbles": ["enc_drain_gurgle"],
	"m5_heartbeat": ["enc_cane_impact_sub"],
	"m5_valve": ["elev_door_strain", "mannequin_friction"],
	"m6_bell_high": ["mem_bell", "elev_bell"],
	"m6_chime_low": ["mem_chime", "elev_bell"],
	"m6_bare_step": ["amb_phantom_steps", "footstep"],
	"mem_tape_hiss": ["amb_room_tone"],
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
	return LEVELS.get(sound, [DEFAULT_TARGET, 0.0, 0.0])


## True when any variation of [param sound] exists (packaged or user-supplied).
static func has_sound(sound: String) -> bool:
	return not AssetResolver.shared().get_audio_set(sound).is_empty()


## The name whose files actually play for [param sound]: itself when it has files,
## else its first available stand-in from [constant ALIASES], else "".
static func resolve(sound: String) -> String:
	if has_sound(sound):
		return sound
	for alt: String in ALIASES.get(sound, []):
		if has_sound(alt):
			return alt
	return ""


# ---------------------------------------------------------------- spatial

## Plays one variation of [param sound] once at [param where] (a Vector3, or a Node3D the
## sound follows while it plays). Returns the emitter used, or null when the sound is
## missing.
func play_at(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	if resolve(sound) == "":
		return null
	var delay: float = opts.get("delay", 0.0)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(play_at.bind(sound, where, _without(opts, "delay")))
		return null
	var e := _take_pooled(opts.get("steam", "interior"))
	_configure(e, sound, opts)
	_place(e, where)
	e.play(opts.get("from", -1.0))
	return e


## Plays an [AudioStream] made at runtime (not a logical sound) once at [param where],
## at [code]opts.volume_db[/code] with no loudness normalisation. Same options as
## [method play_at] (steam, from). Returns the emitter.
func play_stream_at(stream: AudioStream, where: Variant, opts := {}) -> SpatialEmitter:
	if stream == null:
		return null
	var e := _take_pooled(opts.get("steam", "interior"))
	e.normalize = false
	e.volume_db = opts.get("volume_db", 0.0)
	e.set_stream(stream)
	_place(e, where)
	e.play(opts.get("from", 0.0))
	return e


## Starts a looping sound at [param where] on its own emitter (not pooled). Stop it with
## [method release]. Returns null when the sound is missing.
func loop_at(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	if resolve(sound) == "":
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
		_repeat(carrier.get_instance_id(), sound, interval, jitter, opts)
	tw.tween_interval(linger)
	tw.tween_callback(func():
		if loop != null:
			release(loop, 0.3)
		carrier.queue_free())
	return carrier


func _repeat(carrier_id: int, sound: String, interval: float, jitter: float, opts: Dictionary) -> void:
	var carrier := instance_from_id(carrier_id) as Node3D
	if carrier == null or carrier.is_queued_for_deletion():
		return
	play_at(sound, carrier.global_position, opts)
	var t := interval + _rng.randf_range(-jitter, jitter)
	get_tree().create_timer(maxf(t, 0.05)).timeout.connect(_repeat.bind(carrier_id, sound, interval, jitter, opts))


# ---------------------------------------------------------------- non-spatial

## Plays a non-spatial (stereo) layer on the Music bus. Returns the player (null when
## missing); it frees itself when finished. Options: volume_db, fade_in, delay.
func play_2d(sound: String, opts := {}) -> AudioStreamPlayer:
	var set := AssetResolver.shared().get_audio_set(sound)
	if set.is_empty():
		return null
	var p := AudioStreamPlayer.new()
	p.name = "Layer_" + sound
	p.bus = _bus(LAYER_BUS)
	p.stream = set[_rng.randi_range(0, set.size() - 1)]
	var target: float = opts.get("volume_db", level(sound)[0]) + opts.get("gain_db", 0.0)
	target += minf(AssetResolver.norm_db(p.stream), AssetResolver.max_gain_db(p.stream, -1.0) - target)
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


# ---------------------------------------------------------------- encounters

var _active_encounters := 0


## Called by [Encounter]: while any runs, the music ducks and random ambience pauses.
func encounter_state(active: bool) -> void:
	_active_encounters = maxi(_active_encounters + (1 if active else -1), 0)
	var on := _active_encounters > 0
	var music := MusicDirector.of(get_tree())
	if music:
		music.duck(-14.0 if on else 0.0, 2.0 if on else 12.0)
	var amb := AmbienceDirector.of(get_tree())
	if amb:
		amb.set_encounter_active(on)
		amb.duck(-6.0 if on else 0.0, 3.0 if on else 15.0)


func is_encounter_active() -> bool:
	return _active_encounters > 0


func active_encounter_count() -> int:
	return _active_encounters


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
	e.normalize = true
	add_child(e)
	return e


func _take_pooled(steam := "interior") -> SpatialEmitter:
	_pool = _pool.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	if _pool.size() >= POOL_SIZE:
		var oldest: SpatialEmitter = _pool.pop_front()
		oldest.queue_free()
	var e := _make_emitter("OneShot%d" % _next, false, steam)
	_next += 1
	_pool.append(e)
	_free_when_done(e)
	return e


func _free_when_done(e: SpatialEmitter) -> void:
	await get_tree().create_timer(0.3).timeout
	while is_instance_valid(e) and e.is_playing():
		await get_tree().create_timer(0.3).timeout
	if is_instance_valid(e):
		e.queue_free()


func _configure(e: SpatialEmitter, sound: String, opts: Dictionary) -> void:
	var lv := level(sound)
	e.set_sounds(PackedStringArray([resolve(sound)]))
	e.volume_db = opts.get("volume_db", lv[0]) + opts.get("gain_db", 0.0)
	e.volume_variation_db = opts.get("volume_variation_db", lv[1])
	e.pitch_variation = opts.get("pitch_variation", lv[2])
	e.pitch_scale = opts.get("pitch", 1.0)


func _place(e: SpatialEmitter, where: Variant) -> void:
	if where is Node3D:
		if e.get_parent() != where:
			e.reparent(where, false)
		e.position = Vector3.ZERO
	elif where is Vector3:
		if e.get_parent() != self:
			e.reparent(self, false)
		e.global_position = where




static func _without(d: Dictionary, key: String) -> Dictionary:
	var c := d.duplicate()
	c.erase(key)
	return c


static func _bus(n: StringName) -> StringName:
	return n if AudioServer.get_bus_index(n) >= 0 else &"Master"
