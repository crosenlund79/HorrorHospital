extends Node3D
## Operation 012: a cot mobile turning slowly in the draught, now and then stopping, now
## and then turning the other way.

var _speed := 0.0
var _target := 0.0
var _next := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	rotation.y = _rng.randf() * TAU
	_next = _rng.randf_range(2.0, 10.0)


func _process(delta: float) -> void:
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(8.0, 30.0)
		_target = 0.0 if _rng.randf() < 0.35 else _rng.randf_range(0.04, 0.16) * (1.0 if _rng.randf() < 0.6 else -1.0)
	_speed = move_toward(_speed, _target, delta * 0.02)
	rotation.y += _speed * delta
