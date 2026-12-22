class_name ScreenShake
extends RefCounted
## One soft swing of the picture for a rare, big moment. Never for what happens all the time:
## a picture that keeps trembling is unpleasant. So a nudge is small and smooth, nudges never
## add up, and after one the picture rests. strength is the setting, 0 = no movement at all.

const SECONDS: float = 0.45
## Quiet time after a nudge begins. Whatever asks in between is not shown.
const REST: float = 8.0

var strength: float = 1.0
## Farthest the picture moves, in pixels at 1080 lines.
var max_offset: float = 5.0

var _power: float = 0.0
var _age: float = SECONDS
var _rest: float = 0.0


## power 0..1.
func nudge(power: float) -> void:
	if _rest > 0.0 or strength <= 0.0 or Juice.reduced_motion:
		return
	_power = clampf(power, 0.0, 1.0)
	_age = 0.0
	_rest = REST


func is_active() -> bool:
	return _age < SECONDS and strength > 0.0


## Moves on by delta and returns the offset for this frame: down, back, a little up, still.
func update(delta: float) -> Vector2:
	_rest = maxf(_rest - delta, 0.0)
	_age = minf(_age + delta, SECONDS)
	if not is_active():
		return Vector2.ZERO
	var part: float = _age / SECONDS
	var swing: float = sin(part * TAU) * (1.0 - part) * (1.0 - part)
	return Vector2(0.25, 1.0) * swing * _power * max_offset * minf(strength, 1.0)


func stop() -> void:
	_age = SECONDS
	_rest = 0.0
