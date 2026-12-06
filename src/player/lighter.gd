class_name Lighter
extends Node3D
## Operation 005: Claire's metal flip-top lighter, always in her pocket; F lights it and
## puts it away. A partial right hand (from her own model, no arm, no IK) comes up into
## the bottom right of the view holding it: the lid flips open, the wheel is struck (now
## and then it only sparks the first time), the flame catches. The flame leans as she
## moves and in drafts and flickers; it lights a small warm radius with soft shadows.
##
## Lives under the camera. The hand lags the view a little (it is held, not glued on).

signal lit_changed(lit: bool)

const MODEL := preload("res://assets/models/lighter_hand.glb")
const FLAME_SHADER := preload("res://src/player/lighter_flame.gdshader")
## Hand placement in camera space (wrist), and where it rests out of view.
const HELD := Vector3(0.2, -0.235, -0.32)
const AWAY := Vector3(0.26, -0.48, -0.26)
## The wrist in the hand model's own space (behind the knuckles, under the cuff).
const WRIST := Vector3(0.004, -0.002, 0.05)
const LID_OPEN_DEG := 118.0
const LIGHT_ENERGY := 0.95
const FAIL_CHANCE := 0.25
## Visual layer of the hand and lighter: the flame's light (2 cm away) skips it, a soft
## fill of its own lights it instead, so the skin is warm, not burnt out.
const HAND_LAYER := 1 << 17

var lit := false
var busy := false
## Extra draft (0..1) set by the level (an open light-well, the shaft).
var draft := 0.0
var times_lit := 0

var light: OmniLight3D
var _fill: OmniLight3D
var _body_fill: OmniLight3D
var _hand: Node3D
var _lid: Node3D
var _anchor: Node3D
var _flame: MeshInstance3D
var _flame_mat: ShaderMaterial
var _loop: SpatialEmitter
var _raise := 0.0
var _flame_level := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _last_basis := Basis.IDENTITY
var _last_pos := Vector3.ZERO
var _lean := Vector2.ZERO
var _sway := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _lid_rest := Basis.IDENTITY
var _lid_deg := 0.0


func _ready() -> void:
	_rng.randomize()
	_noise.frequency = 2.2
	_noise.seed = _rng.randi()
	_hand = MODEL.instantiate() as Node3D
	_hand.name = "Hand"
	add_child(_hand)
	_hand.basis = Basis.looking_at(Vector3(-0.62, 0.06, -0.78), Vector3(0.12, 1.0, 0.0))
	_lid = _hand.find_child("LighterLid", true, false) as Node3D
	_anchor = _hand.find_child("FlameAnchor", true, false) as Node3D
	if _lid:
		_lid_rest = _lid.basis
	for m in _hand.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(m as MeshInstance3D).extra_cull_margin = 1.0
		(m as MeshInstance3D).layers = HAND_LAYER
	_flame = MeshInstance3D.new()
	_flame.name = "Flame"
	var q := QuadMesh.new()
	q.size = Vector2(0.013, 0.03)
	q.center_offset = Vector3(0, 0.012, 0)
	_flame.mesh = q
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = FLAME_SHADER
	_flame_mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	_flame.material_override = _flame_mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_anchor if _anchor else _hand).add_child(_flame)
	_flame.top_level = false
	light = OmniLight3D.new()
	light.name = "FlameLight"
	light.light_color = Color(1.0, 0.6, 0.28)
	light.light_energy = 0.0
	light.omni_range = 5.0
	light.omni_attenuation = 1.6
	light.shadow_enabled = true
	light.light_size = 0.02
	light.shadow_bias = 0.03
	light.position = Vector3(0, 0.025, 0)
	light.light_cull_mask = 0xFFFFF & ~HAND_LAYER & ~PlayerBody.BODY_LAYER
	(_anchor if _anchor else _hand).add_child(light)
	_fill = OmniLight3D.new()
	_fill.name = "HandFill"
	_fill.light_color = Color(1.0, 0.62, 0.32)
	_fill.light_energy = 0.0
	_fill.omni_range = 0.6
	_fill.omni_attenuation = 1.0
	_fill.light_cull_mask = HAND_LAYER
	_fill.position = Vector3(-0.06, 0.12, 0.1)
	(_anchor if _anchor else _hand).add_child(_fill)
	# Operation 006: Claire's own body is lit by a soft, unshadowed fill instead of the
	# flame itself (which would burn the sleeve and sweater out at a few centimetres)
	_body_fill = OmniLight3D.new()
	_body_fill.name = "BodyFill"
	_body_fill.light_color = Color(1.0, 0.6, 0.3)
	_body_fill.light_energy = 0.0
	_body_fill.omni_range = 2.4
	_body_fill.omni_attenuation = 0.8
	_body_fill.light_cull_mask = PlayerBody.BODY_LAYER
	_body_fill.position = Vector3(0.0, 0.12, 0.05)
	(_anchor if _anchor else _hand).add_child(_body_fill)
	visible = false
	_apply_raise()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("lighter") and _player_free():
		toggle()


func _player_free() -> bool:
	var p := get_tree().get_first_node_in_group(&"player")
	return p == null or p.get("look_enabled") != false


## Lights the lighter (raise, open, strike) or puts it away (close, lower).
func toggle() -> void:
	if busy:
		return
	if lit:
		extinguish()
	else:
		ignite()


