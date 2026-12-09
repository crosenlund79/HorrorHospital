class_name EventContext
extends RefCounted
## The step vocabulary of scripted events. Every step is safe when its target or sound
## is missing (it does nothing and returns at once), so an encounter never stalls on a
## missing asset. Blocking steps are awaited ([code]await ctx.wait(2)[/code]); everything
## else returns immediately. [method all] runs steps simultaneously and waits for all.

var owner: Node


func _init(p_owner: Node) -> void:
	owner = p_owner


func tree() -> SceneTree:
	return owner.get_tree()


func audio() -> AudioDirector:
	return AudioDirector.of(tree())


func player() -> FirstPersonPlayer:
	return tree().get_first_node_in_group(&"player") as FirstPersonPlayer


## Player eye position.
func eye() -> Vector3:
	var p := player()
	if p == null:
		return Vector3.ZERO
	var cam := p.get_node_or_null("Head/Mount/Camera3D") as Node3D
	return cam.global_position if cam else p.global_position + Vector3.UP * 1.6


# ---------------------------------------------------------------- timing

func wait(seconds: float) -> void:
	if seconds > 0.0:
		await tree().create_timer(seconds).timeout


## Calls [param f] after [param seconds] without waiting for it (a delayed action).
func later(seconds: float, f: Callable) -> void:
	tree().create_timer(maxf(seconds, 0.0)).timeout.connect(func(): f.call())


class _Join:
	signal done
	var left := 0


## Runs every Callable at once (coroutines included) and returns when all have finished.
func all(steps: Array) -> void:
	var j := _Join.new()
	j.left = steps.size()
	if j.left == 0:
		return
	for f in steps:
		_run_joined(f, j)
	if j.left > 0:
		await j.done


func _run_joined(f: Callable, j: _Join) -> void:
	await f.call()
	j.left -= 1
	if j.left == 0:
		j.done.emit()


# ---------------------------------------------------------------- sound

func sound(name: String, where: Variant, opts := {}) -> SpatialEmitter:
	var ad := audio()
	return ad.play_at(name, where, opts) if ad else null


func loop(name: String, where: Variant, opts := {}) -> SpatialEmitter:
	var ad := audio()
	return ad.loop_at(name, where, opts) if ad else null


func release(e: SpatialEmitter, fade := 0.5) -> void:
	var ad := audio()
	if ad:
		ad.release(e, fade)


## A moving emitter with no visible source (see [method AudioDirector.travel]).
func travel(name: String, points: PackedVector3Array, speed: float, interval: float, opts := {}, linger := 2.0) -> Node3D:
	var ad := audio()
	return ad.travel(name, points, speed, interval, opts, linger) if ad else null


## Non-spatial layer (music, drones, "inside the head").
func layer(name: String, opts := {}) -> AudioStreamPlayer:
	var ad := audio()
	return ad.play_2d(name, opts) if ad else null


func stop_layer(p: AudioStreamPlayer, fade := 1.0) -> void:
	var ad := audio()
	if ad:
		ad.stop_2d(p, fade)


# ---------------------------------------------------------------- doors, lights, power

func door(name: String) -> Node:
	for d in tree().get_nodes_in_group(Door.GROUP):
		if d.name == name:
			return d
	for d in tree().get_nodes_in_group(&"locked_doors"):
		if d.name == name:
			return d
	return null


func open_door(name: String, seconds := -1.0) -> void:
	var d := door(name) as Door
	if d:
		d.open(-1.0, seconds)


func close_door(name: String, seconds := -1.0) -> void:
	var d := door(name) as Door
	if d:
		d.close(seconds)


func slam_door(name: String) -> void:
	var d := door(name) as Door
	if d:
		d.slam()


func lock_door(name: String, locked := true) -> void:
	var d := door(name) as Door
	if d:
		d.set_locked(locked)


func bulb(name: String) -> HangingBulb:
	for b in tree().get_nodes_in_group(HangingBulb.GROUP):
		if b.name == name:
			return b
	return null


func light(name: String, on: bool) -> void:
	var b := bulb(name)
	if b:
		b.set_switched(on)


func flicker(name: String, seconds := 1.5) -> void:
	var b := bulb(name)
	if b:
		b.flicker(seconds)


func power(on: bool) -> void:
	var g := PowerGrid.of(tree())
	if g:
		g.set_powered(on)


# ---------------------------------------------------------------- camera and vision

