class_name HospitalRoom
extends Node3D
## Wires the hospital interior (the Operation 001 ward): Steam Audio acoustic geometry,
## static collision for walking and line-of-sight tests, the wet window panes and user
## texture overrides.
##
## Meshes exported by tools/blender/build_ward.py are named "<acoustic>__<Name>";
## <acoustic> selects res://assets/acoustics/<acoustic>.tres ("none" = not acoustic).
## Small detail meshes are left out of the acoustic scene (ACOUSTIC_SKIP, prefix match)
## to keep ray tracing cheap, and out of collision (COLLISION_SKIP).

const ACOUSTICS_DIR := "res://assets/acoustics/"
const GEOMETRY_CLASS := "ResonanceGeometry"
const ACOUSTIC_SKIP: PackedStringArray = [
	"Skirting", "DoorHardware", "Pipes", "Sill", "BathChrome", "RoomAChrome", "Slab",
]
const COLLISION_SKIP: PackedStringArray = [
	"Skirting", "DoorHardware", "Pipes", "BathChrome", "RoomAChrome", "Papers", "PlasterChunks", "Slab",
]
## Physics layer of the static world (walls, doors, furniture). Line-of-sight rays use it.
const WORLD_LAYER := 1
## Render layer of the window panes; the exterior sky fill excludes it so the glass
## shows only lightning and room reflections, not a hot spot of the fill light.
const GLASS_LAYER := 2
const GLASS_SHADER := preload("res://src/environment/rain_glass.gdshader")

## Extra (non-Blender) meshes and their acoustic material, e.g. imported furniture:
## node name (or its parent's name) -> acoustic material name.
@export var extra_acoustics: Dictionary = {}
## Root nodes of imported props that get a box collider from their mesh bounds.
@export var collide_props: Array[NodePath] = []
## Operation 014: low props lying on the floor that she walks over (a mattress): no
## collision at all (a 20 cm step stops a walking capsule dead).
@export var walk_over: Array[NodePath] = []

var acoustic_meshes: Array[MeshInstance3D] = []
var panes: Array[MeshInstance3D] = []
var colliders: Array[CollisionObject3D] = []


func _ready() -> void:
	_setup_glass()
	_setup_acoustics()
	_setup_collision()
	TextureOverrides.apply(self, AssetResolver.shared())


func _setup_glass() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	var i := 0
	for mi in _find_meshes(self):
		if mi.name.begins_with("glass__"):
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = GLASS_LAYER
			mi.set_instance_shader_parameter("seed", 3.7 * float(i + 1))
			mi.set_instance_shader_parameter("pane_size_m", pane_size(mi))
			mi.set_instance_shader_parameter("frost", 1.0 if String(mi.name).contains("Frosted") else 0.0)
			panes.append(mi)
			i += 1


## Visible pane size in metres (width along the wall, height), from the mesh bounds.
static func pane_size(mi: MeshInstance3D) -> Vector2:
	var s := mi.get_aabb().size
	return Vector2(maxf(s.x, s.z), s.y)


func _setup_acoustics() -> void:
	if not ClassDB.class_exists(GEOMETRY_CLASS):
		push_warning("HospitalRoom: Steam Audio (Nexus Resonance) not loaded; no acoustic geometry.")
		return
	for mi in _find_meshes(self):
		var acoustic := ""
		var parts := String(mi.name).split("__")
		if parts.size() == 2 and parts[0] != "none" and not _skipped(parts[1], ACOUSTIC_SKIP):
			acoustic = parts[0]
		for key in extra_acoustics:
			if String(mi.name) == String(key) or _has_ancestor_named(mi, String(key)):
				acoustic = extra_acoustics[key]
		if acoustic == "":
			continue
		var path := ACOUSTICS_DIR + acoustic + ".tres"
		if not ResourceLoader.exists(path):
			push_warning("HospitalRoom: unknown acoustic material '%s' on %s" % [acoustic, mi.name])
			continue
		var geo: Node3D = ClassDB.instantiate(GEOMETRY_CLASS)
		geo.name = "Acoustic"
		geo.set("material", load(path))
		SteamAudioLifecycle.attach(mi, geo)
		acoustic_meshes.append(mi)


## Static collision: exact (trimesh) for the building, boxes for imported props.
func _setup_collision() -> void:
	var flat: Array[Node] = []
	for path in walk_over:
		var n := get_node_or_null(path)
		if n:
			flat.append(n)
	for mi in _find_meshes(self):
		var parts := String(mi.name).split("__")
		if parts.size() != 2 or parts[0] == "glass" or _skipped(parts[1], COLLISION_SKIP):
			continue
		if flat.any(func(n: Node): return n == mi or n.is_ancestor_of(mi)):
			continue
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = mi.mesh.create_trimesh_shape()
		body.add_child(shape)
		mi.add_child(body)
		colliders.append(body)
	for path in collide_props:
		var root := get_node_or_null(path) as Node3D
		if root == null:
			continue
		var box := _local_bounds(root)
		if box.size == Vector3.ZERO:
			continue
		var body := StaticBody3D.new()
		body.name = "PropCollision"
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box.size
		shape.shape = bs
		shape.position = box.get_center()
		body.add_child(shape)
		root.add_child(body)
		colliders.append(body)


## Merged mesh bounds of a prop in its own local space.
static func _local_bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for mi in _find_meshes(root):
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _skipped(name: String, list: PackedStringArray) -> bool:
	for s in list:
		if name.begins_with(s):
			return true
	return false


static func _has_ancestor_named(n: Node, key: String) -> bool:
	var p := n.get_parent()
	while p != null:
		if String(p.name) == key:
			return true
		p = p.get_parent()
	return false


static func _find_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_find_meshes(c))
	return out
