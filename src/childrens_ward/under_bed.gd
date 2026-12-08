extends Encounter
## Operation 012: side room 2. A child's drawing lies half under the bed (a bed, two eyes
## beneath it, DONT LOOK). Picking it up, Claire hears something small shift under the
## bed; she kneels and lowers her head to the floor - one slow, controlled movement - and the
## dark under the springs has a face in it, and a hand reaching out towards her. A breath.
## Then the scratch of nails on the boards and it is gone; she is up again before she knows
## it. The bed is empty when she looks again. Once per session.

@export var bed_centre := Vector3(-15.85, 0.0, 3.69)
## Where Claire kneels (beside the bed, the side the drawing lies on).
@export var kneel_at := Vector3(-16.85, 0.0, 3.45)
@export var sanity_loss := 6.0

@onready var figure: Node3D = $Figure
@onready var drawing: Node3D = $Drawing
var _glow: OmniLight3D


func _ready() -> void:
	super._ready()
	figure.visible = false
	_glow = OmniLight3D.new()
	_glow.name = "UnderGlow"
	_glow.light_color = Color(0.55, 0.62, 0.8)
	_glow.light_energy = 0.0
	_glow.omni_range = 1.1
	_glow.omni_attenuation = 1.5
	_glow.shadow_enabled = false
	_glow.light_volumetric_fog_energy = 0.0
	add_child(_glow)
	# low and beyond the head: a rim on the hair and the shoulder, the face left in shadow
	_glow.global_position = bed_centre + Vector3(0.3, 0.16, -0.75)


func run() -> void:
	var p := ctx.player()
	if p == null:
		return
	drawing.visible = false
	ctx.freeze_player(true)
	var head := p.get_node("Head") as Node3D
	var body := p.get_node_or_null("Body") as Node3D
	var head_home := head.position
	var face := figure.global_transform * Vector3(0.45, 0.09, -0.12)
	var under := bed_centre + Vector3(-0.1, 0.16, 0.0)
	ctx.look_at(drawing.global_position + Vector3(0, 0.0, 0), 0.6)
	await ctx.wait(1.4)
	# something small shifts under the bed
	ctx.sound("enc_drain_scratch", under, {"gain_db": -14.0})
	await ctx.wait(1.6)
	# kneel: one slow movement down to the floor, the view going under the bed
	ctx.look_at(under + Vector3(0.3, 0.0, 0.0), 1.5)
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "global_position", Vector3(kneel_at.x, p.global_position.y, kneel_at.z), 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if body:
		body.visible = false
	figure.visible = true
	ctx.audio().play_at("claire_breathing", p.global_position + Vector3(0, 1.0, 0), {"gain_db": 4.0})
	var down := p.create_tween().set_parallel()
	down.tween_property(head, "position", head_home + Vector3(0.42, -1.28, 0.0), 5.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	down.tween_property(_glow, "light_energy", 0.05, 5.5)
	await ctx.wait(3.8)
	ctx.look_at(face, 2.6)                       # the eyes find the face in the dark
	await down.finished
	var breath := ctx.loop("amb_breathing", face, {"gain_db": 4.0, "pitch": 1.35, "fade_in": 0.8})
	await ctx.wait(2.6)
	var t2 := figure.create_tween()
	t2.tween_property(figure, "global_position", figure.global_position + Vector3(-0.06, 0, 0), 1.2)
	await ctx.wait(1.3)
	# gone: the nails on the boards, the light out, up again
	ctx.release(breath, 0.1)
	ctx.sound("enc_drain_scratch", face, {"gain_db": -2.0})
	ctx.audio().play_at("claire_gasp", p.global_position + Vector3(0, 0.4, 0), {"gain_db": -6.0})
	figure.visible = false
	_glow.light_energy = 0.0
	ctx.distort_to(0.35, 0.1)
	ctx.release_look(0.4)
	var up := p.create_tween()
	up.tween_property(head, "position", head_home, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await up.finished
	if body:
		body.visible = true
	ctx.distort_to(0.0, 2.5)
	ctx.freeze_player(false)
	Sanity.apply(get_tree(), -sanity_loss)
	finished.connect(func():
		var m := Monologue.of(get_tree())
		if m:
			m.cue("cw:underbed"), CONNECT_ONE_SHOT)
