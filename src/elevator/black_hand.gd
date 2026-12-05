class_name BlackHand
extends Node3D
## Operation 005: one pitch-black, slightly elongated hand for the elevator encounter.
## Built from capsules on a joint hierarchy (palm, four fingers of three phalanges, a
## thumb) so every finger articulates; only the fingers that reach through the door gap
## are ever seen, and they are lit by the car's lamp alone.
##
## Local frame: the knuckle line runs along +Y (fingers stacked index at the top), the
## fingers point along +Z, the palm lies behind the knuckles (-Z). [member curl] bends
## every finger about its knuckle axis toward -X (mirror with [member side] = -1).
## [member dissolve] 0..1 eats the hand away (noise threshold) for the mist.

## +1: fingers curl toward -X; -1: toward +X.
@export var side := 1.0
## 0 = straight, 1 = tightly hooked.
var curl := 0.0
## Extra per-finger curl (index..little), for gripping and adjusting.
var finger_curl := [0.0, 0.0, 0.0, 0.0]
## Struggle tremor amount (0..1).
var tremor := 0.0
var dissolve := 0.0:
	set(v):
		dissolve = v
		if _mat:
			_mat.set_shader_parameter("dissolve", v)

const SCALE := 1.18      # a little longer than a woman's hand: wrong, not monstrous
const SEGMENTS := [[0.05, 0.034, 0.027], [0.054, 0.037, 0.028], [0.051, 0.034, 0.027], [0.041, 0.027, 0.024]]
const RADII := [0.0085, 0.0088, 0.0083, 0.0072]
const SPREAD := [0.03, 0.009, -0.011, -0.029]   # knuckle positions along Y (index on top)

var fingers: Array = []      # [ [joint1, joint2, joint3], ... ]
var thumb: Array = []
var _mat: ShaderMaterial
var _t := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.3
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://src/elevator/black_hand.gdshader")
	_mat.set_shader_parameter("dissolve", dissolve)
	_build()


func _build() -> void:
	var palm := _capsule(0.034, 0.12 * SCALE, Vector3(0, 0, -0.06 * SCALE), Basis.from_euler(Vector3(PI / 2, 0, 0)))
	palm.scale = Vector3(0.62, 1.0, 1.95)   # flat and wide across the knuckle line
	palm.position = Vector3(0.0, 0.0, -0.055 * SCALE)
	add_child(palm)
	_capsule_child(self, 0.026, 0.16, Vector3(0.0, -0.005, -0.18 * SCALE), Basis.from_euler(Vector3(PI / 2, 0, 0)))  # wrist
	for i in 4:
		var chain: Array = []
		var parent: Node3D = self
		var at := Vector3(0.0, SPREAD[i] * SCALE, 0.0)
		for k in 3:
			var j := Node3D.new()
			j.name = "F%d_%d" % [i, k]
			j.position = at
			parent.add_child(j)
			var l: float = SEGMENTS[i][k] * SCALE
			var r: float = RADII[i] * (1.0 - 0.12 * k)
			_capsule_child(j, r, l + r * 2.0, Vector3(0, 0, l * 0.5), Basis.from_euler(Vector3(PI / 2, 0, 0)))
			chain.append(j)
			parent = j
			at = Vector3(0, 0, l)
		fingers.append(chain)
	var parent2: Node3D = self
	var at2 := Vector3(0.012 * side, -0.042 * SCALE, -0.055 * SCALE)
	for k in 3:
		var j := Node3D.new()
		j.name = "T_%d" % k
		j.position = at2
		if k == 0:
			j.rotation = Vector3(-0.5, 0.35 * side, 0)
		parent2.add_child(j)
		var l: float = [0.042, 0.032, 0.026][k] * SCALE
		_capsule_child(j, 0.0105 - 0.0012 * k, l + 0.02, Vector3(0, 0, l * 0.5), Basis.from_euler(Vector3(PI / 2, 0, 0)))
		thumb.append(j)
		parent2 = j
		at2 = Vector3(0, 0, l)


func _capsule(r: float, h: float, pos: Vector3, b: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0 + 0.001)
	m.radial_segments = 12
	m.rings = 4
	mi.mesh = m
	mi.material_override = _mat
	mi.transform = Transform3D(b, pos)
	return mi


func _capsule_child(parent: Node3D, r: float, h: float, pos: Vector3, b: Basis) -> MeshInstance3D:
	var mi := _capsule(r, h, pos, b)
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	_t += delta
	for i in fingers.size():
		var c: float = clampf(curl + finger_curl[i], 0.0, 1.3)
		var trem := _noise.get_noise_2d(_t * 9.0, i * 17.0) * tremor
		var angles := [c * 1.25 + trem * 0.25, c * 1.45 + trem * 0.3, c * 1.0 + trem * 0.2]
		for k in 3:
			(fingers[i][k] as Node3D).rotation = Vector3(0.0, -side * angles[k], 0.0)
	for k in thumb.size():
		if k == 0:
			continue
		(thumb[k] as Node3D).rotation = Vector3(0.0, -side * (0.3 + curl * 0.7), 0.0)


## Points (world) along the fingers, for the mist emitters.
func finger_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for chain in fingers:
		for j in chain:
			out.append((j as Node3D).global_position)
	return out
