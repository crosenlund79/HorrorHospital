class_name MemoryGameState
extends RefCounted
## The central gameplay state of the Hall of Memories (R001), kept by the hub for the whole
## game (it survives every hallway/memory swap): current elevation, door assignments,
## access, outcomes, recovered information, items, stress and discovered clues. Memories
## never touch it; the hub feeds it their [MemoryResult]s through [method apply_result].
## Deliberately simple: no inventory system, progression tree or sanity simulation.

signal changed

enum Reshuffle { UNCHANGED, SHUFFLE_UNRESOLVED, SHUFFLE_ALL }

## Stress added by a failed memory / removed by a passed one when the result says nothing.
const FAIL_STRESS := 0.25
const PASS_STRESS := -0.05
const MAX_STRESS := 1.0

var registry: MemoryRegistry
var elevations: Array[ElevationDefinition] = []

var elevation := 1
## elevation -> PackedInt32Array of memory ids per door slot.
var assignments: Dictionary = {}
var visited_elevations: Dictionary = {}
## Memory ids whose access has been granted by another memory's result (or a cheat).
var granted: Dictionary = {}
## Memory ids whose door has clicked open (accessible and knocked on).
var unlocked: Dictionary = {}
## Memory id -> last outcome name; [member passed] keeps ids ever passed.
var outcomes: Dictionary = {}
var passed: Dictionary = {}
var items: PackedStringArray = PackedStringArray()
var recovered: PackedStringArray = PackedStringArray()
var clues: PackedStringArray = PackedStringArray()
var stress := 0.0
var reshuffle: Reshuffle = Reshuffle.UNCHANGED
var lost := false
## R002: memory id -> {"origin": "personal"/"fictional", "answer": "yes"/"no"/"unsure"/""},
## recorded when a passed memory's origin was revealed. Separate from [member outcomes].
var origins: Dictionary = {}
## Developer override of a memory's origin (id -> "personal"/"fictional").
var origin_override: Dictionary = {}
## Processed visit tokens: a result is applied at most once.
var _processed: Dictionary = {}
var _next_visit := 1
var history: Array[String] = []
var rng := RandomNumberGenerator.new()


func _init(p_registry: MemoryRegistry, p_elevations: Array[ElevationDefinition]) -> void:
	registry = p_registry
	elevations = p_elevations
	rng.randomize()
	for e in elevations:
		assignments[e.index] = _valid_ids(e.door_memories)
	visited_elevations[elevation] = true


