class_name SanityVeil
extends CanvasLayer
## Operation 011 (C004): how low sanity colours Claire's perception, kept subtle. The
## picture's edges darken and lose colour in a slow, uneven breathing rhythm, and the
## centre very slightly loses contrast; nothing warps or blurs. Strength 0..1 from
## [method Sanity.level]. Drawn under the found-footage pass, so both views get it.

const LAYER := 95
const SHADER := preload("res://src/sanity/sanity_veil.gdshader")

var _rect: ColorRect
var _mat: ShaderMaterial
var _level := 0.0


func _ready() -> void:
	layer = LAYER
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


func set_level(target: float) -> void:
	# eases in and out over a few seconds: never a sudden change
	_level = move_toward(_level, target, get_process_delta_time() * 0.08)
	_rect.visible = _level > 0.002
	if _rect.visible:
		_mat.set_shader_parameter("level", _level)
