class_name ScreenShake
extends RefCounted
## Trauma based screen shake. The view adds trauma on impacts and applies offset() each
## frame. strength comes from the screen shake setting, 0 disables shake completely.

var strength: float = 1.0
var max_offset: float = 28.0
var decay_per_second: float = 1.8

var _trauma: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	_rng.seed = seed_value


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func trauma() -> float:
	return _trauma


func is_active() -> bool:
	return _trauma > 0.0 and strength > 0.0


## Decays trauma and returns the offset for this frame.
func update(delta: float) -> Vector2:
	if _trauma <= 0.0:
		return Vector2.ZERO
	var power: float = _trauma * _trauma * max_offset * clampf(strength, 0.0, 2.0)
	_trauma = maxf(_trauma - decay_per_second * delta, 0.0)
	if power <= 0.0:
		return Vector2.ZERO
	return Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * power


func stop() -> void:
	_trauma = 0.0
