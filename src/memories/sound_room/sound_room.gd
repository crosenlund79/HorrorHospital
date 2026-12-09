extends MemoryModule
## M006 "The Sound Room" (R002; hearing, the dark, being followed). A near pitch-black maze
## of narrow concrete corridors. Nothing is ever seen in it: everything is heard. Whispers
## at either ear, children crying, laughing and running somewhere behind the walls, bare
## footsteps that follow Claire and stop when she stops, breathing round the next corner,
## voices on the far side of a wall, laughter cut off mid-breath - all genuine positional
## sources inside the maze, occluded by its walls through Steam Audio, with long stretches
## of near-silence between them. And a cheerful voice that knows her name, a little closer
## each time.
##
## The puzzle: three things in three dead ends make three distinct sounds (a high hand
## bell, a music box, a low chime), each repeating so it can be followed by ear. Silencing
## all three opens the door at the far side of the maze: warm light, the noise draining
## away, relief. No failure state; "Feel for the way you came in" at the entry abandons.
##
## The lighter will not stay lit here. Settings: cell (m), size (cells), seed, pace (scales
## the gaps between sounds), items, grant, recovered.

const H := 2.5

var cell := 2.4
var size := 6
var silenced := 0
var solved := false
var clown_stage := 0

var _walls := {}               # Vector2i(i, j) -> {"e": bool, "n": bool} (true = wall)
var _signals: Array = []       # {kind, cell, pos, sound, every, t, done, it, mesh}
var _rng := RandomNumberGenerator.new()
var _pace := 1.0
var _event_t := 9.0
var _events_since_quiet := 0
var _tone: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _crumbs: Array[Vector3] = []
var _follow_on := false
var _follow_t := 45.0
var _follow_noted := false
var _last_step_t := 0.0
var _time := 0.0
var _carriers: Array = []      # [Node3D, PackedVector3Array, index, speed, SpatialEmitter]
var _door: Node3D
var _exit: MemoryPortal
var _exit_light: OmniLight3D
var _lighter_t := 0.0
var _lighter_said := false
var _player_connected := false
var _eyes: OmniLight3D            # the dark she can just see into: a step ahead, no further


func _on_begin() -> void:
	cell = float(context.setting("cell", 2.4))
	size = int(context.setting("size", 6))
	_pace = float(context.setting("pace", 1.0))
	_rng.seed = int(context.setting("seed", 61017))
	_carve()
	_rng.randomize()
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, 0, cell * 0.5 + 1.3)
	add_child(entry)
	# near pitch-black: only the shapes of the walls a step ahead, nothing further
	var env := MemoryKit.environment(self, Color(0.3, 0.34, 0.42), float(context.setting("ambient", 0.12)), 0.0)
	env.environment.sdfgi_enabled = false
	env.environment.ssil_enabled = false
	_build()
	_place_signals()
	_eyes = MemoryKit.omni(self, Vector3(0, 1.5, 0), Color(0.62, 0.68, 0.8), float(context.setting("sight", 1.5)), 3.6, false)
	_eyes.omni_attenuation = 2.0
	_eyes.light_specular = 0.0
	_tone = loop_2d("amb_room_tone", -9.0, 3.0)
	_drone = loop_2d("amb_drone_low", -16.0, 6.0)
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_inside_tree():
			thought("I can't see my hands." if context.previous_outcome == "" else "The dark again. Listen for them. Bell, music box, chime.", 3.5))
	get_tree().create_timer(7.0).timeout.connect(func():
		if is_inside_tree() and context.previous_outcome == "":
			thought("Something's ringing. Somewhere in here.", 3.0))


func _ready() -> void:
	set_process(true)


# ---------------------------------------------------------------- the maze

func _center(c: Vector2i) -> Vector3:
	return Vector3(c.x * cell, 0.0, -c.y * cell)


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / cell), 0, size - 1), clampi(roundi(-p.z / cell), 0, size - 1))


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size


