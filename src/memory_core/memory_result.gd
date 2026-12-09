class_name MemoryResult
extends RefCounted
## What a memory hands back to the core game when Claire leaves it (R001). Only
## [member memory_id] and [member outcome] are required; everything else is optional and
## processed by [MemoryGameState.apply_result]. A result carries the [member visit] token of
## the visit that produced it, so it can never be applied twice.

enum Outcome { PASS, FAIL, ABANDONED }

var memory_id := 0
var outcome: Outcome = Outcome.ABANDONED
## Items Claire takes with her (identifiers, e.g. "brass_key").
var items: PackedStringArray = PackedStringArray()
## Memory IDs this memory grants access to.
var grant_access: PackedInt32Array = PackedInt32Array()
## Recovered information or core memory identifiers.
var recovered: PackedStringArray = PackedStringArray()
## Clues. The token "wrong_turn" reveals the Wrong Turn room of the current elevation;
## any other string is stored as it is.
var clues: PackedStringArray = PackedStringArray()
## Stress change in the 0..1 scale (NAN = the core's default for the outcome).
var stress_delta := NAN
## Elevation change: +1 ascend (Goal room), -1 fall back (Wrong Turn room), 0 stay.
var elevation_change := 0
## Claire's answer to "Does this memory belong to me?": "yes", "no", "unsure", or ""
## when she was not asked. Separate from [member outcome]: passing a memory says nothing
## about recognising it.
var recognition := ""
## The memory's actual origin as revealed on completion: "personal", "fictional" or "".
var origin := ""
## Visit token from the [MemoryContext] (set by [MemoryModule.finish]).
var visit := -1


static func outcome_name(o: int) -> String:
	return ["pass", "fail", "abandoned"][clampi(o, 0, 2)]


func describe() -> String:
	var s := "#%d %s" % [memory_id, outcome_name(outcome)]
	if not items.is_empty():
		s += ", items " + ", ".join(items)
	if not grant_access.is_empty():
		s += ", grants " + ", ".join(Array(grant_access).map(func(i): return "#%d" % i))
	if not recovered.is_empty():
		s += ", recovered " + ", ".join(recovered)
	if not clues.is_empty():
		s += ", clues " + ", ".join(clues)
	if not is_nan(stress_delta):
		s += ", stress %+.0f%%" % (stress_delta * 100.0)
	if elevation_change != 0:
		s += ", elevation %+d" % elevation_change
	if origin != "":
		s += ", origin %s (answered %s)" % [origin, recognition if recognition != "" else "-"]
	return s
