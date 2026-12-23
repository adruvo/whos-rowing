class_name FrameClock
extends RefCounted
## The true length of a frame. The engine cuts the delta of a long frame to a few physics ticks,
## so a game that goes by delta alone falls behind the world by the rest. Fine for a game that
## runs here, wrong for the picture of one that runs on another machine.

## Less missing than this is only the smoothing of the engine.
const MISSING: float = 0.04

var _last_usec: int = -1


## delta as the engine gave it, or the real time passed when some of it is missing.
func step(delta: float, now_usec: int, time_scale: float = 1.0) -> float:
	var real: float = float(now_usec - _last_usec) / 1000000.0 * time_scale
	var known: bool = _last_usec >= 0
	_last_usec = now_usec
	return real if known and real > delta + MISSING * time_scale else delta
