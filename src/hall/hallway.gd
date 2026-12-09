class_name Hallway
extends Node3D
## The Hall of Memories (R001): one reusable hallway scene that represents any memory
## elevation. It holds doorways and their metadata only - never memory interiors. Built in
## code from an [ElevationDefinition] and the [MemoryGameState] (door assignments,
## access), in the hospital's own materials: a long institutional corridor, memory doors
## on both walls, two signs above each (the memory ID; the lower one left blank for a
## later design), the wall-mounted map ([HallMap]) and the door Claire arrives through.
##
## World coordinates match the ward's round the bathroom door, so the opening's cabin
## bathroom ([CabinBathroom]) can stand behind the arrival door exactly as it did in the
## hospital (it looks for Doors/Bath).

signal knocked(door: MemoryDoor)
signal portal_entered(memory_id: int)
signal map_examined

const Z_N := -1.1                 # inner face of the north wall
const Z_S := 1.1                  # inner face of the south wall
const WALL_T := 0.16
const HEIGHT := 2.9
const X_EAST := 3.3
const DOOR_W := 1.1
const DOOR_HEAD := 2.15
const ALCOVE_D := 1.3
## The arrival door (the ward's bathroom door opening) and where Claire stands outside it.
const ENTRY := Vector2(0.6, 1.5)
const ARRIVAL := Vector3(1.06, 0.0, 0.14)
const MAP_X := 1.05

var state: MemoryGameState
var elevation_def: ElevationDefinition
var with_bathroom := false
var doors: Dictionary = {}       # memory id -> MemoryDoor
var entry_door: Door
var map: HallMap
var x_west := -8.0
var _slots: Array[Dictionary] = []
var _signs: Dictionary = {}      # memory id -> Label3D


## Builds the hallway for the state's current elevation (call before adding to the tree
## or right after; geometry is created in [method _ready]).
func setup(p_state: MemoryGameState, p_bathroom: bool) -> void:
	state = p_state
	elevation_def = state.elevation_def()
	with_bathroom = p_bathroom


func _ready() -> void:
	name = "Hallway"
	var ids := state.doors()
	_layout(ids.size())
	var light: Color = elevation_def.light_color if elevation_def else Color(0.86, 0.9, 1.0)
	MemoryKit.environment(self, light.lerp(Color(0.34, 0.4, 0.52), 0.6), 0.16, 0.012)
	_shell()
	_back_room()
	_lights(light, elevation_def.light_energy if elevation_def else 1.0)
	_furnish()
	var door_root := Node3D.new()
	door_root.name = "Doors"
	add_child(door_root)
	_entry_door(door_root)
	for i in _slots.size():
		if i < ids.size():
			_memory_door(door_root, _slots[i], ids[i])
	_map()
	var sound := Node3D.new()
	sound.name = "Soundscape"
	add_child(sound)
	refresh()


# ---------------------------------------------------------------- layout

## Door slots: north and south walls alternate, from the map westwards.
func _layout(count: int) -> void:
	_slots.clear()
	for i in count:
		var north := i % 2 == 0
		var x0 := -1.2 - float(i / 2) * 2.7 - (0.0 if north else 1.35)
		_slots.append({"north": north, "x0": x0 - DOOR_W, "x1": x0})
	var lo := -2.0
	for s in _slots:
		lo = minf(lo, s["x0"])
	x_west = lo - 1.5


