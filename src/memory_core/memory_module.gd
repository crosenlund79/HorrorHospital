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
	completed.emit.call_deferred(r)


func pass_memory(fields := {}) -> void:
	finish(MemoryResult.Outcome.PASS, fields)


func fail_memory(fields := {}) -> void:
	finish(MemoryResult.Outcome.FAIL, fields)


func abandon() -> void:
	finish(MemoryResult.Outcome.ABANDONED)


func is_finished() -> bool:
	return _finished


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
	SpatialEmitter.release_all_steam(self)


# ---------------------------------------------------------------- helpers for memories

## A looping positional sound that is stopped by [method cleanup].
func loop_sound(sound: String, where: Variant, opts := {}) -> SpatialEmitter:
	var ad := AudioDirector.of(get_tree())
	var e := ad.loop_at(sound, where, opts) if ad else null
	if e:
		_loops.append(e)
	return e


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