func look_at(point: Vector3, blend_in := 1.2) -> void:
	var p := player()
	if p:
		p.lock_look_at(point, blend_in)


func release_look(blend_out := 1.0) -> void:
	var p := player()
	if p:
		p.release_look(blend_out)


func freeze_player(frozen: bool) -> void:
	var p := player()
	if p:
		p.movement_enabled = not frozen


## Eases the camera sway to [param amount] (0..1) over [param seconds].
func sway_to(amount: float, seconds: float) -> void:
	var p := player()
	if p:
		p.create_tween().tween_property(p, "sway_amount", amount, maxf(seconds, 0.01))


## Eases the vision distortion (blur, double vision, warp; dulled hearing) to [param amount].
func distort_to(amount: float, seconds: float) -> void:
	var v := VisionDistortion.of(tree())
	if v:
		v.fade_to(amount, seconds)


## Operation 014: eases how clear the centre of a distorted view stays (0 .. 1).
func focus_to(amount: float, seconds: float) -> void:
	var v := VisionDistortion.of(tree())
	if v:
		v.focus_to(amount, seconds)


# ---------------------------------------------------------------- entities

## The mannequin of [param variant] ("male", "female", "child"), or null.
func mannequin(variant: String) -> Node:
	for m in tree().get_nodes_in_group(&"mannequins"):
		if String(m.get("variant")) == variant and not bool(m.get("fixture")):
			return m
	return null


## The roaming mannequins (fixtures, placed for good by a script, are left out).
func mannequins() -> Array:
	return tree().get_nodes_in_group(&"mannequins").filter(func(m): return not bool(m.get("fixture")))


## Takes [param m] out of its ordinary behaviour (it stays wherever it is until moved).
func override(m: Node, on := true) -> void:
	if m:
		m.call("set_scripted", on)


## Puts [param m] at [param pos] facing [param yaw_deg] in [param pose] (instantly; call it
## while the spot is unseen).
func relocate(m: Node, pos: Vector3, yaw_deg: float, pose := "stand") -> void:
	if m:
		m.call("place_scripted", pos, deg_to_rad(yaw_deg), pose)


func pose(m: Node, pose_name: String, seconds := 0.0) -> void:
	if m:
		m.call("pose_scripted", pose_name, seconds)


## Moves one body part (a rig joint name) to [param euler_deg] over [param seconds].
func move_part(m: Node, joint: String, euler_deg: Vector3, seconds := 0.6) -> void:
	if m:
		m.call("move_part", joint, euler_deg, seconds)


func collapse(m: Node, push := Vector3.ZERO) -> void:
	if m:
		m.call("collapse", push)


## Detaches the head (given [param velocity] in m/s); returns its rigid body (or null).
func detach_head(m: Node, velocity := Vector3.ZERO) -> RigidBody3D:
	return m.call("detach_head", velocity) as RigidBody3D if m else null


# ---------------------------------------------------------------- observation

## True when the player directly sees any of [param points] (walls and doors block the
## view; the view is widened for peripheral vision as for the mannequins).
func is_seen(points: PackedVector3Array, extra_margin_deg := 6.0) -> bool:
	var vp := owner.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return false
	var half := Visibility.half_fov(cam, vp.get_visible_rect().size.aspect())
	var ex: Array[RID] = []
	var p := player()
	if p:
		ex.append(p.get_rid())
	for m in mannequins():
		var b := m.get_node_or_null("Body") as CollisionObject3D
		if b:
			ex.append(b.get_rid())
	return Visibility.any_directly_seen(owner.get_world_3d().direct_space_state, cam.global_transform, half,
			deg_to_rad(Visibility.PERIPHERAL_MARGIN_DEG + extra_margin_deg), points, ex)


## Waits until none of [param points] is seen (or [param timeout] seconds pass). Returns
## true when they became unseen.
func wait_unseen(points: PackedVector3Array, timeout := 60.0) -> bool:
	var t := 0.0
	while is_seen(points):
		if t >= timeout:
			return false
		await wait(0.2)
		t += 0.2
	return true


## Waits until the player is within [param radius] (horizontally) of any of [param points].
func wait_near(points: PackedVector3Array, radius: float) -> void:
	while true:
		var p := player()
		if p:
			for q in points:
				if Vector2(q.x - p.global_position.x, q.z - p.global_position.z).length() <= radius:
					return
		await wait(0.1)