func _valid_ids(ids: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in ids:
		if registry.has(id):
			out.append(id)
		else:
			push_warning("MemoryGameState: elevation lists unregistered memory #%d" % id)
	return out


# ---------------------------------------------------------------- queries

func elevation_def(index := -1) -> ElevationDefinition:
	var i := elevation if index < 0 else index
	for e in elevations:
		if e.index == i:
			return e
	return null


func lowest_elevation() -> int:
	return elevations[0].index if not elevations.is_empty() else 1


func top_elevation() -> int:
	return elevations[-1].index if not elevations.is_empty() else 1


func doors(index := -1) -> PackedInt32Array:
	return assignments.get(elevation if index < 0 else index, PackedInt32Array())


## Whether the memory's door can be opened now (requirements met, not yet resolved).
## A passed ordinary memory is resolved and stays shut; the Wrong Turn room never is.
func can_access(id: int) -> bool:
	var def := registry.get_definition(id)
	if def == null:
		return false
	if passed.has(id) and not def.is_wrong_turn():
		return false
	if granted.has(id) or unlocked.has(id):
		return true
	return requirements_met(def)


func requirements_met(def: MemoryDefinition) -> bool:
	if def.requires_grant and not granted.has(def.id):
		return false
	for it in def.requires_items:
		if not items.has(it):
			return false
	for m in def.requires_passed:
		if not passed.has(m):
			return false
	for r in def.requires_recovered:
		if not recovered.has(r):
			return false
	return true


func is_unlocked(id: int) -> bool:
	return unlocked.has(id) and can_access(id)


func access_status(id: int) -> String:
	if passed.has(id) and not registry.get_definition(id).is_wrong_turn():
		return "resolved (closed)"
	if is_unlocked(id):
		return "unlocked"
	return "accessible (knock)" if can_access(id) else "denied"


func completion_status(id: int) -> String:
	return String(outcomes.get(id, "not visited"))


func wrong_turn_id(index := -1) -> int:
	for id in doors(index):
		var def := registry.get_definition(id)
		if def and def.is_wrong_turn():
			return id
	return 0


# ---------------------------------------------------------------- changes

## A fresh context for a visit to [param id] (with a new visit token).
func make_context(id: int, cheat := false) -> MemoryContext:
	var def := registry.get_definition(id)
	var c := MemoryContext.new()
	c.memory_id = id
	c.definition = def
	c.elevation = elevation
	c.is_lowest_elevation = elevation <= lowest_elevation()
	c.is_top_elevation = elevation >= top_elevation()
	var e := elevation_def()
	c.ascent = e.ascent if e else "staircase"
	c.items = items.duplicate()
	c.recovered = recovered.duplicate()
	c.stress = stress
	c.previous_outcome = String(outcomes.get(id, ""))
	c.cheat_mode = cheat
	c.settings = def.settings.duplicate(true) if def else {}
	c.origin = origin_of(id)
	c.visit = _next_visit
	_next_visit += 1
	return c


func mark_unlocked(id: int) -> void:
	unlocked[id] = true
	changed.emit()


func grant(id: int) -> void:
	granted[id] = true
	changed.emit()


func give_item(item: String) -> void:
	if item != "" and not items.has(item):
		items.append(item)
		changed.emit()


func set_stress(v: float) -> void:
	stress = clampf(v, 0.0, MAX_STRESS)
	lost = stress >= MAX_STRESS
	changed.emit()


## Applies a memory's result once. Returns short messages for the player (empty when the
## result was already processed or is invalid).
func apply_result(r: MemoryResult) -> PackedStringArray:
	var msgs := PackedStringArray()
	if r == null or r.visit < 0 or _processed.has(r.visit):
		return msgs
	_processed[r.visit] = true
	var def := registry.get_definition(r.memory_id)
	if def == null:
		return msgs
	history.append(r.describe())
	var o := MemoryResult.outcome_name(r.outcome)
	outcomes[r.memory_id] = o
	if r.outcome == MemoryResult.Outcome.PASS:
		passed[r.memory_id] = true
		if r.origin != "":
			origins[r.memory_id] = {"origin": r.origin, "answer": r.recognition}
	for it in r.items:
		if not items.has(it):
			items.append(it)
			msgs.append("You are holding something: %s." % item_label(it))
	for id in r.grant_access:
		if not granted.has(id):
			granted[id] = true
			if registry.has(id):
				msgs.append("Somewhere on this floor, a lock gives way.")
	for k in r.recovered:
		if not recovered.has(k):
			recovered.append(k)
			msgs.append("A fragment comes back to you.")
	for c in r.clues:
		var clue := c
		if c == "wrong_turn":
			var wt := wrong_turn_id()
			if wt == 0:
				continue
			clue = "wrong_turn:%d:%d" % [elevation, wt]
			if not clues.has(clue):
				msgs.append("Something about #%d is wrong. Don't trust that door." % wt)
		if not clues.has(clue):
			clues.append(clue)
	var delta := r.stress_delta
	if is_nan(delta):
		delta = FAIL_STRESS if r.outcome == MemoryResult.Outcome.FAIL else (PASS_STRESS if r.outcome == MemoryResult.Outcome.PASS else 0.0)
	set_stress(stress + delta)
	if delta >= 0.1:
		msgs.append("Your head is pounding.")
	if r.elevation_change != 0:
		change_elevation(elevation + r.elevation_change)
	changed.emit()
	return msgs


## Moves to elevation [param to] (clamped). Revisiting an elevation applies [member reshuffle].
func change_elevation(to: int) -> void:
	var t := clampi(to, lowest_elevation(), top_elevation())
	if t == elevation:
		return
	elevation = t
	if visited_elevations.has(t):
		shuffle_doors(t, reshuffle)
	visited_elevations[t] = true
	changed.emit()


func shuffle_doors(index: int, policy: Reshuffle) -> void:
	if policy == Reshuffle.UNCHANGED or not assignments.has(index):
		return
	var ids: PackedInt32Array = assignments[index]
	var slots: Array[int] = []
	for i in ids.size():
		if policy == Reshuffle.SHUFFLE_ALL or not passed.has(ids[i]):
			slots.append(i)
	var moving: Array = slots.map(func(i): return ids[i])
	# Fisher-Yates with our own rng
	for i in range(moving.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = moving[i]
		moving[i] = moving[j]
		moving[j] = tmp
	for k in slots.size():
		ids[slots[k]] = moving[k]
	assignments[index] = ids


## The origin a visit to [param id] reveals ("" for none): the developer override, else
## the definition's.
func origin_of(id: int) -> String:
	if origin_override.has(id):
		return String(origin_override[id])
	var def := registry.get_definition(id)
	return def.origin_name() if def else ""


## The origin revealed to Claire so far ("" while unknown).
func revealed_origin(id: int) -> String:
	return String(origins.get(id, {}).get("origin", ""))


## Whether Claire's answer matched the revealed origin (null when unanswered or unknown).
func recognised(id: int) -> Variant:
	var o: Dictionary = origins.get(id, {})
	var a := String(o.get("answer", ""))
	if a == "" or a == "unsure":
		return null
	return (a == "yes") == (String(o.get("origin", "")) == "personal")


static func item_label(item: String) -> String:
	return item.replace("_", " ").capitalize()


func dump() -> String:
	var lines: PackedStringArray = []
	lines.append("Elevation %d of %d-%d   Stress %.0f%%   Reshuffle: %s" % [elevation, lowest_elevation(),
		top_elevation(), stress * 100.0, ["unchanged", "shuffle unresolved", "shuffle all"][reshuffle]])
	for e in elevations:
		var row: PackedStringArray = []
		for id in doors(e.index):
			row.append("#%d" % id)
		lines.append("  Elevation %d doors: %s" % [e.index, ", ".join(row)])
	var outs: PackedStringArray = []
	for id in outcomes:
		outs.append("#%d %s" % [id, outcomes[id]])
	lines.append("Outcomes: " + (", ".join(outs) if not outs.is_empty() else "-"))
	lines.append("Granted: " + (", ".join(granted.keys().map(func(i): return "#%d" % i)) if not granted.is_empty() else "-"))
	lines.append("Unlocked: " + (", ".join(unlocked.keys().map(func(i): return "#%d" % i)) if not unlocked.is_empty() else "-"))
	lines.append("Items: " + (", ".join(items) if not items.is_empty() else "-"))
	lines.append("Recovered: " + (", ".join(recovered) if not recovered.is_empty() else "-"))
	lines.append("Clues: " + (", ".join(clues) if not clues.is_empty() else "-"))
	var ors: PackedStringArray = []
	for id in origins:
		ors.append("#%d %s (answered %s)" % [id, origins[id]["origin"], origins[id]["answer"] if origins[id]["answer"] != "" else "-"])
	lines.append("Origins revealed: " + (", ".join(ors) if not ors.is_empty() else "-"))
	if not origin_override.is_empty():
		lines.append("Origin overrides: " + ", ".join(origin_override.keys().map(func(i): return "#%d %s" % [i, origin_override[i]])))
	lines.append("Results:")
	for h in history.slice(maxi(0, history.size() - 8)):
		lines.append("  " + h)
	return "\n".join(lines)
