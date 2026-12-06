class_name BurnWardEncounter
extends Encounter
## The Burn Ward: on entering, the room fills with the roar of a fire that is not there,
## and a muffled, desperate scream comes from under the fire blanket. Nothing visible
## changes; the figure never moves. Then the ordinary ambience returns.

@export var figure_path: NodePath
## Fire sources spread round the room (world positions).
@export var roar_points := PackedVector3Array([Vector3(4.6, 1.2, -5.9), Vector3(7.6, 1.0, -6.1), Vector3(6.3, 2.4, -2.2),
		Vector3(4.6, 0.6, -2.6)])
@export var duration := 13.0


func run() -> void:
	var fig := get_node_or_null(figure_path) as Node3D
	var under := (fig.global_transform * Vector3(0.52, 0.16, 0.04)) if fig else global_position
	var centre := Vector3(6.05, 1.4, -4.0)
	var swell := ctx.layer("mus_encounter_swell")
	ctx.sound("enc_fire_ignite", centre)
	var loops: Array[SpatialEmitter] = []
	for i in roar_points.size():
		loops.append(ctx.loop("enc_fire_roar", roar_points[i], {"fade_in": 0.6 + i * 0.15}))
	loops.append(ctx.loop("enc_fire_crackle", centre + Vector3(-0.3, -0.8, -0.6), {"fade_in": 1.0}))
	for t in [1.2, 5.0, 9.0]:
		ctx.sound("enc_scream_muffled", under, {"delay": t + randf_range(-0.3, 0.3)})
	await ctx.wait(duration)
	for e in loops:
		ctx.release(e, 4.0)
	ctx.stop_layer(swell, 4.0)
	await ctx.wait(4.5)
