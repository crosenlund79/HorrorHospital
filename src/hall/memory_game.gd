class_name MemoryGame
extends "res://src/app/main.gd"
## The hub of the Hall of Memories (R001, hub-and-instance architecture). It persists for
## the whole game and owns everything that lives longer than one environment: the player,
## audio, monologue, pause menu, the central [MemoryGameState], the [MemoryRegistry], the
## transition/loading veil ([BrainLoader]) and the developer tools ([MemoryDevPanel]).
##
## Exactly one playable environment is under $World at any time: the [Hallway] of the
## current elevation, or one [MemoryModule]. A memory's scene is never loaded before Claire
## knocks on its door (an accessible knock starts a threaded load) and never instantiated
## before she enters its portal. Entering: veil -> hallway freed -> scene instantiated ->
## [method MemoryModule.begin] -> Claire at its entry -> veil lifts. Returning: veil ->
## result processed once -> memory freed -> hallway rebuilt from the state -> Claire outside
## the door (or at the arrival door after an ascent or a fall). Loaded scenes stay cached for
## the last [constant MAX_CACHED_SCENES] memories only.
##
## Steam Audio: every swap goes through [SteamAudioLifecycle] here (suspend the simulation,
## release and free the outgoing environment, add the incoming one, resume), so acoustic
## geometry is never attached or detached while the simulation worker commits the scene.
## Memory modules take no part in it.

const ELEVATION_DIR := "res://src/hall/elevations/"
const MAX_CACHED_SCENES := 3

@onready var world: Node3D = $World

var registry: MemoryRegistry
var state: MemoryGameState
var hallway: Hallway
var module: MemoryModule
var loader: BrainLoader
var notes: HallNotes
var dev: MemoryDevPanel
var acoustics: SteamAudioLifecycle

var _player: FirstPersonPlayer
var _busy := false
var _cache: Dictionary = {}          # scene path -> PackedScene
var _cache_order: Array[String] = []
var _requested: Dictionary = {}      # scene path -> true (threaded load in flight)
var _cheat_seen := false
var _map_line_done := false
var _pending_enter := 0
var _opening: OpeningSequence


func _ready() -> void:
	acoustics = SteamAudioLifecycle.new(get_node_or_null("ResonanceRuntime"))
	SteamAudioLifecycle.current = acoustics
	registry = MemoryRegistry.new()
	state = MemoryGameState.new(registry, _load_elevations())
	loader = BrainLoader.new()
	loader.name = "Loader"
	add_child(loader)
	notes = HallNotes.new()
	notes.name = "Notes"
	add_child(notes)
	_player = $Player as FirstPersonPlayer
	_opening = get_node_or_null("OpeningSequence") as OpeningSequence
	var opening := _opening != null and _opening.running
	_build_hallway(opening)
	if not opening:
		_place(hallway.arrival_transform())
		if GameSettings.intro_skipped:
			# (the introduction was skipped during the menu's flight: fade in where she starts)
			GameSettings.intro_skipped = false
			loader.set_black()
			loader.fade_in.call_deferred(0.9)
	super._ready()
	dev = MemoryDevPanel.new()
	dev.name = "MemoryDevPanel"
	dev.game = self
	add_child(dev)
	_cheat_seen = CheatMode.enabled()
	state.changed.connect(func():
		if hallway and is_instance_valid(hallway):
			hallway.refresh())
	print("[UnwrittenMemories] Hall of Memories: %d memories registered, %d elevations." % [registry.size(), state.elevations.size()])
	_start_acoustics.call_deferred()


func _exit_tree() -> void:
	if SteamAudioLifecycle.current == acoustics:
		SteamAudioLifecycle.current = null


## Leaving for the menu (or quitting): the active environment's acoustic geometry is
## released like on any swap before the runtime shuts down.
func _shutdown_audio() -> void:
	_busy = true
	if acoustics:
		await acoustics.suspend(get_tree())
		var env: Node3D = module if module else hallway
		if module:
			module.cleanup()
		module = null
		hallway = null
		await acoustics.release_environment(get_tree(), env)
	await super()


## The first hallway's acoustic geometry, registered the same way as after every swap.
func _start_acoustics() -> void:
	_busy = true
	await acoustics.suspend(get_tree())
	await acoustics.flush(get_tree(), hallway)
	await acoustics.resume(get_tree())
	_busy = false


func _load_elevations() -> Array[ElevationDefinition]:
	var out: Array[ElevationDefinition] = []
	for f in ResourceLoader.list_directory(ELEVATION_DIR):
		if f.ends_with(".tres") or f.ends_with(".res"):
			var e := ResourceLoader.load(ELEVATION_DIR + f) as ElevationDefinition
			if e:
				out.append(e)
	out.sort_custom(func(a, b): return a.index < b.index)
	return out


