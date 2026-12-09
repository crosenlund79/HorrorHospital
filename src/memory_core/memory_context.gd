class_name MemoryContext
extends RefCounted
## What the core game tells a memory when Claire enters it (R001). Read-only by
## convention: everything here is a copy, so a memory cannot change the core's state
## through it. A memory answers only with a [MemoryResult].

var memory_id := 0
var definition: MemoryDefinition
## Current memory elevation (1 = lowest) and whether it is the lowest.
var elevation := 1
var is_lowest_elevation := true
var is_top_elevation := false
## How the Goal room of this elevation ascends: "staircase", "ladder", "elevator", "rope".
var ascent := "staircase"
## Copies of Claire's items and recovered information.
var items: PackedStringArray = PackedStringArray()
var recovered: PackedStringArray = PackedStringArray()
## Stress 0..1.
var stress := 0.0
## The outcome of the previous visit ("" = first visit, else "pass"/"fail"/"abandoned").
var previous_outcome := ""
## Cheat Mode is on (a memory may show extra hints; it must not change gameplay).
var cheat_mode := false
## The definition's free-form settings.
var settings: Dictionary = {}
## The origin revealed when the memory is passed: "personal", "fictional" or "" (none).
## Normally the definition's; the developer tools may override it.
var origin := ""
## Visit token (identifies this visit; stamped on the result).
var visit := -1


func has_item(item: String) -> bool:
	return items.has(item)


func has_recovered(key: String) -> bool:
	return recovered.has(key)


func setting(key: String, fallback: Variant = null) -> Variant:
	return settings.get(key, fallback)