## True when a wall stands between neighbouring cells a and b.
func _wall_between(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if d == Vector2i(1, 0):
		return _walls[a]["e"]
	if d == Vector2i(-1, 0):
		return _walls[b]["e"]
	if d == Vector2i(0, 1):
		return _walls[a]["n"]
	if d == Vector2i(0, -1):
		return _walls[b]["n"]
	return true


func _open_neighbours(c: Vector2i) -> Array:
	var out := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if _inside(n) and not _wall_between(c, n):
			out.append(n)
	return out


## A depth-first maze (fixed seed, so the layout is the same each visit).
func _carve() -> void:
	for i in size:
		for j in size:
			_walls[Vector2i(i, j)] = {"e": true, "n": true}
	var seen := {Vector2i.ZERO: true}
	var stack: Array = [Vector2i.ZERO]
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var opts := []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _inside(n) and not seen.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var n: Vector2i = opts[_rng.randi_range(0, opts.size() - 1)]
		var d: Vector2i = n - c
		if d.x == 1: _walls[c]["e"] = false
		elif d.x == -1: _walls[n]["e"] = false
		elif d.y == 1: _walls[c]["n"] = false
		else: _walls[n]["n"] = false
		seen[n] = true
		stack.append(n)
	# a couple of loops, so the follower and the sounds can come round the other way
	for k in 3:
		var c := Vector2i(_rng.randi_range(1, size - 3), _rng.randi_range(1, size - 3))
		if _rng.randf() < 0.5:
			_walls[c]["e"] = false
		else:
			_walls[c]["n"] = false


## Path distances (in cells) from [param from] through open passages.
func _distances(from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var q: Array = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for n in _open_neighbours(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				q.append(n)
	return dist


func _build() -> void:
	var t := MemoryKit.WALL_T
	var conc: Material = MemoryKit.concrete()
	var maze := Node3D.new()
	maze.name = "Maze"
	add_child(maze)
	var half := cell * 0.5
	var x0 := -half
	var x1 := (size - 0.5) * cell
	var z0 := half
	var z1 := -(size - 0.5) * cell
	MemoryKit.box(maze, Vector3((x0 + x1) * 0.5, -0.1, (z0 + z1) * 0.5), Vector3(x1 - x0 + 2 * t, 0.2, z0 - z1 + 2 * t), "bsm_floor")
	MemoryKit.box(maze, Vector3((x0 + x1) * 0.5, H + 0.1, (z0 + z1) * 0.5), Vector3(x1 - x0 + 2 * t, 0.2, z0 - z1 + 2 * t), "bsm_ceiling")
	# outer walls: the way in (south of cell 0,0) and the way out (north of the last cell)
	var last := size - 1
	MemoryKit.wall_strip(maze, true, z0 + t * 0.5, x0 - t, x1 + t, 0.0, H, [{"from": -0.5, "to": 0.5, "head": 2.15}], conc)
	MemoryKit.wall_strip(maze, true, z1 - t * 0.5, x0 - t, x1 + t, 0.0, H,
		[{"from": last * cell - 0.5, "to": last * cell + 0.5, "head": 2.15}], conc)
	MemoryKit.wall_strip(maze, false, x0 - t * 0.5, z1, z0, 0.0, H, [], conc)
	MemoryKit.wall_strip(maze, false, x1 + t * 0.5, z1, z0, 0.0, H, [], conc)
	# inner walls
	for c in _walls:
		var cc: Vector2i = c
		var p := _center(cc)
		if _walls[cc]["e"] and cc.x < last:
			MemoryKit.box(maze, Vector3(p.x + half, H * 0.5, p.z), Vector3(t, H, cell + t), conc)
		if _walls[cc]["n"] and cc.y < last:
			MemoryKit.box(maze, Vector3(p.x, H * 0.5, p.z - half), Vector3(cell + t, H, t), conc)
	MemoryKit.acoustic_all(maze, "concrete")
	# the way in: a short dead passage behind her
	var ante := MemoryKit.room(self, Vector3(-0.7, 0, z0 + t), Vector3(0.7, 2.3, z0 + t + 2.0),
		{"wall": conc, "floor": "bsm_floor", "ceiling": "bsm_ceiling"}, [{"wall": "n", "from": -0.5, "to": 0.5}])
	MemoryKit.acoustic_all(ante, "concrete")
	var back := MemoryKit.usable(self, Vector3(0, 1.1, z0 + t + 1.85), Vector3(1.2, 1.6, 0.3), "Feel for the way you came in")
	back.used.connect(func(_by):
		if not solved:
			thought("There's no door. There was a door.", 2.5)
			await get_tree().create_timer(2.0).timeout
			if is_inside_tree():
				abandon())
	# the way out: a door in the far wall, a small room with a warm lamp and the portal
	var ex := last * cell
	var exit_room := MemoryKit.room(self, Vector3(ex - 0.9, 0, z1 - t - 2.6), Vector3(ex + 0.9, 2.4, z1 - t),
		{"wall": "wall_paint", "floor": "floor_terrazzo", "ceiling": "ceiling_plaster"}, [{"wall": "s", "from": ex - 0.5, "to": ex + 0.5}])
	MemoryKit.acoustic_all(exit_room, "concrete")
	_exit_light = MemoryKit.omni(self, Vector3(ex, 2.0, z1 - t - 1.3), Color(1.0, 0.78, 0.5), 0.0, 5.0)
	_door = Node3D.new()
	_door.name = "ExitDoor"
	_door.position = Vector3(ex - 0.48, 0.0, z1 - t * 0.5)
	add_child(_door)
	var leaf := MemoryKit.box(_door, Vector3(0.48, 1.06, 0), Vector3(0.96, 2.12, 0.06), "wood_raw")
	MemoryKit.acoustic(leaf, "wood")
	_exit = MemoryKit.portal(self, Transform3D(Basis.IDENTITY, Vector3(ex, 0, z1 - t - 2.44)), Vector2(0.9, 2.05), Color(1.0, 0.85, 0.62))
	_exit.set_intensity(0.0)
	_exit.entered.connect(func():
		if solved:
			pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
				"recovered": context.setting("recovered", ["the_sound_room"])}))


## The three sounds, at the three dead ends farthest apart (none at the start or exit).
func _place_signals() -> void:
	var dist := _distances(Vector2i.ZERO)
	var exit_c := Vector2i(size - 1, size - 1)
	var ends := []
	for c in _walls:
		if c != Vector2i.ZERO and c != exit_c and _open_neighbours(c).size() == 1:
			ends.append(c)
	ends.sort_custom(func(a, b): return dist.get(a, 0) > dist.get(b, 0))
	var picked: Array = []
	for c in ends:
		var ok := true
		for p in picked:
			if absi(c.x - p.x) + absi(c.y - p.y) < 3:
				ok = false
		if ok:
			picked.append(c)
		if picked.size() == 3:
			break
	# a small maze may have too few far-apart dead ends: fill from the farthest cells
	var cells := dist.keys()
	cells.sort_custom(func(a, b): return dist[a] > dist[b])
	for c in cells:
		if picked.size() >= 3:
			break
		if c != exit_c and c != Vector2i.ZERO and not picked.has(c):
			picked.append(c)
	var kinds := [
		{"kind": "bell", "sound": "m6_bell_high", "every": Vector2(4.5, 7.0), "prompt": "Still the bell",
			"color": Color(0.55, 0.45, 0.25)},
		{"kind": "music_box", "sound": "cw_music_box", "every": Vector2(7.0, 10.0), "prompt": "Close the music box",
			"color": Color(0.32, 0.2, 0.14)},
		{"kind": "chime", "sound": "m6_chime_low", "every": Vector2(5.5, 8.5), "prompt": "Hold the chimes still",
			"color": Color(0.4, 0.42, 0.44)},
	]
	for k in 3:
		var c: Vector2i = picked[k]
		var s: Dictionary = kinds[k].duplicate()
		s["cell"] = c
		s["pos"] = _center(c) + Vector3(0, 1.0, 0)
		s["t"] = 1.5 + k * 1.7
		s["done"] = false
		_signal_object(s)
		_signals.append(s)


func _signal_object(s: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Signal_" + String(s["kind"])
	root.position = _center(s["cell"])
	add_child(root)
	# a stool, and the thing on it, faintly catching what little light there is
	MemoryKit.box(root, Vector3(0, 0.45, 0), Vector3(0.36, 0.04, 0.36), "wood_raw", false)
	for o in [Vector2(-0.15, -0.15), Vector2(0.15, -0.15), Vector2(-0.15, 0.15), Vector2(0.15, 0.15)]:
		MemoryKit.box(root, Vector3(o.x, 0.22, o.y), Vector3(0.03, 0.44, 0.03), "wood_raw", false)
	MemoryKit.collider(root, Vector3(0, 0.25, 0), Vector3(0.36, 0.5, 0.36))
	var col: Color = s["color"]
	var glint := MemoryKit.flat(col, 0.35, 0.6, col * 0.5, 0.25)
	var mesh: MeshInstance3D
	match s["kind"]:
		"bell":
			mesh = MemoryKit.cylinder(root, Vector3(0, 0.55, 0), 0.07, 0.14, glint, 0.03)
			MemoryKit.cylinder(root, Vector3(0, 0.68, 0), 0.012, 0.12, MemoryKit.flat(Color(0.12, 0.08, 0.05)))
		"music_box":
			mesh = MemoryKit.box(root, Vector3(0, 0.52, 0), Vector3(0.2, 0.09, 0.14), glint, false)
		_:
			mesh = MemoryKit.cylinder(root, Vector3(0, 0.95, 0), 0.006, 0.4, glint)
			for i in 5:
				MemoryKit.cylinder(root, Vector3(-0.08 + i * 0.04, 0.68, 0), 0.008, 0.22 + i * 0.03, glint)
	var light := MemoryKit.omni(root, Vector3(0, 0.75, 0), col.lightened(0.4), 0.05, 1.4, false)
	s["light"] = light
	s["mesh"] = mesh
	var it := MemoryKit.usable(root, Vector3(0, 0.6, 0), Vector3(0.8, 0.8, 0.8), s["prompt"], [mesh])
	it.used.connect(func(_by): _silence(s))
	s["it"] = it


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if context == null or is_finished():
		return
	var p := player()
	if p == null:
		return
	if not _player_connected:
		_player_connected = true
		p.footstep.connect(_on_footstep)
	_time += delta
	if _eyes:
		_eyes.global_position = p.head.global_position + Vector3(0, 0.1, 0)
	_keep_dark(p, delta)
	_crumb(p)
	_tick_signals(delta)
	_tick_carriers(delta)
	_tick_follower(delta)
	if clown_stage == 3 and silenced >= 3 and _center(Vector2i(size - 1, size - 1)).distance_to(p.global_position) < cell * 1.6:
		_clown(3)
	if solved:
		return
	_event_t -= delta
	if _event_t <= 0.0:
		_next_event(p)


## The lighter: a spark, a flame for a heartbeat, and then it dies.
func _keep_dark(p: FirstPersonPlayer, delta: float) -> void:
	for n in p.find_children("*", "Lighter", true, false):
		var l := n as Lighter
		if l.lit and not l.busy:
			_lighter_t += delta
			if _lighter_t > 0.7:
				_lighter_t = 0.0
				l.extinguish()
				if not _lighter_said:
					_lighter_said = true
					thought("It won't stay lit. Like something's breathing on it.", 3.0)
				else:
					thought("It won't stay lit.", 1.8)
		else:
			_lighter_t = 0.0


func _crumb(p: FirstPersonPlayer) -> void:
	var at := p.global_position
	if _crumbs.is_empty() or _crumbs.back().distance_to(at) > 0.45:
		_crumbs.append(at)
		if _crumbs.size() > 40:
			_crumbs.pop_front()


func _tick_signals(delta: float) -> void:
	for s in _signals:
		if s["done"]:
			continue
		s["t"] -= delta / _pace
		if s["t"] <= 0.0:
			var every: Vector2 = s["every"]
			s["t"] = _rng.randf_range(every.x, every.y)
			play_sound(s["sound"], s["pos"], {"gain_db": 0.0})
			var l: OmniLight3D = s["light"]
			if is_instance_valid(l):
				var tw := l.create_tween()
				tw.tween_property(l, "light_energy", 0.18, 0.15)
				tw.tween_property(l, "light_energy", 0.05, 1.6)


func _tick_carriers(delta: float) -> void:
	for c in _carriers.duplicate():
		var node: Node3D = c[0]
		if not is_instance_valid(node):
			_carriers.erase(c)
			continue
		var pts: PackedVector3Array = c[1]
		var i: int = c[2]
		if i >= pts.size():
			var ad := AudioDirector.of(get_tree())
			if ad and is_instance_valid(c[4]):
				ad.release(c[4], 0.6)
			_carriers.erase(c)
			get_tree().create_timer(1.0).timeout.connect(node.queue_free)
			continue
		var to: Vector3 = pts[i]
		var step: float = c[3] * delta
		if node.position.distance_to(to) <= step:
			node.position = to
			c[2] = i + 1
		else:
			node.position += (to - node.position).normalized() * step


## Bare feet a few metres behind her: a step for each of hers, none when she stops.
func _on_footstep(_at: Vector3, _gain: float) -> void:
	_last_step_t = _time
	if not _follow_on or solved or _crumbs.size() < 10:
		return
	var at: Vector3 = _crumbs[_crumbs.size() - 8] + Vector3(0, 0.05, 0)
	play_sound("m6_bare_step", at, {"delay": _rng.randf_range(0.14, 0.24), "gain_db": -2.0})


func _tick_follower(delta: float) -> void:
	_follow_t -= delta
	if _follow_t > 0.0:
		if _follow_on and not _follow_noted and _last_step_t > 0.0 and _time - _last_step_t > 2.5:
			_follow_noted = true
			thought("They stop when I stop.", 2.8)
		return
	_follow_on = not _follow_on and not solved
	_follow_t = _rng.randf_range(18.0, 34.0) if _follow_on else _rng.randf_range(25.0, 50.0)


# ---------------------------------------------------------------- the soundscape

func _next_event(p: FirstPersonPlayer) -> void:
	_events_since_quiet += 1
	if _events_since_quiet >= _rng.randi_range(3, 5):
		# a stretch of near-silence: even the room tone sinks
		_events_since_quiet = 0
		_event_t = _rng.randf_range(16.0, 28.0) * _pace
		fade_2d(_tone, -20.0, 3.0)
		get_tree().create_timer(_event_t - 2.0).timeout.connect(func():
			if is_inside_tree():
				fade_2d(_tone, 0.0, 2.0))
		return
	_event_t = _rng.randf_range(5.0, 11.0) * _pace
	var here := _cell_of(p.global_position)
	var kinds := ["ear", "cry", "run", "breath", "wall", "laugh_cut", "cry_moving"]
	match kinds[_rng.randi_range(0, kinds.size() - 1)]:
		"ear":
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var ear := p.head.global_transform * Vector3(side * 0.32, 0.0, 0.05)
			play_sound("amb_whisper", ear, {"gain_db": -3.0})
		"cry":
			_timed_loop("amb_sobbing", _center(_cell_at(here, 3, 5)) + Vector3(0, 0.6, 0), _rng.randf_range(5.0, 8.0), 0.0)
		"cry_moving":
			_carrier_path("amb_sobbing", here, 2, 4, 0.7, 0.6, -2.0)
		"run":
			_carrier_path("enc_run_child", here, 2, 5, 3.4, 0.7, 0.0)
			get_tree().create_timer(_rng.randf_range(1.2, 2.2)).timeout.connect(_laugh_near_player)
		"breath":
			_timed_loop("amb_breathing", _corner_spot(here), _rng.randf_range(4.0, 6.5), 2.0)
		"wall":
			var behind := _behind_wall(here)
			if behind != Vector3.INF:
				_timed_loop("amb_whisper" if _rng.randf() < 0.6 else "amb_sobbing", behind, _rng.randf_range(3.5, 6.0), 1.0)
		"laugh_cut":
			_laugh_cut(_center(_cell_at(here, 2, 4)) + Vector3(0, 1.0, 0))


func _laugh_near_player() -> void:
	var pp := player() if is_inside_tree() else null
	if pp and not solved:
		_laugh_cut(_center(_cell_at(_cell_of(pp.global_position), 2, 4)) + Vector3(0, 1.0, 0))


## A cell [param lo]..[param hi] passages away from [param from] (as near as can be).
func _cell_at(from: Vector2i, lo: int, hi: int) -> Vector2i:
	var dist := _distances(from)
	var opts := []
	for c in dist:
		if dist[c] >= lo and dist[c] <= hi:
			opts.append(c)
	if opts.is_empty():
		var best: Vector2i = from
		for c in dist:
			if dist[c] > dist[best]:
				best = c
		return best
	return opts[_rng.randi_range(0, opts.size() - 1)]


## Two passages away and round a turn: never in a straight line from her.
func _corner_spot(from: Vector2i) -> Vector3:
	var dist := _distances(from)
	var opts := []
	for c in dist:
		if dist[c] == 2 and c.x != from.x and c.y != from.y:
			opts.append(c)
	var c: Vector2i = opts[_rng.randi_range(0, opts.size() - 1)] if not opts.is_empty() else _cell_at(from, 2, 3)
	return _center(c) + Vector3(0, 1.45, 0)


## The next cell along, on the far side of a wall (Vector3.INF if every side is open).
func _behind_wall(from: Vector2i) -> Vector3:
	var opts := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = from + d
		if _inside(n) and _wall_between(from, n):
			opts.append(n)
	if opts.is_empty():
		return Vector3.INF
	return _center(opts[_rng.randi_range(0, opts.size() - 1)]) + Vector3(0, 1.2, 0)


func _timed_loop(sound: String, where: Vector3, seconds: float, fade_in: float) -> void:
	var e := loop_sound(sound, where, {"fade_in": fade_in})
	if e == null:
		return
	get_tree().create_timer(seconds).timeout.connect(func():
		var ad := AudioDirector.of(get_tree()) if is_inside_tree() else null
		if ad and is_instance_valid(e):
			ad.release(e, 1.2))


## A child's laugh that stops dead, as if a hand went over a mouth.
func _laugh_cut(where: Vector3) -> void:
	var e := loop_sound("amb_child_laughter", where, {"gain_db": 2.0})
	if e == null:
		return
	get_tree().create_timer(_rng.randf_range(0.7, 1.1)).timeout.connect(func():
		var ad := AudioDirector.of(get_tree()) if is_inside_tree() else null
		if ad and is_instance_valid(e):
			ad.release(e, 0.04))


## A sound that walks a path of open passages starting a few cells from her.
func _carrier_path(sound: String, from: Vector2i, lo: int, hi: int, speed: float, height: float, gain_db: float) -> void:
	var path: Array = []
	for attempt in 8:
		var start := _cell_at(from, lo, hi)
		path = [start]
		var c := start
		for k in 4:
			var opts := _open_neighbours(c).filter(func(n): return not path.has(n) and n != from)
			if opts.is_empty():
				break
			c = opts[_rng.randi_range(0, opts.size() - 1)]
			path.append(c)
		if path.size() >= 3:
			break
	if path.size() < 2:
		return
	var pts := PackedVector3Array()
	for pc in path:
		pts.append(_center(pc) + Vector3(_rng.randf_range(-0.3, 0.3), height, _rng.randf_range(-0.3, 0.3)))
	var node := Node3D.new()
	node.name = "Carrier_" + sound
	add_child(node)
	node.position = pts[0]
	var e := loop_sound(sound, node, {"gain_db": gain_db})
	_carriers.append([node, pts, 1, speed, e])


# ---------------------------------------------------------------- the puzzle and the clown

func _silence(s: Dictionary) -> void:
	if s["done"]:
		return
	s["done"] = true
	(s["it"] as MemoryInteractable).enabled = false
	var l: OmniLight3D = s["light"]
	if is_instance_valid(l):
		l.create_tween().tween_property(l, "light_energy", 0.0, 1.5)
	match s["kind"]:
		"bell": play_sound("m6_bell_high", s["pos"], {"gain_db": -14.0, "pitch": 0.98})
		"music_box": play_sound("cw_toy_scrape", s["pos"], {"gain_db": -6.0})
		_: play_sound("m6_chime_low", s["pos"], {"gain_db": -16.0})
	silenced += 1
	match silenced:
		1:
			thought("One.", 1.8)
			get_tree().create_timer(4.0).timeout.connect(func():
				if is_inside_tree(): _clown(0))
		2:
			thought("Two. There's one more.", 2.5)
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_inside_tree(): _clown(1))
		3:
			_clown(2)
			get_tree().create_timer(5.0).timeout.connect(func():
				if is_inside_tree(): _open_exit())


## "Beep beep, Claire!" - far off, nearer, round the corner, then right behind her.
## Recording missing: the horn and the line as a subtitle.
func _clown(stage: int) -> void:
	if stage < clown_stage or stage > 3 or is_finished():
		return
	clown_stage = stage + 1
	var p := player()
	if p == null:
		return
	var here := _cell_of(p.global_position)
	var where: Vector3
	var gain := 0.0
	match stage:
		0:
			var dist := _distances(here)
			var far := here
			for c in dist:
				if dist[c] > dist[far]:
					far = c
			where = _center(far) + Vector3(0, 1.3, 0)
			gain = -4.0
		1:
			where = _center(_cell_at(here, 3, 4)) + Vector3(0, 1.3, 0)
			gain = -2.0
		2:
			where = _corner_spot(here)
		_:
			var back := p.head.global_transform.basis.z.normalized()
			where = p.head.global_position + back * 0.55 + Vector3(0, 0.05, 0)
			gain = 3.0
	var pitch: float = [1.0, 0.96, 1.04, 0.92][stage]
	play_sound("enc_clown_horn", where, {"gain_db": gain, "pitch": pitch})
	play_sound("enc_clown_horn", where, {"gain_db": gain - 1.0, "pitch": pitch * 1.02, "delay": 0.32})
	var lines := ["(far off) Beep beep, Claire!", "Beep beep... Claire!", "Beep-beep, Claire!", "Beep beep, Claire!"]
	_voice(lines[stage], 0.75)
	match stage:
		0:
			get_tree().create_timer(3.5).timeout.connect(func():
				if is_inside_tree(): thought("That's not a child.", 2.5))
		2:
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_inside_tree(): thought("Don't run. Don't run.", 2.5))
		3:
			var ad := AudioDirector.of(get_tree())
			if ad:
				ad.play_2d(AudioDirector.resolve("claire_gasp"), {"gain_db": 4.0, "delay": 0.5})
			# and then nothing at all
			fade_2d(_tone, -60.0, 0.3)
			fade_2d(_drone, -60.0, 0.3)
			for c in _carriers:
				if is_instance_valid(c[0]):
					(c[0] as Node).queue_free()
			_carriers.clear()


