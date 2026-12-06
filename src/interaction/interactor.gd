class_name Interactor
extends Node3D
## E-key interaction from the player's view: a ray from the camera that walls block.
## The first hit's collider, or its nearest ancestor with an interact(by) method, is used.
##
## What E would act on is marked, restrained (A1): small parts (a door's handle, a pull
## cord, a lever, a button) get a faint warm rim; large ones (a door leaf, a crib) only a
## hairline outline beyond their silhouette, never a lit surface. An interactable may say
## which of its meshes are which with highlight_parts() -> {"glow": [...], "outline": [...],
## "focus": {mesh: [point, radius]}}; otherwise small meshes glow and large ones are
## outlined. A small prompt names the action (interaction_prompt() -> String) with the
## button of the active device ([InteractionPrompt], A6).

const INTERACT_LAYER := 1 << 2       # physics layer 3: interaction-only colliders
const RANGE := 2.1
const HIGHLIGHT_SHADER := preload("res://src/interaction/highlight.gdshader")
const OUTLINE_SHADER := preload("res://src/interaction/highlight_outline.gdshader")
const HIGHLIGHT_FADE := 0.25
## Meshes longer than this (m) are outlined rather than lit.
const OUTLINE_ABOVE := 0.55

signal interacted(target: Node)
signal target_changed(target: Node)

@export var camera_path: NodePath
var enabled := true
var _camera: Camera3D
var _last_hit := Vector3.ZERO
## Highlight what E would act on (unobstructed, within range).
var highlight := true
var _highlighted: Node
var _mats: Array[ShaderMaterial] = []
var _highlight_meshes: Array[MeshInstance3D] = []
var _strength := 0.0
var prompt: InteractionPrompt
var _glyphs: InputGlyphs


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D
	prompt = InteractionPrompt.new()
	prompt.name = "Prompt"
	add_child(prompt)
	_glyphs = InputGlyphs.new()
	_glyphs.name = "InputGlyphs"
	add_child(_glyphs)


func _process(delta: float) -> void:
	var target: Node = null
	if highlight and enabled and _player_free():
		target = find_target()
	if target != _highlighted:
		# fade the old one out quickly, then switch
		_strength = maxf(_strength - delta / (HIGHLIGHT_FADE * 0.5), 0.0)
		if _strength <= 0.0 or not is_instance_valid(_highlighted):
			_set_highlight(target)
	else:
		_strength = minf(_strength + delta / HIGHLIGHT_FADE, 1.0) if target else 0.0
	var k := smoothstep(0.0, 1.0, _strength)
	for m in _mats:
		m.set_shader_parameter("strength", k)
	if prompt:
		prompt.show_prompt(prompt_for(target) if target != null and target == _highlighted else "")


## The interactable currently highlighted (null if none).
func highlighted() -> Node:
	return _highlighted if is_instance_valid(_highlighted) else null


## The prompt text for [param target] ("Open door"...).
static func prompt_for(target: Node) -> String:
	if target == null:
		return ""
	if target.has_method("interaction_prompt"):
		return String(target.call("interaction_prompt"))
	return "Interact"


func _player_free() -> bool:
	var by: Node = owner if owner else get_parent()
	return by == null or by.get("movement_enabled") != false


func _set_highlight(target: Node) -> void:
	for m in _highlight_meshes:
		if is_instance_valid(m) and _mats.has(m.material_overlay):
			m.material_overlay = null
	_highlight_meshes.clear()
	_mats.clear()
	_highlighted = target
	_strength = 0.0
	target_changed.emit(target)
	if target == null:
		return
	var parts := highlight_parts_of(target)
	var focus: Dictionary = parts.get("focus", {})
	for mi in parts.get("glow", []):
		var m := mi as MeshInstance3D
		if m == null or not m.visible or m.material_overlay != null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = HIGHLIGHT_SHADER
		if focus.has(m):
			mat.set_shader_parameter("focus", focus[m][0])
			mat.set_shader_parameter("focus_radius", float(focus[m][1]))
		_attach(m, mat)
	for mi in parts.get("outline", []):
		var m := mi as MeshInstance3D
		if m == null or not m.visible or m.material_overlay != null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = OUTLINE_SHADER
		var a := m.get_aabb()
		mat.set_shader_parameter("box_centre", a.get_center())
		mat.set_shader_parameter("box_half", a.size * 0.5)
		_attach(m, mat)


func _attach(m: MeshInstance3D, mat: ShaderMaterial) -> void:
	m.material_overlay = mat
	_mats.append(mat)
	_highlight_meshes.append(m)


## Which meshes of [param target] are lit and which outlined.
static func highlight_parts_of(target: Node) -> Dictionary:
	if target.has_method("highlight_parts"):
		return target.call("highlight_parts")
	var glow: Array = []
	var outline: Array = []
	var meshes := target.find_children("*", "MeshInstance3D", true, false)
	if target is MeshInstance3D:
		meshes.append(target)
	for m in meshes:
		var a := (m as MeshInstance3D).get_aabb()
		var longest := maxf(a.size.x, maxf(a.size.y, a.size.z))
		if longest > OUTLINE_ABOVE:
			outline.append(m)
		else:
			glow.append(m)
	return {"glow": glow, "outline": outline}


func _unhandled_input(event: InputEvent) -> void:
	if enabled and event.is_action_pressed("interact"):
		try_interact()


## Interacts with what the player is looking at, at once; returns the target or null.
func try_interact() -> Node:
	var target := find_target()
	if target == null:
		return null
	var by: Node = owner if owner else get_parent()
	target.call("interact", by)
	interacted.emit(target)
	return target


func find_target() -> Node:
	var cam := _camera if _camera else get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.global_position
	var to := from - cam.global_basis.z * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, HospitalRoom.WORLD_LAYER | INTERACT_LAYER)
	q.collide_with_areas = true
	var body := get_parent()
	var exclude: Array[RID] = []
	if body is CollisionObject3D:
		exclude.append((body as CollisionObject3D).get_rid())
	q.exclude = exclude
	var space := get_world_3d().direct_space_state
	# Furniture uses coarse box colliders (a bed's box reaches its headboard and is
	# mostly air); the ray looks past up to two of them, never past walls or doors.
	# (Operation 005: the reposed doll lies inside its bed's box.)
	for i in 3:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var target := interactive_of(hit["collider"])
		if target != null or String((hit["collider"] as Node).name) != "PropCollision" or i == 2:
			_last_hit = hit["position"]
			return target
		exclude.append((hit["collider"] as CollisionObject3D).get_rid())
		q.exclude = exclude
	return null


static func interactive_of(n: Object) -> Node:
	var node := n as Node
	while node != null:
		if node.has_method("interact"):
			return node
		node = node.get_parent()
	return null


## An interaction-only box collider (does not block sight or movement).
static func make_zone(parent: Node3D, size: Vector3, centre: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "InteractZone"
	body.collision_layer = INTERACT_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = centre
	body.add_child(cs)
	parent.add_child(body)
	return body
