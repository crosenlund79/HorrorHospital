class_name Elevator
extends Node3D
## Operation 005: the period bed lift behind the linen-room door at the ward corridor's
## east end. The ward is floor 3, the basement floor -1 (4 storeys, 14.4 m, below).
##
## The car really travels down its shaft in the same scene, slowly (about 30 s), and
## carries the player with it; its motor, rattle and doors are positional sounds on the
## car. Mechanical doors: two landing leaves and two car leaves slide apart together.
## Analogue floor dials (in the car and over each landing) follow the car's height.
## On floor 3 only "-1" works, in the basement only "3" (the other buttons are dead).
## The flickering lamp in the car can die (power failure); the lighter still works.
##
## While the doors are shut, the level the car is leaving is hidden (and the ward's
## mannequins and creatures paused) so only one level is ever rendered.
##
## By chance during a descent (80% the first time, 15% later) the car halts between
## floors and the [ElevatorHandsEncounter] runs (it is a child named ElevatorHands).

signal departed(floor: int)
signal arrived(floor: int)
## Operation 011: the car has started moving; [param halting] is true when the black
## hands encounter will stop it on the way (nothing else may run on that journey).
signal journey_started(target: int, with_player: bool, halting: bool)

const GROUP := &"elevator"
const FLOOR_Y := {3: 0.0, -1: -14.4}
const STOREY := 3.6
const DIAL_ANGLES := {-1: -62.5, 0: -37.5, 1: -12.5, 2: 12.5, 3: 37.5, 4: 62.5}
const SPEED := 0.48
const ACCEL := 0.3
const DOOR_SECONDS := 2.6
const CAR_DOOR_TRAVEL := 0.6
const LANDING_DOOR_TRAVEL := 0.66
## Car floor height at which the hands stop it (level with the dark opening in the shaft).
const HALT_Y := -7.2
const FIRST_CHANCE := 0.8
const LATER_CHANCE := 0.15
const LAMP_ENERGY := 1.15
## Car interior (local to the car) for "is the player inside".
const INSIDE := AABB(Vector3(-0.92, -0.3, 0.4), Vector3(1.84, 2.7, 2.64))

## Nodes (relative to the scene root) hidden while the car is in the basement.
@export var ward_nodes: PackedStringArray = ["Room", "Creatures", "Encounters"]
@export var basement_path: NodePath = ^"../Basement"

var floor := 3
var busy := false
var moving := false
var power := true
var descents := 0
## Tests: forces (1) or forbids (0) the hands encounter; < 0 uses the chances.
var hands_chance_override := -1.0
var car: Node3D
var lamp: OmniLight3D
var buttons: Array[ElevatorButton] = []
var hands: ElevatorHandsEncounter
## Operation 011: while above 0 the doors stay shut on arrival (the red candles).
var hold_doors := 0

var _car_doors: Array[Node3D] = []
var _car_door_x: Array[float] = []
var _landing_doors := {}     # floor -> [Node3D, Node3D]
var _landing_door_x := {}
var _needles: Array[Node3D] = []
var _needle_sign: Array[float] = []
var _needle_angle := 37.5
var _glass_mat: StandardMaterial3D
var _machine: Node3D
var _motor: SpatialEmitter
var _rattle: SpatialEmitter
var _velocity := 0.0
var _target_y := 0.0
var _car_y := 0.0
var _judder_t := 0.0
var _flicker := 1.0
var _flicker_t := 0.0
var _lamp_level := 1.0
var _door_open := 0.0
var _rng := RandomNumberGenerator.new()
var _dead_presses := 0


