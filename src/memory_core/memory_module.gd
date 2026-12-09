class_name MemoryModule
extends Node3D
## Base of every playable memory scene (R001). See docs/MEMORY_MODULES.md.
##
## The core game instantiates the scene only when Claire walks through the door's portal,
## adds it to the world (the hallway is gone by then), calls [method begin] with a
## [MemoryContext], places Claire at [method entry_transform] and waits for
## [signal completed]. Then it frees the scene and processes the [MemoryResult].
##
## A memory owns its environment, puzzle, encounters and local state. It must not touch
## the hallway, inventory, stress, progression or other memories: it only reads its
## context and reports a result through [method finish] (or [method pass_memory],
## [method fail_memory], [method abandon]). Claire is never killed inside a memory.
##
## Entry: a child Marker3D named "Entry" (its -Z is the way Claire faces), or override
## [method entry_transform].

signal completed(result: MemoryResult)

var context: MemoryContext
var _finished := false
var _loops: Array[SpatialEmitter] = []
var _holding := false
var _layers: Array[AudioStreamPlayer] = []


## Called once by the core, after the scene is in the tree and before Claire is placed.
func begin(ctx: MemoryContext) -> void:
	context = ctx
	_on_begin()


## Override: set the memory up from [member context].
func _on_begin() -> void:
	pass


## Where Claire starts (global). Default: the "Entry" marker, else the origin.
func entry_transform() -> Transform3D:
	var m := get_node_or_null("Entry") as Node3D
	return m.global_transform if m else global_transform


## Ends the visit with [param outcome] and optional result fields:
## items, grant_access, recovered, clues (Arrays), stress_delta (float), elevation_change (int).
## Only the first call counts.
func finish(outcome: MemoryResult.Outcome, fields := {}) -> void:
	if _finished:
		return
	_finished = true
	var r := MemoryResult.new()
	r.memory_id = context.memory_id if context else 0
	r.visit = context.visit if context else -1
	r.outcome = outcome
	r.items = PackedStringArray(fields.get("items", []))
	r.grant_access = PackedInt32Array(fields.get("grant_access", []))
	r.recovered = PackedStringArray(fields.get("recovered", []))
	r.clues = PackedStringArray(fields.get("clues", []))
	r.stress_delta = float(fields.get("stress_delta", NAN))
	r.elevation_change = int(fields.get("elevation_change", 0))
	r.recognition = String(fields.get("recognition", ""))
	r.origin = String(fields.get("origin", ""))
	if outcome == MemoryResult.Outcome.PASS and r.origin == "" and context and context.origin != "" \
			and not fields.get("skip_reveal", false):
		# R002: the reveal (recognition question, then the origin) before Claire leaves
		var shown: Dictionary = await _present_origin()
		r.recognition = String(shown.get("recognition", ""))
		r.origin = String(shown.get("origin", context.origin))
	if is_inside_tree():
		completed.emit.call_deferred(r)


func pass_memory(fields := {}) -> void:
	finish(MemoryResult.Outcome.PASS, fields)


func fail_memory(fields := {}) -> void:
	finish(MemoryResult.Outcome.FAIL, fields)


func abandon() -> void:
	finish(MemoryResult.Outcome.ABANDONED)


func is_finished() -> bool:
	return _finished


## R002: the origin reveal for a pass - the recognition question (if the definition or the
## "ask_recognition" setting asks it), then the definition's object (manuscript, photograph,
## recording or text) and the origin. Override to present it through something in the
## memory itself first; return {"recognition": answer, "origin": origin}.
func _present_origin() -> Dictionary:
	var def := context.definition
	hold_player(true)
	var d := {
		"origin": context.origin,
		"ask": bool(context.setting("ask_recognition", def.ask_recognition if def else true)),
		"medium": String(context.setting("reveal_medium", def.reveal_medium if def else "text")),
		"title": String(context.setting("reveal_title", def.reveal_title if def else "")),
		"text": String(context.setting("reveal_text", def.reveal_text if def else "")),
	}
	if d["medium"] == "photograph" and OriginReveal.auto_answer == "":
		var img := get_viewport().get_texture().get_image() if get_viewport() else null
		if img and not img.is_empty():
			d["snapshot"] = ImageTexture.create_from_image(img)
	var answer := await OriginReveal.present(self, d)
	return {"recognition": answer, "origin": context.origin}


