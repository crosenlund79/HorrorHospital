class_name DollEncounter
extends Encounter
## The Doll: touching the old doll makes every mannequin's head snap off its neck socket,
## drop and bounce, then roll - physically, wobbling - through corridors and doorways
## towards wherever the player is, and settle close by (see [RollingHead]).

@export var doll_path: NodePath


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var doll := get_node_or_null(doll_path) as Node3D
	if doll:
		ctx.sound("doll_crier", doll.global_position + Vector3(0, 0.15, 0), {"delay": 0.5})
	var swell := ctx.layer("mus_encounter_swell", {"delay": 0.3})
	await ctx.wait(1.6)
	var ms := ctx.mannequins()
	ms.shuffle()
	for m in ms:
		if m.collapsed or m.head_body != null:
			continue
		m.set_scripted(true)
		var head := m.rig.joints["Head"] as Node3D
		ctx.sound("mannequin_creak", head.global_position)
		# a stiff jerk of the head on its socket before it gives
		ctx.move_part(m, "Head", Vector3(rng.randf_range(-18, 12), rng.randf_range(-40, 40), rng.randf_range(-25, 25)), 0.18)
		await ctx.wait(rng.randf_range(0.25, 0.45))
		var fwd: Vector3 = m.global_basis.z
		var h := ctx.detach_head(m, fwd * rng.randf_range(0.3, 0.8) + Vector3.UP * rng.randf_range(0.4, 1.0))
		if h:
			ctx.sound("mq_head_detach", h.global_position)
			# the drop and bounces sound at once; it starts rolling a moment later
			var roller := RollingHead.new()
			roller.start_delay = rng.randf_range(1.0, 1.8)
			h.add_child(roller)
		await ctx.wait(rng.randf_range(0.35, 1.1))
	await ctx.wait(14.0)
	var after := ctx.layer("mus_aftermath", {"fade_in": 4.0})
	await ctx.wait(20.0)
	ctx.stop_layer(after, 8.0)
	ctx.stop_layer(swell, 2.0)