## A line that is not Claire's: a subtitle, after [param delay] seconds.
func _voice(text: String, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func():
		var mono := Monologue.of(get_tree()) if is_inside_tree() else null
		if mono and mono.subtitles:
			mono.subtitles.show_line(text, 2.8))


func _open_exit() -> void:
	if solved:
		return
	solved = true
	_follow_on = false
	_event_t = INF
	var door_pos := _door.global_position + Vector3(0.48, 1.0, 0)
	play_sound("door_creak_slow", door_pos, {"gain_db": 2.0})
	var tw := _door.create_tween()
	tw.tween_property(_door, "rotation:y", deg_to_rad(100.0), 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_exit_light.create_tween().tween_property(_exit_light, "light_energy", 1.4, 4.0)
	_exit.set_intensity(0.9)
	_exit.start_hum()
	# the noise drains away; her breathing settles
	fade_2d(_drone, -60.0, 6.0)
	if _tone:
		fade_2d(_tone, -4.0, 4.0)
	_breath = loop_2d("claire_breathing_heavy", -4.0, 0.5)
	fade_2d(_breath, -60.0, 12.0)
	get_tree().create_timer(2.6).timeout.connect(func():
		if is_inside_tree():
			thought("Light. There's light.", 3.0))


# ---------------------------------------------------------------- the core's hooks

func cleanup() -> void:
	var p := player()
	if p and _player_connected and p.footstep.is_connected(_on_footstep):
		p.footstep.disconnect(_on_footstep)
	_carriers.clear()
	super()


func force_outcome(outcome: MemoryResult.Outcome) -> void:
	if outcome == MemoryResult.Outcome.PASS:
		pass_memory({"items": context.setting("items", []), "grant_access": context.setting("grant", []),
			"recovered": context.setting("recovered", ["the_sound_room"])})
	else:
		finish(outcome)


func dev_phases() -> PackedStringArray:
	return PackedStringArray(["Whisper at the ear", "Children running", "Breathing round the corner",
		"Voices behind the wall", "Laugh, cut off", "Footsteps follow (on)", "Clown: far", "Clown: closer",
		"Clown: round the corner", "Clown: behind her", "Silence the next sound", "Open the exit",
		"Go to the exit"])


func dev_trigger(phase_name: String) -> void:
	var p := player()
	if p == null:
		return
	var here := _cell_of(p.global_position)
	match phase_name:
		"Whisper at the ear":
			play_sound("amb_whisper", p.head.global_transform * Vector3(0.32, 0, 0.05), {"gain_db": -3.0})
		"Children running":
			_carrier_path("enc_run_child", here, 1, 3, 3.4, 0.7, 0.0)
		"Breathing round the corner":
			_timed_loop("amb_breathing", _corner_spot(here), 5.0, 1.0)
		"Voices behind the wall":
			var b := _behind_wall(here)
			if b != Vector3.INF:
				_timed_loop("amb_whisper", b, 5.0, 0.5)
		"Laugh, cut off":
			_laugh_cut(_center(_cell_at(here, 1, 2)) + Vector3(0, 1.0, 0))
		"Footsteps follow (on)":
			_follow_on = true
			_follow_t = 40.0
		"Clown: far":
			clown_stage = 0
			_clown(0)
		"Clown: closer":
			clown_stage = 1
			_clown(1)
		"Clown: round the corner":
			clown_stage = 2
			_clown(2)
		"Clown: behind her":
			clown_stage = 3
			_clown(3)
		"Silence the next sound":
			for s in _signals:
				if not s["done"]:
					_silence(s)
					break
		"Open the exit":
			for s in _signals:
				s["done"] = true
			silenced = 3
			_open_exit()
		"Go to the exit":
			var ex := _center(Vector2i(size - 1, size - 1))
			p.global_position = ex + Vector3(0, 0, -0.3)
			p.set_yaw(0.0)