## The room the opening's cabin bathroom stands behind ([OpeningSequence]).
func opening_room() -> Node3D:
	return hallway


## Where a skipped opening leaves Claire ([method OpeningSequence.skip]).
func opening_start_transform() -> Transform3D:
	return hallway.arrival_transform() if hallway else Transform3D.IDENTITY


func _process(_delta: float) -> void:
	if CheatMode.enabled() != _cheat_seen:
		_cheat_seen = CheatMode.enabled()
		if hallway and is_instance_valid(hallway):
			hallway.refresh()


# ---------------------------------------------------------------- the hallway

func _build_hallway(with_bathroom := false) -> void:
	hallway = Hallway.new()
	hallway.setup(state, with_bathroom)
	world.add_child(hallway)
	hallway.knocked.connect(_on_knock)
	hallway.portal_entered.connect(enter_memory)
	hallway.map_examined.connect(_on_map_examined)
	var mono := Monologue.of(get_tree())
	if mono:
		mono.context = "hall"


## R001.1: nothing said or queued in one environment carries over into the next.
func _hush(context: String) -> void:
	var mono := Monologue.of(get_tree())
	if mono:
		mono.silence()
		mono.context = context


## Claire's line [param id], once; false if it was said before (or cannot be said here).
func _say(id: String) -> bool:
	var mono := Monologue.of(get_tree())
	return mono != null and mono.say(id)


func _on_map_examined() -> void:
	if _map_line_done or (_opening and _opening.running):
		return
	_map_line_done = true
	var mono := Monologue.of(get_tree())
	if mono:
		mono.say("map_who_is_claire", {"delay": 0.6})


## Claire knocked: the room may answer; if she may go in, the lock clicks and the memory
## starts loading in the background.
func _on_knock(door: MemoryDoor) -> void:
	var id := door.memory_id
	var def := registry.get_definition(id)
	var ad := AudioDirector.of(get_tree())
	var side := door.global_basis.x * 0.75
	var knock_at := door.global_position + side + Vector3(0, 1.35, 0)
	var behind := door.portal.global_position + Vector3(0, 1.3, 0) if door.portal else knock_at
	if ad:
		ad.play_at("lr_knock_claire", knock_at)
	var accessible := state.can_access(id)
	if accessible and def:
		_request_load(def.scene_path)
	await get_tree().create_timer(1.5, false).timeout
	if not is_instance_valid(door):
		return
	if accessible:
		if ad:
			ad.play_at("lr_knock_inside", behind, {"gain_db": -2.0})
		await get_tree().create_timer(1.6, false).timeout
		if not is_instance_valid(door):
			return
		if ad:
			ad.play_at("mem_lock_click", door.global_position + side + Vector3(0, 1.0, 0), {"steam": "close"})
		state.mark_unlocked(id)
		door.answer_knock(true)
		_say("hall_door_answered")
	else:
		# usually nothing at all; sometimes something stirs, and nothing opens
		if ad and randf() < 0.45:
			var s: String = ["amb_whisper", "mannequin_friction", "lr_knock_inside", "amb_breathing"].pick_random()
			ad.play_at(s, behind, {"gain_db": -8.0})
		await get_tree().create_timer(1.0, false).timeout
		if is_instance_valid(door):
			door.answer_knock(false)
			_say("hall_door_silent")


# ---------------------------------------------------------------- memories

## Enters memory [param id] (through its portal, or directly from the developer tools).
func enter_memory(id: int) -> void:
	if _busy:
		return
	if module:
		# (developer tools from inside a memory: leave it first, then go)
		_pending_enter = id
		module.force_outcome(MemoryResult.Outcome.ABANDONED)
		return
	var def := registry.get_definition(id)
	if def == null or def.scene_path == "" or not ResourceLoader.exists(def.scene_path):
		notes.note("Memory #%d has no scene." % id)
		return
	_busy = true
	_freeze(true)
	_request_load(def.scene_path)
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("mem_whoosh"))
	await loader.fade_out(0.5)
	_hush("memory")
	await _unload_environment()
	var scene := await _obtain_scene(def.scene_path)
	var m: MemoryModule = scene.instantiate() as MemoryModule if scene else null
	if m == null:
		push_warning("MemoryGame: memory #%d (%s) is not a MemoryModule scene" % [id, def.scene_path])
		_build_hallway()
		_place(hallway.arrival_transform())
		await _settle()
		notes.note("That memory will not open.")
		await loader.fade_in()
		return
	m.name = "Memory%d" % id
	module = m
	acoustics.prepare(m)
	world.add_child(m)
	m.completed.connect(_on_memory_completed, CONNECT_ONE_SHOT)
	m.begin(state.make_context(id, CheatMode.enabled()))
	_place(m.entry_transform())
	await _settle()
	await loader.fade_in(0.8)


