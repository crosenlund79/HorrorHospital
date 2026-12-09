class_name MemoryDefinition
extends Resource
## Lightweight metadata of one memory (R001). Read by the hallway, the progression state,
## Cheat Mode and the developer tools WITHOUT loading the memory's scene. One `.tres` per
## memory, anywhere under `res://src/memories/` (see docs/MEMORY_MODULES.md).
##
## The numerical [member id] belongs to the memory, never to a door: the hallway assigns
## memories to doors, and the signs show whichever memory a door currently leads to.

enum RoomType { ORDINARY, GOAL, WRONG_TURN }
## Where a memory really comes from (R002). Provisional and configurable: nothing here
## establishes Claire's history. UNKNOWN = never revealed (Goal and Wrong Turn rooms).
enum Origin { UNKNOWN, PERSONAL, FICTIONAL }

## Numerical memory ID shown on the door's upper sign (#4711).
@export var id := 0
## Internal name (developers and Cheat Mode only; never shown in normal play).
@export var internal_name := ""
@export var room_type: RoomType = RoomType.ORDINARY
## Memory elevation this memory belongs to (1 = lowest).
@export var elevation := 1
## Short description of the puzzle or experience (Cheat Mode / developer tools).
@export_multiline var description := ""
## Human-readable list of what the memory may give (Cheat Mode / developer tools).
@export var potential_rewards := ""
## The playable scene (a [MemoryModule]); loaded only when Claire knocks or enters.
@export_file("*.tscn") var scene_path := ""

@export_group("Access requirements")
## Another memory's result must grant access to this one first.
@export var requires_grant := false
## Items Claire must carry.
@export var requires_items: PackedStringArray = PackedStringArray()
## Memories that must have been passed.
@export var requires_passed: PackedInt32Array = PackedInt32Array()
## Recovered information / core memory identifiers needed.
@export var requires_recovered: PackedStringArray = PackedStringArray()

@export_group("Origin (R002)")
## The memory's actual origin, revealed when Claire completes it.
@export var origin: Origin = Origin.UNKNOWN
## Ask "Does this memory belong to me?" before the reveal.
@export var ask_recognition := true
## How the origin is revealed: "manuscript", "photograph", "recording" or "text".
@export_enum("manuscript", "photograph", "recording", "text") var reveal_medium := "manuscript"
## The object's heading (a manuscript's title line, a photograph's caption, a tape's label).
@export var reveal_title := ""
## The object's text (a typed passage, a pencilled note on the back, a transcript).
@export_multiline var reveal_text := ""

@export_group("Module settings")
## Free-form settings for the module (read through [member MemoryContext.settings]), so
## one scene can serve several memories (e.g. the shared Goal and Wrong Turn rooms).
@export var settings: Dictionary = {}


static func origin_to_name(o: int) -> String:
	return ["", "personal", "fictional"][clampi(o, 0, 2)]


func origin_name() -> String:
	return origin_to_name(origin)


func type_name() -> String:
	return ["Ordinary", "Goal room", "Wrong Turn room"][room_type]


func is_goal() -> bool:
	return room_type == RoomType.GOAL


func is_wrong_turn() -> bool:
	return room_type == RoomType.WRONG_TURN


func has_requirements() -> bool:
	return requires_grant or not requires_items.is_empty() or not requires_passed.is_empty() \
		or not requires_recovered.is_empty()


## The access requirements in words (Cheat Mode, developer tools).
func requirements_text() -> String:
	var parts: PackedStringArray = []
	if requires_grant:
		parts.append("access granted by another memory")
	for it in requires_items:
		parts.append("item '%s'" % it)
	for m in requires_passed:
		parts.append("#%d passed" % m)
	for r in requires_recovered:
		parts.append("recovered '%s'" % r)
	return "none (open)" if parts.is_empty() else ", ".join(parts)