func _shell() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	var len_ := X_EAST - x_west
	var cx := (X_EAST + x_west) * 0.5
	MemoryKit.box(shell, Vector3(cx, -0.1, 0), Vector3(len_ + WALL_T * 2, 0.2, Z_S - Z_N + WALL_T * 2), "floor_terrazzo")
	MemoryKit.box(shell, Vector3(cx, HEIGHT + 0.1, 0), Vector3(len_ + WALL_T * 2, 0.2, Z_S - Z_N + WALL_T * 2), "ceiling_plaster")
	var n_ops: Array = []
	var s_ops: Array = [{"from": ENTRY.x, "to": ENTRY.y, "head": DOOR_HEAD}]
	for s in _slots:
		(n_ops if s["north"] else s_ops).append({"from": s["x0"], "to": s["x1"], "head": DOOR_HEAD})
	MemoryKit.wall_strip(shell, true, Z_N - WALL_T * 0.5, x_west - WALL_T, X_EAST + WALL_T, 0.0, HEIGHT, n_ops, "wall_paint")
	MemoryKit.wall_strip(shell, true, Z_S + WALL_T * 0.5, x_west - WALL_T, X_EAST + WALL_T, 0.0, HEIGHT, s_ops, "wall_paint")
	MemoryKit.box(shell, Vector3(x_west - WALL_T * 0.5, HEIGHT * 0.5, 0), Vector3(WALL_T, HEIGHT, Z_S - Z_N), "wall_paint")
	MemoryKit.box(shell, Vector3(X_EAST + WALL_T * 0.5, HEIGHT * 0.5, 0), Vector3(WALL_T, HEIGHT, Z_S - Z_N), "wall_paint")
	# skirting and a dado rail, the corridor's long lines
	for z in [Z_N + 0.01, Z_S - 0.01]:
		MemoryKit.box(shell, Vector3(cx, 0.07, z), Vector3(len_, 0.14, 0.02), "skirting_paint", false)
		MemoryKit.box(shell, Vector3(cx, 1.22, z), Vector3(len_, 0.04, 0.025), "skirting_paint", false)
	# door alcoves: a shallow dark vestibule behind each door, the portal at its back
	for s in _slots:
		_alcove(shell, s)
	# door casings
	for s in _slots:
		var z: float = Z_N + 0.012 if s["north"] else Z_S - 0.012
		_casing(shell, s["x0"], s["x1"], z)
	_casing(shell, ENTRY.x, ENTRY.y, Z_S - 0.012)


func _casing(parent: Node3D, x0: float, x1: float, z: float) -> void:
	MemoryKit.box(parent, Vector3(x0 - 0.04, DOOR_HEAD * 0.5, z), Vector3(0.08, DOOR_HEAD + 0.04, 0.03), "door_paint", false)
	MemoryKit.box(parent, Vector3(x1 + 0.04, DOOR_HEAD * 0.5, z), Vector3(0.08, DOOR_HEAD + 0.04, 0.03), "door_paint", false)
	MemoryKit.box(parent, Vector3((x0 + x1) * 0.5, DOOR_HEAD + 0.04, z), Vector3(x1 - x0 + 0.16, 0.08, 0.03), "door_paint", false)


func _alcove(parent: Node3D, s: Dictionary) -> void:
	var north: bool = s["north"]
	var x0: float = s["x0"] - 0.04
	var x1: float = s["x1"] + 0.04
	var face: float = (Z_N - WALL_T) if north else (Z_S + WALL_T)
	var back: float = face - ALCOVE_D if north else face + ALCOVE_D
	var zc := (face + back) * 0.5
	var h := 2.4
	var dark := MemoryKit.flat(Color(0.05, 0.05, 0.06), 0.95)
	MemoryKit.box(parent, Vector3((x0 + x1) * 0.5, -0.1, zc), Vector3(x1 - x0 + 0.32, 0.2, ALCOVE_D), "floor_terrazzo")
	MemoryKit.box(parent, Vector3((x0 + x1) * 0.5, h + 0.1, zc), Vector3(x1 - x0 + 0.32, 0.2, ALCOVE_D), dark)
	MemoryKit.box(parent, Vector3(x0 - 0.08, h * 0.5, zc), Vector3(0.16, h, ALCOVE_D), dark)
	MemoryKit.box(parent, Vector3(x1 + 0.08, h * 0.5, zc), Vector3(0.16, h, ALCOVE_D), dark)
	MemoryKit.box(parent, Vector3((x0 + x1) * 0.5, h * 0.5, back + (-0.08 if north else 0.08)), Vector3(x1 - x0 + 0.32, h, 0.16), dark)


