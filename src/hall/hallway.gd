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
	# skirting and a dado rail, the corridor's long lines - broken at every doorway (R001.1:
	# one full-length rail used to cross each opening, a bar Claire walked through)
	for side in [[Z_N + 0.01, n_ops], [Z_S - 0.01, s_ops]]:
		for seg in _wall_segments(x_west, X_EAST, side[1]):
			var l: float = seg[1] - seg[0]
			var mx: float = (seg[0] + seg[1]) * 0.5
			MemoryKit.box(shell, Vector3(mx, 0.07, side[0]), Vector3(l, 0.14, 0.02), "skirting_paint", false)
			MemoryKit.box(shell, Vector3(mx, 1.22, side[0]), Vector3(l, 0.04, 0.025), "skirting_paint", false)
	# door alcoves: a shallow dark vestibule behind each door, the portal at its back
	for s in _slots:
		_alcove(shell, s)
	# door casings
	for s in _slots:
		var z: float = Z_N + 0.012 if s["north"] else Z_S - 0.012
		_casing(shell, s["x0"], s["x1"], z)
	_casing(shell, ENTRY.x, ENTRY.y, Z_S - 0.012)


## The stretches of a wall from [param a0] to [param a1] between its openings (each opening
## widened by its casing).
static func _wall_segments(a0: float, a1: float, ops: Array) -> Array:
	var sorted := ops.duplicate()
	sorted.sort_custom(func(p, q): return p["from"] < q["from"])
	var out := []
	var cursor := a0
	for o in sorted:
		var from: float = o["from"] - 0.08
		if from > cursor + 0.02:
			out.append([cursor, from])
		cursor = maxf(cursor, float(o["to"]) + 0.08)
	if a1 > cursor + 0.02:
		out.append([cursor, a1])
	return out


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


## Clutter along the walls (R001.1): reused hospital props in seeded, per-elevation
## arrangements - the same hallway looks the same on every return. Everything stands within
## [constant CLUTTER_DEPTH] of a wall, so a passage at least 0.9 m wide stays clear down the
## middle, and nothing stands in front of a door, the arrival door or the map. Static, with
## one box collider per larger piece.
const CLUTTER_DEPTH := 0.65
const DOOR_MARGIN := 0.15
const MODELS := {
	"bed": "res://assets/models/old_bed_frame/old_bed_frame.gltf",
	"mattress": "res://assets/models/mattress.glb",
	"nightstand": "res://assets/models/painted_wooden_nightstand/painted_wooden_nightstand.gltf",
	"cabinet": "res://assets/models/painted_wooden_cabinet/painted_wooden_cabinet.gltf",
	"wheelchair": "res://assets/models/wheelchair_01/wheelchair_01.gltf",
	"stool": "res://assets/models/metal_stool_02/metal_stool_02.gltf",
	"box": "res://assets/models/cardboard_box_01/cardboard_box_01.gltf",
	"bin": "res://assets/models/metal_trash_can/metal_trash_can.gltf",
	"rack": "res://assets/models/worn_metal_rack/worn_metal_rack.gltf",
	"clipboard": "res://assets/models/clipboard/clipboard.gltf",
	"medbox": "res://assets/models/medical_box/medical_box.gltf",
	"jug": "res://assets/models/metal_jug/metal_jug.gltf",
	"chair": "res://assets/models/chair_wood.glb",
	"iv": "res://assets/models/iv_stand.glb",
	"papers": "res://assets/models/papers.glb",
	"folders": "res://assets/models/folders.glb",
	"suitcase": "res://assets/models/suitcase.glb",
	"shoes": "res://assets/models/shoes.glb",
	"filing": "res://assets/models/filing_cabinet.glb",
}
## Arrangements: [length along the wall, builder].
const SMALL := ["papers", "shoes", "folders", "clipboard", "jug", "medbox", "box", "suitcase"]
const ARRANGEMENTS := [
	[1.4, "_set_bench"], [1.3, "_set_cabinet"], [1.6, "_set_rack"], [1.0, "_set_boxes"],
	[1.1, "_set_trolley"], [1.4, "_set_chairs"], [1.5, "_set_filing"], [1.0, "_set_belongings"],
	[0.9, "_set_drip"], [0.8, "_set_bin"], [1.0, "_set_mattress"], [0.8, "_set_nightstand"],
]

var _rng := RandomNumberGenerator.new()


