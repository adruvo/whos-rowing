class_name Hop
extends RefCounted
## Carries a crate or a character from its old place to a new one in an arc when its
## state changes, so nothing jumps: overboard, aboard, onto a seat.

const SECONDS: float = 0.5
const FARTHEST: float = 12.0

var left: float = 0.0
## How long the arc under way takes.
var seconds: float = SECONDS

var _state: int = -1
var _from: Vector3 = Vector3.ZERO


func is_flying() -> bool:
	return left > 0.0


## It got here by itself: no arc.
func settle(state: int) -> void:
	_state = state
	left = 0.0


func was(state: int) -> bool:
	return _state == state


## Where to draw the thing now. last is where it was drawn on the frame before.
func move(
	state: int, last: Vector3, target: Vector3, height: float, delta: float, slow: float = 1.0
) -> Vector3:
	if state != _state:
		if _state >= 0 and last.distance_to(target) < FARTHEST:
			_from = last
			seconds = SECONDS * slow
			left = seconds
		_state = state
	if left <= 0.0:
		return target
	left = maxf(left - delta, 0.0)
	var part: float = 1.0 - left / seconds
	return _from.lerp(target, part) + Vector3.UP * sin(part * PI) * height
