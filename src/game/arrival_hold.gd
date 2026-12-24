class_name ArrivalHold
extends RefCounted
## The result or end panel waits a moment after the leg ended on screen, so the crew can
## cheer at the finish or go down with the boat before the numbers come.

## The crew's moment after the end of a leg.
const SECONDS: float = 1.3
## A guest waits at most this long for the end of the leg to come on screen.
const WAIT: float = 2.5

## The phase whose panel waits, -1 for none.
var phase: int = -1

var _left: float = 0.0
var _limit: float = 0.0


## Starts holding the panel of a new phase when the leg just ended on screen (arrived) or a
## guest has not seen the end yet (behind). Returns false when the panel may open at once.
func hold(new_phase: int, old_phase: int, arrived: bool, behind: bool) -> bool:
	var ending: bool = (
		new_phase in [VoyageSim.Phase.RESULT, VoyageSim.Phase.ENDED, GamePanels.COURT]
	)
	if not ending or old_phase != VoyageSim.Phase.LEG or not (arrived or behind):
		return false
	phase = new_phase
	_left = SECONDS if arrived else WAIT
	_limit = WAIT
	return true


func is_holding() -> bool:
	return phase >= 0


func clear() -> void:
	phase = -1


## Counts down. arrived: the end of the leg came on screen just now; seen: it is on screen.
## Returns the phase whose panel opens now, -1 while it still waits.
func due(delta: float, arrived: bool, seen: bool) -> int:
	if phase < 0:
		return -1
	if arrived:
		_left = minf(_left, SECONDS)
	_left -= delta
	_limit -= delta
	if (_left <= 0.0 and seen) or _limit <= 0.0:
		var opened: int = phase
		phase = -1
		return opened
	return -1
