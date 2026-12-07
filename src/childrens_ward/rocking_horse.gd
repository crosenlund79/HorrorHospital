extends Node3D
## Operation 012: the playroom's rocking horse. [method rock] sets it swinging on its
## rockers (rolling, so it creeps a little along the floor), damped back to rest; a creak
## at each turn. The model sits on the child "Pivot" (the rockers' centre).

@export var rocker_radius := 1.3
@export var period := 1.55
@export var damping := 6.5          ## seconds for the swing to fall to a third

var _amp := 0.0
var _t := 0.0
var _last_sign := 0.0
@onready var pivot: Node3D = $Pivot


func is_rocking() -> bool:
	return _amp > 0.004


## Starts (or renews) a swing of [param degrees].
func rock(degrees := 7.0) -> void:
	_amp = deg_to_rad(degrees)
	_t = 0.0


func _process(delta: float) -> void:
	if _amp <= 0.0:
		return
	_t += delta
	var a := _amp * exp(-_t / damping)
	var th := a * sin(TAU * _t / period)
	pivot.rotation.z = th
	pivot.position = Vector3(-rocker_radius * th, rocker_radius, 0.0)
	var s := signf(cos(TAU * _t / period))
	if s != _last_sign and _last_sign != 0.0 and a > deg_to_rad(0.8):
		var ad := AudioDirector.of(get_tree())
		if ad:
			ad.play_at("cw_rock_creak", global_position + Vector3(0, 0.3, 0),
					{"gain_db": linear_to_db(clampf(a / deg_to_rad(7.0), 0.15, 1.0))})
	_last_sign = s
	if a < deg_to_rad(0.05):
		_amp = 0.0
		pivot.rotation.z = 0.0
		pivot.position = Vector3(0, rocker_radius, 0)
