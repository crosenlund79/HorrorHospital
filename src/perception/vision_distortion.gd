class_name VisionDistortion
extends CanvasLayer
## Temporary vision distortion (blur, double vision, warp, tunnel) for scripted events.
## Its own layer below [FootagePipeline] (layer 100): it works with found footage on or off.
## Also drives the World-bus perception filter in [AudioDirector] so hearing dulls with it.

const GROUP := &"vision_distortion"

var amount := 0.0:
	set = set_amount

## Operation 014: how far the centre of the view stays clear (see the shader's focus).
var focus := 0.0:
	set = set_focus

var _rect: ColorRect
var _mat := ShaderMaterial.new()
var _tween: Tween
var _t := 0.0


static func of(tree: SceneTree) -> VisionDistortion:
	return tree.get_first_node_in_group(GROUP) as VisionDistortion if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_mat.shader = preload("res://src/perception/vision_distortion.gdshader")
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)
	# re-capture the screen after the distortion, so a later screen-reading layer (found
	# footage) processes the distorted image rather than the frame's first copy
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	set_amount(0.0)


func set_amount(v: float) -> void:
	amount = clampf(v, 0.0, 1.0)
	if _rect:
		_rect.visible = amount > 0.001
		_mat.set_shader_parameter("amount", amount)
	var ad := AudioDirector.of(get_tree()) if is_inside_tree() else null
	if ad:
		ad.set_perception_filter(amount)


func set_focus(v: float) -> void:
	focus = clampf(v, 0.0, 1.0)
	_mat.set_shader_parameter("focus", focus)


## Eases the centre's clarity to [param target] over [param seconds].
func focus_to(target: float, seconds: float) -> void:
	create_tween().tween_method(set_focus, focus, target, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE)


## Eases to [param target] over [param seconds]. Returns the tween (await its finished).
func fade_to(target: float, seconds: float) -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(set_amount, amount, target, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE)
	return _tween


func _process(delta: float) -> void:
	if amount > 0.001:
		_t += delta
		_mat.set_shader_parameter("time_s", _t)