func _furnish() -> void:
	var f := Node3D.new()
	f.name = "Furnishing"
	add_child(f)
	_rng.seed = 7919 + (state.elevation if state else 1) * 104729
	var n_block: Array = [[MAP_X - 1.0, MAP_X + 1.0]]
	var s_block: Array = [[ENTRY.x - 0.5, ENTRY.y + 0.45]]
	for s in _slots:
		(n_block if s["north"] else s_block).append([s["x0"] - DOOR_MARGIN, s["x1"] + DOOR_MARGIN])
	# radiators under the dado on the north wall
	var rx := x_west + 2.4
	while rx < -0.5:
		if _clear(n_block, rx - 0.55, rx + 0.55):
			MemoryKit.box(f, Vector3(rx, 0.42, Z_N + 0.08), Vector3(0.9, 0.62, 0.1), "iron_paint", false)
			n_block.append([rx - 0.55, rx + 0.55])
		rx += 5.4
	# the dead ends: an old bed frame pushed against the far wall; by the arrival door a
	# bench, and a wheelchair left in the corner beyond the map
	_piece(f, "bed", Vector3(x_west + 0.52, 0, 0.05), (PI if _rng.randf() < 0.5 else 0.0) + _jit(0.04), Vector3(0.9, 1.0, 2.0))
	n_block.append([x_west, x_west + 1.0])
	s_block.append([x_west, x_west + 1.0])
	_wall_item(f, "_set_bench", 2.6, false)
	_piece(f, "wheelchair", Vector3(2.7, 0, -0.52), deg_to_rad(_rng.randf_range(115, 140)), Vector3(0.8, 0.9, 0.8))
	_piece(f, "iv", Vector3(3.0, 0, 0.3), _rng.randf() * TAU, Vector3(0.3, 1.8, 0.3))
	# the long walls: each stretch between doors filled with an arrangement or two, now and
	# then one left bare
	for north in [true, false]:
		var block: Array = n_block if north else s_block
		var last := ""
		for span in _free_spans(block, x_west + 1.0, 1.95):
			if _rng.randf() < 0.18:
				continue
			var x: float = span[0] + _rng.randf_range(0.0, 0.15)
			while true:
				var fits: Array = ARRANGEMENTS.filter(func(a): return a[0] <= span[1] - x and a[1] != last)
				if fits.is_empty():
					break
				var pick: Array = fits[_rng.randi() % fits.size()]
				_wall_item(f, pick[1], x + pick[0] * 0.5, north)
				last = pick[1]
				x += pick[0] + _rng.randf_range(0.15, 0.7)
	# loose papers drifting along the skirting
	for i in 3 + _rng.randi() % 3:
		var px := _rng.randf_range(x_west + 1.2, 1.6)
		var north := _rng.randf() < 0.5
		if not _clear(n_block if north else s_block, px - 0.6, px + 0.6):
			continue
		var pz := (Z_N + 0.45) if north else (Z_S - 0.45)
		_piece(f, "papers", Vector3(px, 0.005, pz), _rng.randf() * TAU, Vector3.ZERO, 0.55)


## The stretches of [a, b] outside every blocked interval.
static func _free_spans(block: Array, a: float, b: float) -> Array:
	var cuts := block.duplicate()
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var out: Array = []
	var x := a
	for r in cuts:
		if r[0] > x:
			out.append([x, minf(r[0], b)])
		x = maxf(x, r[1])
		if x >= b:
			break
	if x < b:
		out.append([x, b])
	return out.filter(func(s): return s[1] - s[0] > 0.7)


## No blocked interval overlaps [a, b].
static func _clear(block: Array, a: float, b: float) -> bool:
	for r in block:
		if b > r[0] and a < r[1]:
			return false
	return true


## An arrangement at [param x] against the north or south wall: built in a frame whose +z
## points away from the wall into the corridor.
func _wall_item(parent: Node3D, builder: String, x: float, north: bool) -> void:
	var g := Node3D.new()
	g.name = builder.substr(5).capitalize() + str(parent.get_child_count())
	g.position = Vector3(x, 0, Z_N if north else Z_S)
	g.rotation.y = 0.0 if north else PI
	parent.add_child(g)
	call(builder, g)


