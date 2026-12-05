class_name RedBalloon
extends Node3D
## A red latex party balloon (Carnival Window encounter): a lathed teardrop body that
## narrows to a tied neck - a knot with a rolled lip - and a string dangling below it.
## Glossy latex with a faint glow of its own, so at night it stays a dim silhouette with a
## sheen. It sways gently; [member opacity] fades the whole balloon.

## Radius/height profile of the body (m), from the neck up.
const BODY := [
	Vector2(0.006, 0.0), Vector2(0.008, 0.012), Vector2(0.014, 0.024), Vector2(0.032, 0.04),
	Vector2(0.06, 0.064), Vector2(0.088, 0.096), Vector2(0.11, 0.132), Vector2(0.123, 0.17),
	Vector2(0.127, 0.2), Vector2(0.121, 0.234), Vector2(0.104, 0.264), Vector2(0.076, 0.288),
	Vector2(0.042, 0.303), Vector2(0.0, 0.309),
]
## The knot below the neck.
const KNOT := [
	Vector2(0.0, -0.018), Vector2(0.007, -0.017), Vector2(0.012, -0.012), Vector2(0.013, -0.006),
	Vector2(0.01, -0.001), Vector2(0.006, 0.003),
]
const STRING_LENGTH := 0.85

var opacity := 1.0:
	set(v):
		opacity = v
		for m in _meshes:
			m.transparency = 1.0 - clampf(v, 0.0, 1.0)

var _meshes: Array[MeshInstance3D] = []
var _t := 0.0
var _phase := randf() * TAU


func _ready() -> void:
	var latex := StandardMaterial3D.new()
	latex.albedo_color = Color(0.5, 0.025, 0.03)
	latex.roughness = 0.2
	latex.metallic_specular = 0.75
	latex.clearcoat_enabled = true
	latex.clearcoat = 0.6
	latex.clearcoat_roughness = 0.15
	latex.rim_enabled = true
	latex.rim = 0.35
	latex.rim_tint = 0.2
	latex.emission_enabled = true
	latex.emission = Color(0.42, 0.02, 0.02)
	latex.emission_energy_multiplier = 0.08
	_add("Body", lathe(BODY, 40), latex)
	_add("Knot", lathe(KNOT, 16), latex)
	var lip := TorusMesh.new()
	lip.inner_radius = 0.004
	lip.outer_radius = 0.0105
	lip.rings = 16
	lip.ring_segments = 8
	var lip_mi := _add("Lip", lip, latex)
	lip_mi.position = Vector3(0, -0.02, 0)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color(0.82, 0.8, 0.76)
	cord.roughness = 0.8
	_add("String", _string_mesh(), cord)


func _process(delta: float) -> void:
	_t += delta
	# a slow pendulum sway on the wind, the string trailing a little behind
	rotation = Vector3(sin(_t * 0.9 + _phase) * 0.06, sin(_t * 0.37) * 0.25, sin(_t * 0.7 + _phase * 0.5) * 0.08)


func _add(n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_meshes.append(mi)
	return mi


## A closed surface of revolution about +Y through [param profile] (radius, height).
static func lathe(profile: Array, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for k in segments:
			var t0 := TAU * k / segments
			var t1 := TAU * (k + 1) / segments
			var p00 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p01 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var p10 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var p11 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			for p in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()


## A thin cord hanging from the knot with a loose S-curve.
func _string_mesh() -> ArrayMesh:
	var pts: Array[Vector3] = []
	var n := 24
	for i in n + 1:
		var s := float(i) / n
		pts.append(Vector3(0.035 * sin(s * 2.6), -0.022 - s * STRING_LENGTH, 0.025 * sin(s * 4.1 + 0.6)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.0016
	var sides := 5
	for i in n:
		var a := pts[i]
		var b := pts[i + 1]
		var d := (b - a).normalized()
		var u := d.cross(Vector3.RIGHT).normalized()
		var v := d.cross(u).normalized()
		for k in sides:
			var t0 := TAU * k / sides
			var t1 := TAU * (k + 1) / sides
			var o0 := (u * cos(t0) + v * sin(t0)) * r
			var o1 := (u * cos(t1) + v * sin(t1)) * r
			for p in [a + o0, b + o0, b + o1, a + o0, b + o1, a + o1]:
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()
