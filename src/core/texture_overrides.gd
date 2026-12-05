class_name TextureOverrides
extends RefCounted
## Applies user graphics overrides to materials (standard and shader materials) that
## reference template_ textures.
##
## Materials keep referencing their packaged template_<name> textures; at startup this
## walks a subtree and swaps any texture whose logical name has a PNG override in
## custom/graphics/. Runs once (no hot reload).

const TEXTURE_PARAMS: Array[StringName] = [
	&"albedo_texture", &"normal_texture", &"orm_texture", &"roughness_texture",
	&"metallic_texture", &"emission_texture", &"ao_texture",
]


static func apply(root: Node, resolver: AssetResolver) -> int:
	var dir := resolver.override_root.path_join("graphics")
	if not DirAccess.dir_exists_absolute(dir):
		return 0
	var swapped := 0
	var seen: Dictionary = {}
	for node in _meshes(root):
		var mi := node as MeshInstance3D
		var count := mi.get_surface_override_material_count()
		for i in range(count):
			var mat := mi.get_active_material(i)
			if mat == null or seen.has(mat):
				continue
			seen[mat] = true
			swapped += _apply_material(mat, resolver)
	return swapped


static func _apply_material(mat: Material, resolver: AssetResolver) -> int:
	var swapped := 0
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var sm := mat as ShaderMaterial
		for u in sm.shader.get_shader_uniform_list():
			var value: Variant = sm.get_shader_parameter(u["name"])
			if not (value is Texture2D):
				continue
			var tex := value as Texture2D
			var logical := AssetResolver.logical_name_from_path(tex.resource_path)
			if logical == "":
				continue
			var override := resolver.get_texture_override(logical)
			if override != null:
				sm.set_shader_parameter(u["name"], override)
				swapped += 1
	if mat is BaseMaterial3D:
		for param in TEXTURE_PARAMS:
			if not param in mat:
				continue
			var tex: Texture2D = mat.get(param)
			if tex == null:
				continue
			var logical := AssetResolver.logical_name_from_path(tex.resource_path)
			if logical == "":
				continue
			var override := resolver.get_texture_override(logical)
			if override != null:
				mat.set(param, override)
				swapped += 1
	return swapped


static func _meshes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		out.append_array(_meshes(c))
	return out