static func of(tree: SceneTree) -> Elevator:
	return tree.get_first_node_in_group(GROUP) as Elevator if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	process_physics_priority = -20     # before the player moves
	car = $Car
	_car_y = car.position.y
	_target_y = _car_y
	for side in ["L", "R"]:
		var d := car.find_child("none__CarDoor" + side, true, false) as Node3D
		_car_doors.append(d)
		_car_door_x.append(d.position.x if d else 0.0)
	for pair in [[3, $LandingWard], [-1, $LandingBasement]]:
		var f: int = pair[0]
		var landing: Node3D = pair[1]
		var leaves: Array[Node3D] = []
		var xs: Array[float] = []
		for side in ["L", "R"]:
			var d := landing.find_child("metal__LandingDoor" + side, true, false) as Node3D
			leaves.append(d)
			xs.append(d.position.x if d else 0.0)
		_landing_doors[f] = leaves
		_landing_door_x[f] = xs
		var n := landing.find_child("none__LandingNeedle", true, false) as Node3D
		if n:
			_needles.append(n)
			_needle_sign.append(1.0)
		var call := landing.find_child("none__CallButton", true, false) as Node3D
		if call:
			var cb := ElevatorButton.wrap(call, "call", Vector3(0, 0, 1), f)
			_add_button(cb)
			_light_call_button(cb)
			_landing_proxy(landing, leaves, cb)
	var cn := car.find_child("none__CarNeedle", true, false) as Node3D
	if cn:
		_needles.append(cn)
		_needle_sign.append(-1.0)
	for label in ["4", "3", "2", "1", "0", "m1", "Alarm", "Stop"]:
		var m := car.find_child("none__Btn_" + label, true, false) as Node3D
		if m:
			_add_button(ElevatorButton.wrap(m, label, Vector3(1, 0, 0)))
	_size_button_zones()
	_setup_lamp()
	_machine = Node3D.new()
	_machine.name = "Machine"
	_machine.position = Vector3(0.0, 2.6, 1.7)
	car.add_child(_machine)
	hands = get_node_or_null("ElevatorHands") as ElevatorHandsEncounter
	_set_needles(_car_y, true)
	_show_level.call_deferred(3)


## A5: each car button's hit box fills the space to its neighbours on the panel (a hair
## short of touching), and most of the plate's width; the landing call buttons get a
## generous square. Adjacent boxes never overlap, so moving the aim from one button to
## the next changes the target exactly once, at the midpoint between them.
func _size_button_zones() -> void:
	var car_buttons: Array[ElevatorButton] = []
	for b in buttons:
		if b.label == "call":
			b.set_zone_size(Vector3(0.12, 0.12, 0.05))
		else:
			car_buttons.append(b)
	for b in car_buttons:
		var y := b.global_position.y
		var gap := 0.2
		for o in car_buttons:
			if o != b:
				gap = minf(gap, absf(o.global_position.y - y))
		var h := clampf(gap - 0.003, 0.03, 0.11)
		# the panel faces -X: the box is shallow in X, tall in Y, wide along the plate (Z)
		b.set_zone_size(Vector3(0.05, h, 0.15))


