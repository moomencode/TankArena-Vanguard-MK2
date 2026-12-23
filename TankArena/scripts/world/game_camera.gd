extends Camera2D
## Follow camera with a small optional shake.

var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _shake_duration: float = 0.0


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 7.0


func shake(strength: float = 3.0, time: float = 0.15) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and not bool(sm.get_setting("shake", true)):
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, time)
	_shake_duration = maxf(_shake_duration, time)


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / maxf(0.01, _shake_duration), 0.0, 1.0)
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_strength * k
		if _shake_time <= 0.0:
			offset = Vector2.ZERO
			_shake_strength = 0.0
			_shake_duration = 0.0
