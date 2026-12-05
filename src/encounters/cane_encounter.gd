class_name CaneEncounter
extends Encounter
## The Walking Cane: screams of two adults and a child and their frantic running footsteps
## rush along the corridor to the locked exit (separate moving sources for voices and
## feet, nothing visible). At the exit the three mannequins are found frozen mid-escape:
## the adults pounding on and pulling at the doors, the child reaching up to an adult.
## When the player comes within [member collapse_radius] they all collapse with a blow far
## too heavy for their weight, then lie still.

@export var collapse_radius := 2.0
## Corridor route from the far end to the exit doors (y = 0).
@export var route := PackedVector3Array([Vector3(-7.4, 0, -0.25), Vector3(-5.0, 0, -0.35), Vector3(-3.0, 0, 0.05),
		Vector3(0.0, 0, 0.15), Vector3(3.0, 0, -0.1), Vector3(6.0, 0, 0.05), Vector3(7.7, 0, 0.0)])
@export var exit_door := "ExitDoor"

## variant: [position, yaw (deg), pose]
const STAGING := {
	"male": [Vector3(7.56, 0, -0.38), 90.0, "escape_pound"],
	"female": [Vector3(7.37, 0, 0.36), 96.0, "escape_pull"],
	"child": [Vector3(7.08, 0, -0.02), 62.0, "child_reach"],
}


func run() -> void:
	var swell := ctx.layer("mus_encounter_swell")
	await ctx.wait(0.8)
	var runners := [
		# [feet, voice, speed m/s, step interval s, start delay s, side offset m, voice height m]
		["enc_run_adult_step", "enc_scream_man", 4.6, 0.27, 0.0, 0.28, 1.7],
		["enc_run_adult_step", "enc_scream_woman", 4.3, 0.25, 0.35, -0.25, 1.6],
		["enc_run_child_step", "enc_scream_child", 3.8, 0.235, 0.55, 0.0, 1.1],
	]
	var longest := 0.0
	for r in runners:
		var feet := _offset(route, r[5], 0.02)
		var voice := _offset(route, r[5], r[6])
		var dur := _length(feet) / float(r[2]) + float(r[4])
		longest = maxf(longest, dur)
		ctx.later(r[4], func():
			ctx.travel(r[0], feet, r[2], r[3], {"interval_jitter": 0.04}, 0.5)
			ctx.travel(r[1], voice, r[2], 1.9, {"interval_jitter": 0.6}, 0.5))
	await ctx.wait(longest)
	# at the doors: pounding and rattling, then nothing
	var door := ctx.door(exit_door) as Node3D
	var door_pos := door.global_position + Vector3(0, 1.2, 0) if door else route[route.size() - 1] + Vector3(0, 1.2, 0)
	for i in 7:
		ctx.sound("door_pound", door_pos + Vector3(0, randf_range(-0.3, 0.3), randf_range(-0.5, 0.5)))
		if i == 3 and door and door.has_method("rattle"):
			door.call("rattle", "door_locked")
		await ctx.wait(randf_range(0.18, 0.4))
	ctx.stop_layer(swell, 1.5)
	await ctx.wait(1.2)
	# the figures are placed only while nobody sees the exit
	var spots := PackedVector3Array()
	for v in STAGING:
		var at: Vector3 = STAGING[v][0]
		spots.append(at + Vector3(0, 0.3, 0))
		spots.append(at + Vector3(0, 1.0, 0))
		spots.append(at + Vector3(0, 1.7, 0))
	await ctx.wait_unseen(spots, 600.0)
	var placed := []
	for v in STAGING:
		var m := ctx.mannequin(v)
		if m == null:
			continue
		if m.is_broken():
			m.restore()
		m.auto_restore = false
		ctx.relocate(m, STAGING[v][0], STAGING[v][1], STAGING[v][2])
		placed.append(m)
	if placed.is_empty():
		return
	var pts := PackedVector3Array()
	for m in placed:
		pts.append(m.global_position)
	await ctx.wait_near(pts, collapse_radius)
	# far too heavy: a blow like a ton falling, three times at once
	var p := ctx.player()
	for m in placed:
		var away: Vector3 = (m.global_position - p.global_position) * Vector3(1, 0, 1)
		var push := away.normalized() * randf_range(0.5, 1.5) + Vector3(randf_range(-0.6, 0.6), -7.0, randf_range(-0.6, 0.6))
		m.collapse(push)
		var at: Vector3 = m.global_position + Vector3(0, 0.6, 0)
		ctx.sound("mq_collapse_heavy", at, {"delay": randf_range(0.08, 0.16)})
		ctx.sound("mq_collapse_clatter", at, {"delay": randf_range(0.25, 0.45)})
	ctx.layer("enc_cane_impact_sub", {"delay": 0.1})
	for b in get_tree().get_nodes_in_group(HangingBulb.GROUP):
		if (b as Node3D).global_position.distance_to(pts[0]) < 9.0:
			(b as HangingBulb).swing(0.06)
			(b as HangingBulb).flicker(0.6)
	await ctx.wait(30.0)
	for m in placed:
		m.auto_restore = true


static func _offset(pts: PackedVector3Array, side: float, height: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var d := (b - a) * Vector3(1, 0, 1)
		var n := Vector3(-d.z, 0, d.x).normalized() if d.length() > 0.001 else Vector3.ZERO
		out.append(pts[i] + n * side * (0.2 if i == pts.size() - 1 else 1.0) + Vector3(0, height, 0))
	return out


static func _length(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i - 1].distance_to(pts[i])
	return l
