class_name HintRest
extends RefCounted
## The line of keys leaves the screen when it has been read: the river is the picture, not the
## keyboard. It is back at once for whatever is new, for a while on every leg, and for a rower who
## sits with an oar and does nothing.

## So long a set of keys stays (s): when it is new, on the first leg of a voyage, on a later leg.
const NEW_SECONDS: float = 10.0
const FIRST_LEG_SECONDS: float = 30.0
const AGAIN_SECONDS: float = 4.0
## Somebody who did nothing for so long may have forgotten the keys (s).
const IDLE_SECONDS: float = 5.0
const FADE_SECONDS: float = 0.6

## How long each set was on the screen on this voyage (s).
var _seen: Dictionary[String, float] = {}
var _leg: int = -1
var _idle: float = 0.0
var _alpha: float = 1.0


## How visible the keys are, 0 to 1. id: the set. idle: the player could act and does not.
## docked: at the dock there is time, they stay.
func advance(id: String, leg: int, docked: bool, idle: bool, delta: float) -> float:
	if leg != _leg:
		_leg = leg
		for old: String in _seen:
			_seen[old] = minf(_seen[old], maxf(_limit(leg) - AGAIN_SECONDS, 0.0))
	_idle = _idle + delta if idle else 0.0
	var wanted: bool = docked or _idle > IDLE_SECONDS or _seen.get(id, 0.0) < _limit(leg)
	if wanted and not docked:
		_seen[id] = _seen.get(id, 0.0) + delta
	_alpha = move_toward(_alpha, 1.0 if wanted else 0.0, delta / FADE_SECONDS)
	return _alpha


func _limit(leg: int) -> float:
	return FIRST_LEG_SECONDS if leg == 0 else NEW_SECONDS
