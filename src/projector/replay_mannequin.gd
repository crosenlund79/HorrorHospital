class_name ReplayMannequin
extends Node3D
## Operation 006: the mannequin as the projector's film shows it: a separate copy of a
## mannequin model, posed by [MannequinRig] (rigid parts, no skinning), driven frame by
## frame by [ProjectorRoom]'s precomputed timeline. It is never the live mannequin: it has
## no collision, no brain, no sounds and no triggers, and lives only on
## [constant ProjectorRoom.REPLAY_LAYER].

var variant := "male"
var rig := MannequinRig.new()
var model: Node3D
var _ok := false


func _init(p_variant := "male") -> void:
	variant = p_variant


func _ready() -> void:
	model = (Mannequin.MODELS.get(variant, Mannequin.MODELS["male"]) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	_ok = rig.bind(model)
	show_frame(global_position, 0.0, MannequinPoses.get_pose("crumpled"))


## Puts every mesh on [param layers] (visual layers).
func set_layers(layers: int) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = layers
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One frame: where it stands, which way it faces (radians) and its pose.
func show_frame(pos: Vector3, yaw: float, pose: Dictionary) -> void:
	if _ok:
		rig.apply(pose)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)


## A stiff, jointed stride at gait phase [param phase] (radians), blended over [param base]
## by [param amount] (0 standing still .. 1 full stride). Rigid hips, knees that only bend on
## the swing, arms hardly moving: a dummy that walks without knowing how.
static func stride(base: Dictionary, phase: float, amount: float) -> Dictionary:
	if amount <= 0.001:
		return base
	var s := sin(phase)
	var lift_l := maxf(0.0, cos(phase))
	var lift_r := maxf(0.0, -cos(phase))
	var d := {
		"Thigh_L": Vector3(-24.0 * s, 0, 0) * amount,
		"Thigh_R": Vector3(24.0 * s, 0, 0) * amount,
		"Shin_L": Vector3(34.0 * lift_l, 0, 0) * amount,
		"Shin_R": Vector3(34.0 * lift_r, 0, 0) * amount,
		"UpperArm_L": Vector3(7.0 * s, 0, 0) * amount,
		"UpperArm_R": Vector3(-7.0 * s, 0, 0) * amount,
		"Torso": Vector3(4.0, 3.0 * s, 0) * amount,
	}
	return MannequinPoses.add(base, d)