func _on_memory_completed(result: MemoryResult) -> void:
	while _busy:
		await get_tree().process_frame
	_busy = true
	_freeze(true)
	var old_elev := state.elevation
	var falling := result.elevation_change < 0
	var beyond_top := result.elevation_change > 0 and old_elev >= state.top_elevation() and result.outcome == MemoryResult.Outcome.PASS
	if falling:
		loader.set_black()
	else:
		await loader.fade_out(0.5)
	var msgs := state.apply_result(result)
	_hush("hall")
	await _unload_environment()
	if state.lost or beyond_top:
		await acoustics.resume(get_tree())
	if state.lost:
		await _ending("It is too much.\nThe hall folds in around her, and she lets go.", "Stress overwhelmed Claire — provisional losing state.")
		return
	if beyond_top:
		await _ending("The way up ends here — for now.", "R001 · The Foundation — end of the prototype.")
		return
	_build_hallway()
	if falling or state.elevation != old_elev:
		_place(hallway.arrival_transform())
	else:
		_place(hallway.outside_transform(result.memory_id))
	await _settle()
	if falling:
		_landing()
	await loader.fade_in(0.9 if falling else 0.7)
	# Claire says it the first time; afterwards the hall's notes do
	if state.elevation > old_elev:
		if not _say("hall_higher"):
			notes.note("Higher. The doors here are not the same.", 5.0)
	elif state.elevation < old_elev:
		if not _say("hall_fell"):
			notes.note("She has fallen back to where she was before.", 5.0)
	elif falling:
		if not _say("hall_fell"):
			notes.note("The floor gave way — and she is back where she started.", 5.0)
	else:
		_say("hall_returned")
	for i in msgs.size():
		notes.note(msgs[i], 5.0, 0.8 + i * 1.4)
	if _pending_enter != 0:
		var next := _pending_enter
		_pending_enter = 0
		enter_memory(next)


## Frees the current environment (hallway or memory) and its sound sources, with the Steam
## Audio simulation suspended; [method _settle] resumes it once the next one is in place.
func _unload_environment() -> void:
	await acoustics.suspend(get_tree())
	var env: Node3D = module if module else hallway
	if module:
		module.cleanup()
	module = null
	hallway = null
	await acoustics.release_environment(get_tree(), env)


func _request_load(path: String) -> void:
	if path == "" or _cache.has(path) or _requested.has(path):
		return
	if ResourceLoader.load_threaded_request(path, "", true) == OK:
		_requested[path] = true


## The memory's PackedScene: from the small cache, a finished background load, or by
## waiting for one (the brain appears only if that takes a noticeable moment).
func _obtain_scene(path: String) -> PackedScene:
	if _cache.has(path):
		_cache_order.erase(path)
		_cache_order.append(path)
		return _cache[path]
	_request_load(path)
	var start := Time.get_ticks_msec()
	var prog := []
	var scene: PackedScene
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, prog)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			scene = ResourceLoader.load_threaded_get(path) as PackedScene
			break
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			scene = load(path) as PackedScene
			break
		if Time.get_ticks_msec() - start > int(BrainLoader.SHOW_AFTER * 1000.0):
			loader.show_brain()
			loader.progress = float(prog[0]) if not prog.is_empty() else -1.0
		await get_tree().process_frame
	_requested.erase(path)
	loader.progress = 1.0
	if scene:
		_cache[path] = scene
		_cache_order.append(path)
		while _cache_order.size() > MAX_CACHED_SCENES:
			_cache.erase(_cache_order.pop_front())
	return scene


func cached_scenes() -> Array[String]:
	return _cache_order.duplicate()


# ---------------------------------------------------------------- Claire

func _place(xf: Transform3D) -> void:
	if _player == null:
		return
	_player.velocity = Vector3.ZERO
	_player.global_position = xf.origin
	_player.set_yaw(xf.basis.get_euler().y)
	_player.set_pitch(0.0)
	_player.reset_physics_interpolation()


func _freeze(on: bool) -> void:
	if _player == null:
		return
	_player.movement_enabled = not on
	_player.look_enabled = not on
	_player.autopilot = Vector3.ZERO
	_player.velocity = Vector3.ZERO