## Takes Claire's controls (movement and look) for a scripted moment, or gives them back.
## Anything still held is given back by [method cleanup].
func hold_player(on: bool) -> void:
	var p := player()
	if p == null:
		return
	p.movement_enabled = not on
	p.look_enabled = not on
	if on:
		p.velocity = Vector3.ZERO
	_holding = on


## Developer tools (Cheat Mode): the memory's major encounter phases, in order. Override.
func dev_phases() -> PackedStringArray:
	return PackedStringArray()


## Developer tools: jump to phase [param phase] (one of [method dev_phases]). Override.
func dev_trigger(_phase: String) -> void:
	pass


## Developer tools: end the visit with a forced outcome. Override to attach the
## memory's own rewards to a forced pass.
func force_outcome(outcome: MemoryResult.Outcome) -> void:
	finish(outcome)


## Called by the core just before the scene is freed: stop loops and release Steam Audio
## sources. Override to add more (call super).
func cleanup() -> void:
	var ad := AudioDirector.of(get_tree())
	for e in _loops:
		if is_instance_valid(e):
			if ad:
				ad.release(e, 0.2)
			else:
				e.queue_free()
	_loops.clear()
	for p in _layers:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_layers.clear()
	if ad:
		ad.set_perception_filter(0.0)
	SpatialEmitter.release_all_steam(self)
	var p := player()
	if p:
		# whatever a memory did to Claire's view or body is undone on the way out
		p.roll_offset = 0.0
		p.look_offset = Vector2.ZERO
		p.speed_scale = 1.0
		p.look_scale = 1.0
		p.sway_amount = 0.0
		p.set_physics_process(true)
		p.release_look(0.01)
		_holding = false   # (the core gives the controls back once the hallway is in place)


# ---------------------------------------------------------------- helpers for memories

## A looping positional sound that is stopped by [method cleanup].
func loop_sound(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	var ad := AudioDirector.of(get_tree())
	var e := ad.loop_at(sound, where, opts) if ad else null
	if e:
		_loops.append(e)
	return e


## R002: a looping non-positional layer (inside the head: heartbeat, wind all around,
## underwater) on the ambience bus, stopped by [method cleanup]. Fade it with its volume_db.
func loop_2d(sound: String, gain_db := 0.0, fade_in := 0.0) -> AudioStreamPlayer:
	var res := AudioDirector.resolve(sound)
	if res == "":
		return null
	var set := AssetResolver.shared().get_audio_set(res)
	if set.is_empty():
		return null
	var stream: AudioStream = (set[randi() % set.size()] as AudioStream).duplicate()
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	var p := AudioStreamPlayer.new()
	p.name = "Layer2D_" + sound
	p.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	p.stream = stream
	var target: float = AudioDirector.level(res)[0] + gain_db + AssetResolver.norm_db(stream)
	p.volume_db = -60.0 if fade_in > 0.0 else target
	add_child(p)
	p.play()
	if fade_in > 0.0:
		p.create_tween().tween_property(p, "volume_db", target, fade_in)
	p.set_meta("target_db", target)
	_layers.append(p)
	return p


## Fades a [method loop_2d] layer to [param gain_db] relative to its own level (-60 = off).
func fade_2d(p: AudioStreamPlayer, gain_db: float, seconds := 1.0) -> void:
	if p == null or not is_instance_valid(p):
		return
	var to: float = float(p.get_meta("target_db", 0.0)) + gain_db if gain_db > -59.0 else -60.0
	p.create_tween().tween_property(p, "volume_db", to, maxf(seconds, 0.01))


func play_sound(sound: String, where: Variant, opts := {}) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound, where, opts)


## A short thought shown as a subtitle (no recording).
func thought(text: String, seconds := 3.5) -> void:
	var mono := Monologue.of(get_tree())
	if mono and mono.subtitles:
		mono.subtitles.show_line(text, seconds)


func player() -> FirstPersonPlayer:
	return get_tree().get_first_node_in_group(&"player") as FirstPersonPlayer
