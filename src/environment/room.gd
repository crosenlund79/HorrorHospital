class_name HospitalRoom
extends Node3D
## The hospital room: wires imported meshes to Steam Audio acoustic geometry,
## sets up the wet window panes and applies user texture overrides.
##
## Meshes exported by tools/blender/build_models.py are named "<acoustic>__<Name>";
## <acoustic> selects res://assets/acoustics/<acoustic>.tres. Small detail meshes are
## left out of the acoustic scene (ACOUSTIC_SKIP) to keep ray tracing cheap.

const ACOUSTICS_DIR := "res://assets/acoustics/"
const GEOMETRY_CLASS := "ResonanceGeometry"
const ACOUSTIC_SKIP: PackedStringArray = [
	"Skirting", "DoorHardware", "BedheadDetails", "NightLightLens", "LuminaireDiffuser",
	"SwitchPlates", "CurtainTrack", "BedCastors", "BedHandset", "BedRails", "CabinetHandles",
	"CabinetCastors", "JugCup", "Sheet", "Blanket", "Pillow", "BedDeck", "CabinetFronts",
	"CeilingLuminaire", "WindowSill",
]
const PANE_SIZE_M := Vector2(0.795, 1.21)
## Render layer of the window panes; the exterior sky fill excludes it so the glass
## shows only lightning and room reflections, not a hot spot of the fill light.
const GLASS_LAYER := 2
const GLASS_SHADER := preload("res://src/environment/rain_glass.gdshader")

## Extra (non-Blender) meshes and their acoustic material, e.g. imported furniture.
@export var extra_acoustics: Dictionary = {}

var acoustic_meshes: Array[MeshInstance3D] = []
var panes: Array[MeshInstance3D] = []


func _ready() -> void:
	_setup_glass()
	_setup_acoustics()
	TextureOverrides.apply(self, AssetResolver.shared())


func _setup_glass() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	mat.set_shader_parameter("pane_size_m", PANE_SIZE_M)
	var i := 0
	for mi in _find_meshes(self):
		if mi.name.begins_with("glass__"):
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = GLASS_LAYER
			mi.set_instance_shader_parameter("seed", 3.7 * float(i + 1))
			panes.append(mi)
			i += 1


func _setup_acoustics() -> void:
	if not ClassDB.class_exists(GEOMETRY_CLASS):
		push_warning("HospitalRoom: Steam Audio (Nexus Resonance) not loaded; no acoustic geometry.")
		return
	for mi in _find_meshes(self):
		var acoustic := ""
		var parts := String(mi.name).split("__")
		if parts.size() == 2 and not ACOUSTIC_SKIP.has(parts[1]):
			acoustic = parts[0]
		for key in extra_acoustics:
			if String(mi.name) == String(key) or String(mi.get_parent().name) == String(key):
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
		mi.add_child(geo)
		acoustic_meshes.append(mi)


static func _find_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_find_meshes(c))
	return out