## Operation 014: E on the shut landing doors calls the lift, as the call button does: a
## player who walks up to the lift tries its doors first (the small call button on the
## frame was easily missed in the dark, which left the lift unusable).
func _landing_proxy(landing: Node3D, leaves: Array[Node3D], call: ElevatorButton) -> void:
	var box := AABB()
	for d in leaves:
		if d == null:
			continue
		for mi in d.find_children("*", "MeshInstance3D", true, false) + ([d] if d is MeshInstance3D else []):
			var b: AABB = (landing.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.size == Vector3.ZERO:
		return
	var proxy := LandingDoors.new()
	proxy.name = "LandingDoors"
	proxy.call_button = call
	proxy.elevator = self
	proxy.leaves = leaves
	landing.add_child(proxy)
	# just in front of the leaves (on the corridor's side), the height of a hand to a chest
	var zone := Interactor.make_zone(proxy, Vector3(box.size.x, box.size.y * 0.9, 0.06),
			Vector3(box.get_center().x, box.position.y + box.size.y * 0.47, box.position.z - 0.04))
	proxy.zone = zone


## Operation 014: the call button's lamp: a faint amber glow in the dark at each landing,
## so the lift can be found at all (its doors are dark steel in an unlit alcove).
func _light_call_button(b: ElevatorButton) -> void:
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var base := m.get_active_material(0)
		var mat := (base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.55, 0.22)
		mat.emission_energy_multiplier = 1.6
		m.material_override = mat
	var glow := OmniLight3D.new()
	glow.name = "CallLamp"
	glow.position = Vector3(0, 0, 0.05)
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 0.18
	glow.omni_range = 1.6
	glow.omni_attenuation = 1.6
	glow.light_specular = 0.2
	glow.shadow_enabled = false
	b.add_child(glow)


## The shut landing doors as a stand-in for the call button (see [method _landing_proxy]).
class LandingDoors extends Node3D:
	var call_button: ElevatorButton
	var elevator: Elevator
	var leaves: Array[Node3D] = []
	var zone: StaticBody3D

	func _physics_process(_delta: float) -> void:
		# out of the way (for aiming into the car) while the doors stand open here
		if zone and elevator:
			var here := elevator.floor == call_button.landing_floor and not elevator.moving
			zone.collision_layer = 0 if (here and elevator._door_open > 0.1) else Interactor.INTERACT_LAYER

	func interaction_prompt() -> String:
		return call_button.interaction_prompt()

	func highlight_parts() -> Dictionary:
		var parts := call_button.highlight_parts()
		var outline: Array = []
		for d in leaves:
			if d:
				outline.append_array(d.find_children("*", "MeshInstance3D", true, false))
				if d is MeshInstance3D:
					outline.append(d)
		return {"glow": parts.get("glow", []), "outline": outline}

	func interact(by: Node) -> void:
		call_button.interact(by)


func _add_button(b: ElevatorButton) -> void:
	buttons.append(b)
	b.pressed.connect(_on_button)


func _setup_lamp() -> void:
	lamp = OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(0.0, 2.1, 1.7)
	lamp.light_color = Color(1.0, 0.76, 0.5)
	lamp.light_energy = LAMP_ENERGY
	lamp.omni_range = 4.2
	lamp.omni_attenuation = 1.4
	lamp.shadow_enabled = true
	lamp.light_size = 0.06
	car.add_child(lamp)
	var glass := car.find_child("none__CarLampGlass", true, false) as MeshInstance3D
	if glass:
		var base := glass.get_active_material(0)
		_glass_mat = (base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
		_glass_mat.emission_enabled = true
		_glass_mat.emission = Color(1.0, 0.72, 0.42)
		glass.material_override = _glass_mat


# ---------------------------------------------------------------- buttons

func _on_button(b: ElevatorButton) -> void:
	if b.label == "call":
		if busy or moving:
			return
		if b.landing_floor == floor:
			if _door_open < 0.5:
				_open_doors()
		else:
			travel(b.landing_floor, false)
		return
	var target := -99
	if b.label == "m1" and floor == 3:
		target = -1
	elif b.label == "3" and floor == -1:
		target = 3
	if target == -99 or busy or moving or not player_inside():
		if b.label not in ["Alarm", "Stop"] and not (b.label == "3" and floor == 3) and not (b.label == "m1" and floor == -1):
			_dead_presses += 1
			var mono := Monologue.of(get_tree())
			if mono and floor == 3:
				mono.cue("elevator_dead_button")
		return
	travel(target)


func player_inside() -> bool:
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return false
	return INSIDE.has_point(car.to_local(p.global_position))


# ---------------------------------------------------------------- doors

func _open_doors() -> void:
	busy = true
	await doors(true)
	busy = false


## Opens or closes the car doors and the landing doors at the current floor.
func doors(open: bool, seconds := DOOR_SECONDS) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("elev_door_open" if open else "elev_door_close", car.to_global(Vector3(0, 1.4, 0.3)))
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_set_doors, _door_open, 1.0 if open else 0.0, seconds)
	await tw.finished


func _set_doors(t: float) -> void:
	_door_open = t
	set_car_doors(t * CAR_DOOR_TRAVEL)
	var leaves: Array = _landing_doors.get(floor, [])
	var xs: Array = _landing_door_x.get(floor, [])
	for i in leaves.size():
		if leaves[i]:
			(leaves[i] as Node3D).position.x = xs[i] + (-1.0 if i == 0 else 1.0) * t * LANDING_DOOR_TRAVEL


## Slides the car doors apart by [param gap_each] metres each (used by the encounter).
func set_car_doors(gap_each: float) -> void:
	for i in _car_doors.size():
		if _car_doors[i]:
			_car_doors[i].position.x = _car_door_x[i] + (-1.0 if i == 0 else 1.0) * gap_each


func doors_open() -> bool:
	return _door_open > 0.99


# ---------------------------------------------------------------- travel

## Sends the car to [param target]. With [param with_player] the hands may appear.
func travel(target: int, with_player := true) -> void:
	if busy or moving or target == floor or not FLOOR_Y.has(target):
		return
	busy = true
	if _door_open > 0.0:
		await doors(false)
	await get_tree().create_timer(0.7, false).timeout
	var descending := target < floor
	if descending and with_player:
		descents += 1
	departed.emit(floor)
	var mono := Monologue.of(get_tree())
	if mono and with_player:
		mono.cue("elevator_descending" if descending else "elevator_ascending")
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at("elev_start", _machine)
	await get_tree().create_timer(1.1, false).timeout
	_start_loops()
	var halt := descending and with_player and _roll_hands()
	journey_started.emit(target, with_player, halt and hands != null)
	if halt and hands:
		await move_to(HALT_Y, true)
		await hands.run_in(self)
		_start_loops()
	await move_to(FLOOR_Y[target])
	_stop_loops()
	if ad:
		ad.play_at("elev_stop", _machine)
	if with_player:
		Rumble.pulse(0.15, 0.3, 0.25)
	floor = target
	_show_level(target)
	await get_tree().create_timer(0.9, false).timeout
	while hold_doors > 0 and is_inside_tree():
		await get_tree().process_frame
	if ad:
		ad.play_at("elev_bell", car.to_global(Vector3(0.0, 2.2, 0.5)))
	arrived.emit(target)
	await get_tree().create_timer(0.5, false).timeout
	await doors(true)
	busy = false


func _roll_hands() -> bool:
	if hands_chance_override >= 0.0:
		return _rng.randf() < hands_chance_override
	return _rng.randf() < (FIRST_CHANCE if descents <= 1 else LATER_CHANCE)


## Moves the car floor to [param y]; with [param violent] it stops dead on arrival.
func move_to(y: float, violent := false) -> void:
	_target_y = y
	moving = true
	_violent = violent
	while is_inside_tree() and moving:
		await get_tree().physics_frame


var _violent := false
var _rumble_t := 0.0


func _physics_process(delta: float) -> void:
	var y := _car_y
	if moving:
		var dist := _target_y - y
		var dir := signf(dist)
		var stop_dist := (_velocity * _velocity) / (2.0 * ACCEL)
		var want := SPEED * dir
		if not _violent and absf(dist) <= stop_dist + 0.002:
			want = 0.0
		_velocity = move_toward(_velocity, want, ACCEL * delta)
		var step := _velocity * delta
		if absf(step) >= absf(dist) or (absf(dist) < 0.004 and absf(_velocity) < 0.02):
			step = dist
			_velocity = 0.0
			moving = false
		y += step
	_judder_t += delta
	var judder := 0.0
	if moving:
		judder = (sin(_judder_t * 43.0) * 0.6 + sin(_judder_t * 17.3) * 0.4) * 0.0012 * clampf(absf(_velocity) / SPEED, 0.0, 1.0)
	var new_y := y + judder
	var dy := new_y - car.position.y
	if dy != 0.0:
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		var inside := p != null and INSIDE.has_point(car.to_local(p.global_position))
		car.position.y = new_y
		if inside:
			p.global_position.y += dy
	_car_y = y
	_set_needles(_car_y, false, delta)
	_update_loops()
	# a faint motor hum through the controller while the car travels with the player in it
	if moving and absf(_velocity) > 0.05:
		_rumble_t -= delta
		if _rumble_t <= 0.0:
			_rumble_t = 0.25
			if player_inside():
				var k := clampf(absf(_velocity) / SPEED, 0.0, 1.0)
				Rumble.pulse(0.05 * k, 0.07 * k + _rng.randf() * 0.02, 0.3)


func _process(delta: float) -> void:
	# the lamp: a steady glow with the odd stutter, more while the car moves
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		_flicker_t = _rng.randf_range(0.04, 0.12)
		var chance := 0.035 if moving else 0.008
		_flicker = _rng.randf_range(0.25, 0.7) if _rng.randf() < chance else lerpf(_flicker, 1.0, 0.6)
	var target := _lamp_level * _flicker if power else 0.0
	lamp.light_energy = move_toward(lamp.light_energy, LAMP_ENERGY * target, delta * 25.0)
	if _glass_mat:
		_glass_mat.emission_energy_multiplier = 3.0 * lamp.light_energy / LAMP_ENERGY


## Kills (false) or restores (true) the car's power: lamp and dials.
func set_power(on: bool) -> void:
	power = on


func _set_needles(y: float, snap: bool, delta := 0.0) -> void:
	var f := 3.0 + y / STOREY
	var angle := -62.5 + 25.0 * (f + 1.0)
	_needle_angle = angle if snap else lerpf(_needle_angle, angle, 1.0 - exp(-delta * 4.0))
	for i in _needles.size():
		_needles[i].rotation.z = _needle_sign[i] * deg_to_rad(_needle_angle)


## Dial angle (degrees) for a floor, as printed on the dial texture.
static func dial_angle(f: int) -> float:
	return DIAL_ANGLES.get(f, 0.0)


func car_floor_y() -> float:
	return _car_y


# ---------------------------------------------------------------- sound

func _start_loops() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad == null:
		return
	if _motor == null:
		_motor = ad.loop_at("elev_motor_loop", _machine, {"fade_in": 1.5})
	if _rattle == null:
		_rattle = ad.loop_at("elev_rattle_loop", car, {"fade_in": 2.0})


func _stop_loops() -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.release(_motor, 1.2)
		ad.release(_rattle, 0.8)
	_motor = null
	_rattle = null


func _update_loops() -> void:
	var k := clampf(absf(_velocity) / SPEED, 0.0, 1.0)
	if _motor and is_instance_valid(_motor):
		_motor.pitch_scale = 0.85 + 0.15 * k
	if _rattle and is_instance_valid(_rattle):
		_rattle.pitch_scale = 0.9 + 0.1 * k


# ---------------------------------------------------------------- levels

## Shows the level at [param f] and hides the other (called while the doors are shut).
func _show_level(f: int) -> void:
	var root := get_parent()
	var bsm := get_node_or_null(basement_path) as Node3D
	var in_basement := f == -1
	if bsm:
		bsm.visible = in_basement
	for path in ward_nodes:
		var n := root.get_node_or_null(NodePath(path)) as Node3D
		if n:
			n.visible = not in_basement
			if path != "Room":   # the ward's storm keeps sounding, far overhead
				n.process_mode = Node.PROCESS_MODE_DISABLED if in_basement else Node.PROCESS_MODE_INHERIT
	for m in get_tree().get_nodes_in_group(&"mannequins"):
		(m as Node).process_mode = Node.PROCESS_MODE_DISABLED if in_basement else Node.PROCESS_MODE_INHERIT
		(m as Node3D).visible = not in_basement