## Colliders where the cabin bathroom stands (the bathroom brings only its looks).
func _back_room() -> void:
	var b := Node3D.new()
	b.name = "BackRoom"
	add_child(b)
	MemoryKit.collider(b, Vector3(2.12, -0.1, 3.05), Vector3(4.3, 0.2, 3.7))
	MemoryKit.collider(b, Vector3(0.02, 1.4, 3.05), Vector3(0.1, 2.8, 3.7))
	MemoryKit.collider(b, Vector3(4.25, 1.4, 3.05), Vector3(0.1, 2.8, 3.7))
	MemoryKit.collider(b, Vector3(2.12, 1.4, 4.92), Vector3(4.3, 2.8, 0.1))
	MemoryKit.collider(b, Vector3(2.12, 2.42, 3.05), Vector3(4.3, 0.1, 3.7))


func _lights(color: Color, energy: float) -> void:
	var lights := Node3D.new()
	lights.name = "Lights"
	add_child(lights)
	var x := MAP_X + 0.4
	var i := 0
	while x > x_west + 0.5:
		var dim := 1.0 if i % 3 != 2 else 0.55
		MemoryKit.lamp(lights, Vector3(x, HEIGHT - 0.42, 0.0), color, 1.6 * energy * dim, 5.2)
		x -= 3.1
		i += 1
	# a faint cold spill at the dead end, and over the map
	MemoryKit.omni(lights, Vector3(x_west + 0.4, 2.2, 0), color.lerp(Color(0.5, 0.6, 0.9), 0.5), 0.35, 3.0, false)


func _furnish() -> void:
	var f := Node3D.new()
	f.name = "Furnishing"
	add_child(f)
	# a slatted bench against the north wall by the dead end and one by the arrival door
	for bx in [x_west + 0.9, 2.6]:
		var z := Z_N + 0.25 if bx < 0 else Z_S - 0.25
		MemoryKit.box(f, Vector3(bx, 0.44, z), Vector3(1.3, 0.05, 0.4), "wood_varnish")
		for lx in [-0.55, 0.55]:
			MemoryKit.box(f, Vector3(bx + lx, 0.21, z), Vector3(0.05, 0.42, 0.36), "iron_paint", false)
	# radiators under the dado
	var rx := x_west + 2.4
	while rx < -0.5:
		var free := _slots.all(func(s): return not s["north"] or rx + 0.45 < s["x0"] - 0.1 or rx - 0.45 > s["x1"] + 0.1)
		if free:
			MemoryKit.box(f, Vector3(rx, 0.42, Z_N + 0.08), Vector3(0.9, 0.62, 0.1), "iron_paint", false)
		rx += 5.4


func _entry_door(parent: Node3D) -> void:
	entry_door = Door.new()
	entry_door.name = "Bath"
	entry_door.leaf_name = "Bath"
	entry_door.open_sign = -1.0
	entry_door.open_angle_deg = 101.0
	entry_door.locked = true
	entry_door.position = Vector3(0.615, 0.0, 1.28)
	parent.add_child(entry_door)


func _memory_door(parent: Node3D, s: Dictionary, id: int) -> void:
	var north: bool = s["north"]
	var d := MemoryDoor.new()
	d.name = "Memory%d" % id
	d.memory_id = id
	d.leaf_name = "RoomA"
	d.open_sign = -1.0
	d.open_angle_deg = 92.0
	if north:
		d.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(s["x1"] - 0.015, 0.0, Z_N - WALL_T - 0.02))
	else:
		d.position = Vector3(s["x0"] + 0.015, 0.0, Z_S + WALL_T + 0.02)
	d.cheat_info = cheat_prompt
	parent.add_child(d)
	d.knocked.connect(func(door): knocked.emit(door))
	# the portal at the back of the alcove, facing the corridor
	var cx: float = (s["x0"] + s["x1"]) * 0.5
	var back: float = (Z_N - WALL_T - ALCOVE_D + 0.16) if north else (Z_S + WALL_T + ALCOVE_D - 0.16)
	var basis := Basis.IDENTITY if north else Basis(Vector3.UP, PI)
	var p := MemoryKit.portal(self, Transform3D(basis, Vector3(cx, 0.0, back)), Vector2(DOOR_W - 0.12, 2.12))
	p.active = false
	p.set_intensity(0.0)
	p.depth = 0.45
	p.entered.connect(func(): portal_entered.emit(d.memory_id))
	d.portal = p
	doors[id] = d
	# two signs above the door on the corridor side: the ID, and one left blank
	var z: float = (Z_N + 0.02) if north else (Z_S - 0.02)
	var yaw := 0.0 if north else PI
	var signs := Node3D.new()
	signs.name = "Signs%d" % id
	signs.position = Vector3(cx, 0.0, z)
	signs.rotation.y = yaw
	add_child(signs)
	MemoryKit.box(signs, Vector3(0, 2.62, 0), Vector3(0.62, 0.2, 0.02), "enamel_white", false)
	MemoryKit.box(signs, Vector3(0, 2.37, 0), Vector3(0.62, 0.17, 0.02), "enamel_white", false)
	var lbl := MemoryKit.label(signs, "#%d" % id, Vector3(0, 2.62, 0.0115), 0.0, 0.0032, Color(0.09, 0.09, 0.1), 64)
	_signs[id] = lbl