## A model at [param pos] (local to [param parent]), turned [param yaw]; [param col] a box
## collider's size centred over it (zero for none). Small pieces cast no shadow.
func _piece(parent: Node3D, key: String, pos: Vector3, yaw := 0.0, col := Vector3.ZERO, scale_ := 1.0) -> Node3D:
	var n: Node3D = (load(MODELS[key]) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	if scale_ != 1.0:
		n.scale = Vector3.ONE * scale_
	parent.add_child(n)
	if key in SMALL:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if col != Vector3.ZERO:
		MemoryKit.collider(n, Vector3(0, col.y * 0.5, 0), col)
	return n


func _jit(a := 0.12) -> float:
	return _rng.randf_range(-a, a)


func _set_bench(g: Node3D) -> void:
	MemoryKit.box(g, Vector3(0, 0.44, 0.25), Vector3(1.3, 0.05, 0.4), "wood_varnish")
	MemoryKit.box(g, Vector3(0, 0.62, 0.06), Vector3(1.3, 0.22, 0.03), "wood_varnish", false)
	for lx in [-0.55, 0.55]:
		MemoryKit.box(g, Vector3(lx, 0.21, 0.25), Vector3(0.05, 0.42, 0.36), "iron_paint", false)
	if _rng.randf() < 0.5:
		var s := _piece(g, "suitcase", Vector3(_jit(0.3), 0.11, 0.04), 0.0)
		s.rotation = Vector3(PI * 0.5, 0, 0)
	elif _rng.randf() < 0.6:
		_piece(g, "folders", Vector3(_jit(0.35), 0.465, 0.25), _jit(1.0))
	if _rng.randf() < 0.4:
		_piece(g, "shoes", Vector3(_jit(0.4), 0.0, 0.5), _jit(1.5))


func _set_cabinet(g: Node3D) -> void:
	_piece(g, "cabinet", Vector3(0, 0, 0.33), PI + _jit(0.04), Vector3(1.15, 1.2, 0.6))
	if _rng.randf() < 0.6:
		_piece(g, "box", Vector3(_jit(0.3), 1.36, 0.32), _jit(0.5), Vector3.ZERO)


func _set_rack(g: Node3D) -> void:
	_piece(g, "rack", Vector3(-0.3, 0, 0.31), _jit(0.03), Vector3(0.9, 1.9, 0.58))
	_piece(g, "box", Vector3(-0.3 + _jit(0.15), 2.08, 0.3), _jit(0.4))
	if _rng.randf() < 0.6:
		_piece(g, "medbox", Vector3(0.5, 0.04, 0.32), _jit(1.0))


func _set_boxes(g: Node3D) -> void:
	var n := 2 + _rng.randi() % 2
	for i in n:
		var x := -0.25 + i * 0.42 + _jit(0.05)
		_piece(g, "box", Vector3(x, 0.18, 0.3 + _jit(0.04)), PI * 0.5 + _jit(0.3))
	_piece(g, "box", Vector3(-0.05, 0.53, 0.3), PI * 0.5 + _jit(0.5))
	MemoryKit.collider(g, Vector3(-0.25 + (n - 1) * 0.21, 0.35, 0.3), Vector3(n * 0.42 + 0.05, 0.7, 0.5))
	if _rng.randf() < 0.5:
		_piece(g, "folders", Vector3(0.2, 0.0, 0.52), _jit(2.0))


func _set_trolley(g: Node3D) -> void:
	var steel := "frame_steel"
	var w := 0.9
	var d := 0.48
	var t := Node3D.new()
	t.position = Vector3(_jit(0.1), 0, 0.3)
	t.rotation.y = _jit(0.08)
	g.add_child(t)
	for y in [0.3, 0.82]:
		MemoryKit.box(t, Vector3(0, y, 0), Vector3(w, 0.025, d), steel, false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			MemoryKit.box(t, Vector3(sx * (w * 0.5 - 0.02), 0.45, sz * (d * 0.5 - 0.02)), Vector3(0.025, 0.86, 0.025), steel, false)
			MemoryKit.cylinder(t, Vector3(sx * (w * 0.5 - 0.02), 0.04, sz * (d * 0.5 - 0.02)), 0.04, 0.03, "leather_black")
	MemoryKit.box(t, Vector3(w * 0.5 + 0.04, 0.9, 0), Vector3(0.02, 0.02, d - 0.06), steel, false)
	MemoryKit.collider(t, Vector3(0, 0.45, 0), Vector3(w, 0.9, d))
	_piece(t, "jug", Vector3(-0.25, 0.835, _jit(0.08)), _jit(3.0))
	if _rng.randf() < 0.6:
		_piece(t, "clipboard", Vector3(0.18, 0.835, 0.0), _jit(0.6))
	else:
		_piece(t, "medbox", Vector3(0.15, 0.87, 0.0), _jit(0.4))
	_piece(t, "folders", Vector3(0.1, 0.315, 0.0), _jit(1.0))


func _set_chairs(g: Node3D) -> void:
	_piece(g, "chair", Vector3(-0.45, 0, 0.26), PI + _jit(0.25), Vector3(0.4, 0.9, 0.4))
	if _rng.randf() < 0.5:
		# a second chair, knocked over on its side
		var c := _piece(g, "chair", Vector3(-0.15, 0.21, 0.3), 0.0)
		c.rotation = Vector3(0, _jit(0.3), -PI * 0.5)
		MemoryKit.collider(g, Vector3(0.3, 0.2, 0.3), Vector3(0.9, 0.42, 0.45))
	else:
		_piece(g, "stool", Vector3(0.25, 0, 0.3), _jit(2.0), Vector3(0.4, 0.46, 0.4))


func _set_filing(g: Node3D) -> void:
	# turned side-on to the wall so it stands shallow, a drawer's worth of papers spilt
	_piece(g, "filing", Vector3(-0.3, 0, 0.25), PI * 0.5 + _jit(0.03))
	MemoryKit.collider(g, Vector3(-0.1, 0.66, 0.25), Vector3(1.02, 1.32, 0.46))
	_piece(g, "papers", Vector3(0.5, 0.005, 0.42), _jit(1.2), Vector3.ZERO, 0.45)
	_piece(g, "folders", Vector3(0.55, 0.0, 0.25), _jit(2.0))


func _set_belongings(g: Node3D) -> void:
	# someone's things, left where they were put down
	if _rng.randf() < 0.5:
		var s := _piece(g, "suitcase", Vector3(-0.15, 0.11, 0.05), 0.0)
		s.rotation = Vector3(PI * 0.5, _jit(0.15), 0)
	else:
		_piece(g, "suitcase", Vector3(-0.15, 0.0, 0.14), _jit(0.2))
	MemoryKit.collider(g, Vector3(-0.15, 0.25, 0.3), Vector3(0.66, 0.5, 0.5))
	_piece(g, "shoes", Vector3(0.38, 0.0, 0.32), _jit(1.0))
	if _rng.randf() < 0.6:
		_piece(g, "chair", Vector3(0.35, 0, 0.22), PI + _jit(0.4), Vector3(0.4, 0.9, 0.4))


func _set_drip(g: Node3D) -> void:
	_piece(g, "iv", Vector3(-0.15, 0, 0.32), _rng.randf() * TAU, Vector3(0.3, 1.8, 0.3))
	_piece(g, "stool", Vector3(0.3, 0, 0.3), _jit(2.0), Vector3(0.4, 0.46, 0.4))


func _set_bin(g: Node3D) -> void:
	_piece(g, "bin", Vector3(0, 0.07, 0.32), _rng.randf() * TAU, Vector3(0.5, 0.9, 0.5))
	_piece(g, "papers", Vector3(0.3, 0.005, 0.4), _jit(1.2), Vector3.ZERO, 0.4)


func _set_mattress(g: Node3D) -> void:
	# a stripped mattress stood on end and left leaning on the wall
	var lean := 0.17 + _jit(0.03)
	var m := _piece(g, "mattress", Vector3(0, 0.955 * cos(lean) + 0.24 * sin(lean), 0.02 + 0.24 * cos(lean) + 0.955 * sin(lean)), 0.0)
	m.basis = Basis(Vector3.RIGHT, -PI * 0.5 - lean)
	MemoryKit.collider(g, Vector3(0, 0.9, 0.25), Vector3(0.85, 1.8, 0.4))


func _set_nightstand(g: Node3D) -> void:
	_piece(g, "nightstand", Vector3(0, 0.04, 0.33), PI + _jit(0.1), Vector3(0.48, 0.66, 0.5))
	if _rng.randf() < 0.7:
		_piece(g, "jug", Vector3(_jit(0.1), 0.66, 0.33), _jit(3.0))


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
	# R002: once a memory's origin has been revealed, it is written on the blank sign
	var origin := state.revealed_origin(id)
	if origin != "":
		var o := MemoryKit.label(signs, origin.to_upper(), Vector3(0, 2.37, 0.0115), 0.0, 0.0026,
			Color(0.32, 0.08, 0.06) if origin == "fictional" else Color(0.1, 0.16, 0.3), 64)
		o.font = MenuStyle.title_font()
		o.name = "Origin"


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
			if state.origin_of(id) != "":
				entry["cheat"].append("origin: " + state.origin_of(id))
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
	if state.origin_of(id) != "":
		lines.append("Origin: %s (provisional)%s" % [state.origin_of(id),
			"" if state.revealed_origin(id) == "" else " — revealed, answered '%s'" % state.origins[id]["answer"]])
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
