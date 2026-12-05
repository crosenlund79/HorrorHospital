class_name Encounter
extends Node3D
## A scripted event: started by any child [EventTrigger], runs [method run] (a coroutine
## built from [EventContext] steps) once or repeatedly.
##
## Subclasses override [method run]. While running, further triggers are ignored. With
## [member once] the encounter disables its triggers after the first run (once per session:
## nothing is saved). [member cooldown] spaces repeat runs.

signal started
signal finished

const GROUP := &"encounters"

@export var once := true
@export var cooldown := 0.0
## Starts only when every child trigger has fired at least once (otherwise any one does).
@export var require_all := false

var running := false
var runs := 0
var ctx: EventContext
var _last_end_ms := -1000000
var _seen: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	ctx = EventContext.new(self)
	for c in get_children():
		if c is EventTrigger:
			(c as EventTrigger).fired.connect(_on_fired)


func triggers() -> Array:
	return get_children().filter(func(c): return c is EventTrigger)


func _on_fired(t: EventTrigger) -> void:
	_seen[t] = true
	if require_all and _seen.size() < triggers().size():
		return
	start()


## Starts the encounter now (also callable from other events). Returns false when it
## cannot run (already running, spent or cooling down).
func start() -> bool:
	if running or (once and runs > 0):
		return false
	if Time.get_ticks_msec() - _last_end_ms < int(cooldown * 1000.0):
		return false
	running = true
	runs += 1
	_seen.clear()
	if once:
		for t in triggers():
			(t as EventTrigger).enabled = false
	started.emit()
	_go()
	return true


func _go() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.encounter_state(true)
	await run()
	if ad and is_instance_valid(ad):
		ad.encounter_state(false)
	running = false
	_last_end_ms = Time.get_ticks_msec()
	finished.emit()


## Override: the encounter's sequence. Use [code]await ctx.wait(1.0)[/code] etc.
func run() -> void:
	pass