func ignite() -> void:
	if busy or lit:
		return
	busy = true
	visible = true
	await _tween_raise(1.0, 0.38)
	await get_tree().create_timer(0.06, false).timeout
	_play("lighter_open")
	await _tween_lid(LID_OPEN_DEG, 0.11)
	await get_tree().create_timer(_rng.randf_range(0.18, 0.32), false).timeout
	if _rng.randf() < FAIL_CHANCE:
		_play("lighter_strike_fail")
		_spark()
		await get_tree().create_timer(_rng.randf_range(0.45, 0.7), false).timeout
	_play("lighter_strike")
	_spark()
	await get_tree().create_timer(0.05, false).timeout
	lit = true
	times_lit += 1
	var ad := AudioDirector.of(get_tree())
	if ad:
		_loop = ad.loop_at("lighter_flame_loop", _anchor if _anchor else self, {"fade_in": 0.4})
	busy = false
	lit_changed.emit(true)
	if times_lit == 1:
		var mono := Monologue.of(get_tree())
		if mono:
			mono.cue("lighter_first_lit")


func extinguish() -> void:
	if busy or not lit:
		return
	busy = true
	lit = false
	_play("lighter_close")
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.release(_loop, 0.08)
	_loop = null
	lit_changed.emit(false)
	await _tween_lid(0.0, 0.09)
	await get_tree().create_timer(0.15, false).timeout
	await _tween_raise(0.0, 0.32)
	visible = false
	busy = false


func _play(sound: String) -> void:
	var ad := AudioDirector.of(get_tree())
	if ad:
		ad.play_at(sound, _anchor if _anchor else self, {"steam": "none"})


func _spark() -> void:
	# a single bright blink at the wheel
	var tw := create_tween()
	light.light_energy = 0.6
	tw.tween_property(light, "light_energy", 0.0 if not lit else light.light_energy, 0.08)


func _tween_raise(to: float, seconds: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v): _raise = v; _apply_raise(), _raise, to, seconds)
	await tw.finished


func _tween_lid(deg: float, seconds: float) -> void:
	if _lid == null:
		return
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_lid, _lid_deg, deg, seconds)
	await tw.finished


## The hinge is the lid's local Y axis (Blender's local Z after the glTF axis change).
func _set_lid(deg: float) -> void:
	_lid_deg = deg
	_lid.basis = _lid_rest * Basis(Vector3.UP, deg_to_rad(deg))


## How far the hand is raised into view (0 lowered .. 1 held).
func raise_amount() -> float:
	return _raise if visible else 0.0


## World position of the lighter hand's wrist (where the body's forearm meets it).
func wrist_position() -> Vector3:
	return _hand.global_transform * WRIST


func _apply_raise() -> void:
	var k := smoothstep(0.0, 1.0, _raise)
	_hand.position = AWAY.lerp(HELD, k) + _sway


func _process(delta: float) -> void:
	_t += delta
	var target := 1.0 if lit else 0.0
	_flame_level = move_toward(_flame_level, target, delta * (6.0 if lit else 30.0))
	# hand lag and flame lean from how the view moved this frame
	var cam_basis := global_basis
	var turn := Vector2.ZERO
	if delta > 0.0:
		var rel := _last_basis.inverse() * cam_basis
		var e := rel.get_euler()
		turn = Vector2(e.y, e.x) / delta
		var vel := (global_position - _last_pos) / delta
		var v_local := cam_basis.inverse() * vel
		var want_lean := Vector2(-v_local.x * 0.004 + turn.x * 0.0012, v_local.z * 0.003)
		want_lean += Vector2(_noise.get_noise_1d(_t * 0.7), _noise.get_noise_1d(_t * 0.7 + 50.0)) * (0.0008 + draft * 0.004)
		_lean = _lean.lerp(want_lean.limit_length(0.006), 1.0 - exp(-delta * 7.0))
		_sway = _sway.lerp(Vector3(clampf(-turn.x * 0.006, -0.02, 0.02), clampf(turn.y * 0.006, -0.02, 0.02), 0.0), 1.0 - exp(-delta * 6.0))
	_last_basis = cam_basis
	_last_pos = global_position
	if visible:
		_apply_raise()
	var flick := 1.0 + _noise.get_noise_1d(_t * 3.0) * 0.12 + _noise.get_noise_1d(_t * 13.0) * 0.06 \
		- clampf(_lean.length() * 40.0, 0.0, 0.25) - draft * absf(_noise.get_noise_1d(_t * 6.0)) * 0.35
	_flame.visible = _flame_level > 0.01
	_flame_mat.set_shader_parameter("intensity", _flame_level * clampf(flick, 0.5, 1.2))
	_flame_mat.set_shader_parameter("lean", _lean)
	if not busy or lit:
		light.light_energy = LIGHT_ENERGY * _flame_level * clampf(flick, 0.55, 1.15)
	light.visible = light.light_energy > 0.005
	_fill.light_energy = 0.09 * _flame_level * clampf(flick, 0.55, 1.15)
	_fill.visible = _fill.light_energy > 0.002
	_body_fill.light_energy = 0.16 * _flame_level * clampf(flick, 0.55, 1.15)
	_body_fill.visible = _body_fill.light_energy > 0.002
