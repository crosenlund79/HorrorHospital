class_name MemoryDoor
extends Door
## A door of the Hall of Memories (R001). Locked at first: E knocks. The room behind may
## answer through spatial sound; if access is granted the lock clicks (accessibility,
## never safety) and the door can then be opened onto a shimmering portal. Walking into
## the portal takes Claire into the memory. The hub decides access ([MemoryGame]); this
## door only asks ([signal knocked]) and presents the answer ([method answer_knock]).

signal knocked(door: MemoryDoor)
signal portal_entered(door: MemoryDoor)

var memory_id := 0
var portal: MemoryPortal
## Set by the hallway: returns the cheat lines for the prompt ("" when Cheat Mode is off).
var cheat_info := Callable()
var busy := false


func _ready() -> void:
	locked = true
	super._ready()
	state_changed.connect(_on_state_changed)


func interaction_prompt() -> String:
	if busy:
		return ""
	var base := "Knock" if locked else super.interaction_prompt()
	var extra: String = cheat_info.call(memory_id) if cheat_info.is_valid() else ""
	return base if extra == "" else base + "\n" + extra


func interact(by: Node) -> void:
	if busy:
		return
	if locked:
		busy = true
		knocked.emit(self)
		return
	super.interact(by)


## The hub's answer after the knock and the room's response: [param unlock] clicks the lock.
func answer_knock(unlock: bool) -> void:
	busy = false
	if unlock:
		locked = false


## Unlocked but closed (after returning from a memory, or by a cheat).
func set_unlocked(on: bool) -> void:
	locked = not on


func _on_state_changed(open: bool) -> void:
	if portal == null:
		return
	if open:
		portal.start_hum()


func _process(_delta: float) -> void:
	if portal:
		# the portal brightens as the door swings open (it is behind the leaf when closed)
		portal.set_intensity(clampf(angle_deg / 60.0, 0.0, 1.0))
		portal.active = angle_deg > 45.0
