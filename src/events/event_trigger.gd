class_name EventTrigger
extends Node3D
## One condition that starts an [Encounter] (its parent connects to [signal fired]).
##
## Kinds:
## - INTERACT: [member target] (a node with an [code]interacted[/code] signal, e.g.
##   [PropInteractable]) was used with E.
## - AREA: the player entered the box [member size] centred on this node (room entry).
## - PROXIMITY: the player came within [member radius] of [member target] (or this node).
## - GAZE: the player looked at each child Marker3D in order (sequential gaze): every
##   point within [member gaze_cone_deg] of the view centre, unobstructed, within
##   [member max_distance], held for [member gaze_hold] s; the next must follow within
##   [member gaze_timeout] s or the sequence starts again.

signal fired(trigger: EventTrigger)

enum Kind { INTERACT, AREA, PROXIMITY, GAZE }

@export var kind: Kind = Kind.AREA
@export var target: NodePath
@export var size := Vector3(2, 2.5, 2)
@export var radius := 2.0
@export var gaze_cone_deg := 9.0
@export var gaze_hold := 0.6
@export var gaze_timeout := 6.0
@export var max_distance := 3.0
## Also used with the player's eye height when [code]true[/code] (PROXIMITY/AREA use feet).
@export var enabled := true

var _player: Node3D
var _camera: Camera3D
var _inside := false
var _gaze_i := 0
var _gaze_held := 0.0
var _gaze_since := 0.0


func _ready() -> void:
	if kind == Kind.INTERACT:
		var t := get_node_or_null(target)
		if t and t.has_signal("interacted"):
			t.connect("interacted", func(_by): _fire())
		else:
			push_warning("EventTrigger %s: target has no 'interacted' signal" % name)
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if _player == null:
			return
		_camera = _player.get_node_or_null("Head/Mount/Camera3D") as Camera3D
	match kind:
		Kind.AREA:
			var local := global_transform.affine_inverse() * _player.global_position
			var inside := absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 \
				and local.y >= -0.2 and local.y <= size.y
			if inside and not _inside:
				_fire()
			_inside = inside
		Kind.PROXIMITY:
			var t := get_node_or_null(target) as Node3D
			var c := t.global_position if t else global_position
			var d := Vector2(c.x - _player.global_position.x, c.z - _player.global_position.z).length()
			var inside := d <= radius
			if inside and not _inside:
				_fire()
			_inside = inside
		Kind.GAZE:
			_gaze(delta)


func _gaze(delta: float) -> void:
	var points := get_children().filter(func(c): return c is Marker3D)
	if points.is_empty() or _camera == null:
		return
	if _gaze_i > 0:
		_gaze_since += delta
		if _gaze_since > gaze_timeout:
			_gaze_i = 0
			_gaze_held = 0.0
	if looking_at((points[_gaze_i] as Marker3D).global_position):
		_gaze_held += delta
		if _gaze_held >= gaze_hold:
			_gaze_i += 1
			_gaze_held = 0.0
			_gaze_since = 0.0
			if _gaze_i >= points.size():
				_gaze_i = 0
				_fire()
	else:
		_gaze_held = maxf(0.0, _gaze_held - delta * 2.0)


## True when [param p] is near the centre of the view, close enough and not hidden by walls.
func looking_at(p: Vector3) -> bool:
	var eye := _camera.global_position
	var to := p - eye
	if to.length() > max_distance or to.length() < 0.05:
		return false
	var fwd := -_camera.global_basis.z
	if rad_to_deg(fwd.angle_to(to)) > gaze_cone_deg:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, p - to.normalized() * 0.05, HospitalRoom.WORLD_LAYER)
	if _player is CollisionObject3D:
		q.exclude = [(_player as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _fire() -> void:
	if enabled:
		fired.emit(self)
