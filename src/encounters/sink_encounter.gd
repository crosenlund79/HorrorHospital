class_name SinkEncounter
extends Encounter
## The Sink: after looking into the mirror and then down into the basin, the player turns
## woozy (sway, blur, double vision, dulled hearing), the view is drawn to the drain and
## held there while 20-30 spiders pour out, scatter over the porcelain, crawl over the rim
## and vanish underneath. Vision and control then come back gradually. Under the sink
## there is nothing. The distortion is its own layer, independent of found footage.
## (Operation 014: while the spiders come, the centre of the view is clear.)

@export var drain := Vector3(0.275, 0.705, -3.75)
## Basin: centre of the rim (x, z), rim height, half-sizes (x out from the wall, z along it).
@export var rim_centre := Vector3(0.265, 0.852, -3.75)
@export var rim_half := Vector2(0.19, 0.24)
@export var spider_count := Vector2i(20, 30)


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var woozy := ctx.layer("enc_woozy", {"fade_in": 2.0})
	ctx.distort_to(0.55, 3.0)
	ctx.sway_to(1.0, 2.5)
	await ctx.wait(2.2)
	ctx.freeze_player(true)
	ctx.look_at(drain, 1.4)
	# Operation 014: the eyes fix on the drain: the middle of the view clears (the spiders
	# must be seen for what they are) while the edges stay woozy and the sway goes on
	ctx.distort_to(0.4, 2.4)
	ctx.focus_to(1.0, 2.4)
	await ctx.wait(1.6)
	ctx.sound("enc_drain_gurgle", drain)
	await ctx.wait(1.3)
	ctx.sound("enc_drain_scratch", drain + Vector3(0, -0.1, 0))
	await ctx.wait(1.6)
	var swarm := ctx.loop("enc_spiders_porcelain", drain + Vector3(0, 0.05, 0), {"fade_in": 0.4})
	var director := get_tree().get_first_node_in_group(&"creature_director") as CreatureDirector
	var n := rng.randi_range(spider_count.x, spider_count.y)
	for i in n:
		if director:
			_release_spider(director, rng, i)
		await ctx.wait(rng.randf_range(0.04, 0.16))
	await ctx.wait(3.5)
	ctx.release(swarm, 2.0)
	ctx.release_look(3.0)
	ctx.distort_to(0.0, 5.0)
	ctx.sway_to(0.0, 5.0)
	ctx.stop_layer(woozy, 4.0)
	await ctx.wait(2.5)
	ctx.freeze_player(false)
	await ctx.wait(2.5)
	ctx.focus_to(0.0, 0.1)


func _release_spider(director: CreatureDirector, rng: RandomNumberGenerator, i: int) -> void:
	# any direction except into the wall behind the basin
	var a := rng.randf_range(-PI * 0.72, PI * 0.72)
	var c := cos(a)
	var s := sin(a)
	var rc := rim_centre
	var h := rim_half
	var pts := PackedVector3Array([
		drain + Vector3(0, 0.004, 0),
		Vector3(rc.x + 0.01 + (h.x - 0.08) * c, rc.y - 0.085, rc.z + (h.y - 0.09) * s),
		Vector3(rc.x + (h.x - 0.035) * c, rc.y - 0.006, rc.z + (h.y - 0.035) * s),
		Vector3(rc.x + h.x * c, rc.y + 0.002, rc.z + h.y * s),
		Vector3(rc.x + (h.x + 0.005) * c, rc.y - 0.06, rc.z + (h.y + 0.005) * s),
		Vector3(rc.x + h.x * 0.8 * c, rc.y - 0.2, rc.z + h.y * 0.78 * s),
		Vector3(rc.x - 0.1, rc.y - 0.21, rc.z + 0.3 * h.y * s),
	])
	var nrm := PackedVector3Array([
		Vector3.UP,
		Vector3(-c, 1.3, -s).normalized(),
		Vector3(-c * 0.4, 1.0, -s * 0.4).normalized(),
		Vector3.UP,
		Vector3(c, 0.0, s).normalized(),
		Vector3(c * 0.5, -1.0, s * 0.5).normalized(),
		Vector3.DOWN,
	])
	# a little jitter so they do not march in lines
	for k in range(1, pts.size()):
		pts[k] += Vector3(rng.randf_range(-0.01, 0.01), 0, rng.randf_range(-0.012, 0.012))
	var sp := director.make(Creature.Kind.SPIDER, pts[0], Vector3.UP, pts[1] - pts[0])
	if sp == null:
		return
	sp.path = pts
	sp.path_normals = nrm
	sp.quiet = true
	sp.speed = rng.randf_range(0.06, 0.13)
	sp.scale = Vector3.ONE * rng.randf_range(0.7, 1.15)
	if i % 4 == 0:
		ctx.sound("spider_skitter", pts[3], {"delay": pts[0].distance_to(pts[3]) / sp.speed})