func _map() -> void:
	map = HallMap.new()
	map.name = "Map"
	map.position = Vector3(MAP_X, 1.5, Z_N + 0.03)
	add_child(map)
	map.examined.connect(func(): map_examined.emit())


# ---------------------------------------------------------------- state

## Re-reads door access and Cheat Mode (signs, locks, map).
func refresh() -> void:
	for id in doors:
		var d: MemoryDoor = doors[id]
		if not d.busy and d.angle_deg < 1.0:
			d.set_unlocked(state.is_unlocked(id))
	if map:
		map.data = _map_data()
		map.redraw()


func _map_data() -> Dictionary:
	var cheat := CheatMode.enabled()
	var list: Array = []
	var ids := state.doors()
	for i in _slots.size():
		if i >= ids.size():
			continue
		var id := ids[i]
		var def := state.registry.get_definition(id)
		var entry := {"id": id, "north": _slots[i]["north"], "x0": _slots[i]["x0"], "x1": _slots[i]["x1"]}
		if cheat and def:
			entry["type_color"] = _type_color(def)
			entry["cheat"] = PackedStringArray([def.internal_name, def.type_name().to_upper(),
				"access: " + state.access_status(id), "done: " + state.completion_status(id)])
		list.append(entry)
	return {"x_west": x_west, "x_east": X_EAST, "doors": list, "entry": ENTRY, "here": MAP_X,
		"cheat": cheat, "elevation_label": _roman(state.elevation)}


static func _type_color(def: MemoryDefinition) -> Color:
	match def.room_type:
		MemoryDefinition.RoomType.GOAL: return Color(0.08, 0.45, 0.12)
		MemoryDefinition.RoomType.WRONG_TURN: return Color(0.7, 0.08, 0.05)
	return Color(0.25, 0.25, 0.3)


static func _roman(n: int) -> String:
	return ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][clampi(n, 0, 10)]


## The Cheat Mode lines of a door prompt ("" when Cheat Mode is off). Metadata only.
func cheat_prompt(id: int) -> String:
	if not CheatMode.enabled() or state == null:
		return ""
	var def := state.registry.get_definition(id)
	if def == null:
		return ""
	var lines := PackedStringArray([
		"[CHEAT] #%d · %s · %s" % [id, def.internal_name, def.type_name()],
		def.description,
		"Access: %s — %s" % [def.requirements_text(), state.access_status(id)],
	])
	if def.potential_rewards != "":
		lines.append("Rewards: " + def.potential_rewards)
	return "\n".join(lines)


# ---------------------------------------------------------------- placing Claire

## Outside the arrival door, facing along the corridor towards the map.
func arrival_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), ARRIVAL)


## In the corridor in front of [param id]'s door, facing away from it.
func outside_transform(id: int) -> Transform3D:
	var ids := state.doors()
	var i := ids.find(id)
	if i < 0 or i >= _slots.size():
		return arrival_transform()
	var s := _slots[i]
	var cx: float = (s["x0"] + s["x1"]) * 0.5
	var north: bool = s["north"]
	var pos := Vector3(cx, 0.0, Z_N + 0.75 if north else Z_S - 0.75)
	# facing south (away from a north door) is yaw PI; facing north is yaw 0
	return Transform3D(Basis(Vector3.UP, PI if north else 0.0), pos)


func door_of(id: int) -> MemoryDoor:
	return doors.get(id)