func _settle() -> void:
	await acoustics.flush(get_tree(), module if module else hallway)
	await acoustics.resume(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	loader.hide_brain()
	_freeze(false)
	_busy = false


## After a fall: she comes down hard, and gets up.
func _landing() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_2d(AudioDirector.resolve("mem_fall_land"))
	if _player and _player.head:
		var rest := _player.head.position
		_player.head.position = rest - Vector3(0, 0.75, 0)
		_player.set_pitch(deg_to_rad(-35.0))
		_freeze(true)
		var tw := create_tween().set_parallel()
		tw.tween_property(_player.head, "position", rest, 1.6).set_delay(0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(_player.set_pitch, deg_to_rad(-35.0), 0.0, 1.4).set_delay(0.8).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(_freeze.bind(false))


func _ending(text: String, sub: String) -> void:
	loader.set_black()
	var layer := CanvasLayer.new()
	layer.layer = LAYER_ENDING
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	layer.add_child(box)
	for t in [[text, 30, Color(0.9, 0.88, 0.84)], [sub, 18, Color(0.6, 0.6, 0.62)]]:
		var l := Label.new()
		l.text = t[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", t[1])
		l.add_theme_color_override("font_color", t[2])
		box.add_child(l)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 1.5)
	await get_tree().create_timer(7.0).timeout
	return_to_menu()


const LAYER_ENDING := 106


# ---------------------------------------------------------------- developer actions
# (F10, [MemoryDevPanel]; R002: available only while Cheat Mode is on)

## Leaves the current memory at once (nothing recorded but an abandoned visit, no stress).
func dev_return() -> void:
	if module and not module.is_finished():
		module.finish(MemoryResult.Outcome.ABANDONED, {"stress_delta": 0.0})


## Starts the current memory again from its entry.
func dev_restart() -> void:
	if module and not module.is_finished():
		_pending_enter = module.context.memory_id
		module.finish(MemoryResult.Outcome.ABANDONED, {"stress_delta": 0.0})


func dev_phases() -> PackedStringArray:
	return module.dev_phases() if module and not module.is_finished() else PackedStringArray()


func dev_phase(phase: String) -> void:
	if module and not module.is_finished():
		module.dev_trigger(phase)


## Overrides the origin a memory reveals ("" = its definition's).
func dev_set_origin(id: int, origin: String) -> void:
	if origin == "":
		state.origin_override.erase(id)
	else:
		state.origin_override[id] = origin
	state.changed.emit()


## Shows the origin reveal as a test, wherever Claire is; nothing is recorded.
func dev_test_reveal(origin: String, medium: String) -> void:
	if _busy:
		return
	_busy = true
	_freeze(true)
	var samples := {
		"manuscript": ["Chapter Eleven", "She counted the steps to the door and got a different number every time. Nobody else seemed to notice the hallway growing."],
		"photograph": ["Somewhere, once", "Written on the back, in pencil: don't lose this one."],
		"recording": ["Tape 3 - side B", "Is it running? ... Okay.\nI want to say it out loud, so I remember it right.\n(a long pause; the tape hisses)"],
		"text": ["", "The memory settles. It was never anyone else's."],
	}
	var smp: Array = samples.get(medium, samples["text"])
	var d := {"origin": origin, "ask": true, "medium": medium, "title": smp[0], "text": smp[1]}
	if medium == "photograph":
		var img := get_viewport().get_texture().get_image()
		if img and not img.is_empty():
			d["snapshot"] = ImageTexture.create_from_image(img)
	var answer := await OriginReveal.present(self, d)
	notes.note("Test reveal: %s, answered '%s' (nothing recorded)." % [origin, answer], 4.0)
	_freeze(false)
	_busy = false


func dev_unlock(id: int) -> void:
	state.grant(id)
	state.mark_unlocked(id)
	if hallway:
		hallway.refresh()


func dev_force(id: int, outcome: MemoryResult.Outcome) -> void:
	if module:
		module.force_outcome(outcome)
		return
	var r := MemoryResult.new()
	r.memory_id = id
	r.outcome = outcome
	r.visit = state.make_context(id).visit
	for m in state.apply_result(r):
		notes.note(m)


func dev_set_elevation(index: int, fall := false) -> void:
	if module:
		module.finish(MemoryResult.Outcome.ABANDONED, {"elevation_change": index - state.elevation})
		return
	if _busy or index == state.elevation:
		return
	_busy = true
	_freeze(true)
	await loader.fade_out(0.35)
	await _unload_environment()
	state.change_elevation(index)
	_build_hallway()
	_place(hallway.arrival_transform())
	await _settle()
	if fall:
		_landing()
	await loader.fade_in(0.5)


func dev_set_stress(v: float) -> void:
	state.set_stress(v)


func dev_give_item(item: String) -> void:
	state.give_item(item.strip_edges().to_lower().replace(" ", "_"))


func is_busy() -> bool:
	return _busy


func current_place() -> String:
	if module:
		return "Inside memory #%d (%s)" % [module.context.memory_id, module.context.definition.internal_name]
	return "Hallway, elevation %d" % state.elevation
