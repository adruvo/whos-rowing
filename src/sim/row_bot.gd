class_name RowBot
extends RefCounted
## A bot rower for an empty seat. It copies the rhythm of the humans: a moment after a
## human starts a stroke it pulls too, and it braces while they brace. It always pulls
## forward and puts more or less power in to keep the boat near the safe lane, so a solo
## player steers with back strokes and by choosing when to row.

const MIN_DELAY: int = 1
const MAX_DELAY: int = 6
const NEUTRAL_POWER: float = 0.95
const STEER_POWER: float = 0.6
const MIN_POWER: float = 0.35
const MAX_POWER: float = 1.5

var side: int = 1

var _delay: int = -1
var _hold: int = 0
var _power: float = NEUTRAL_POWER
var _pulled: bool = false


func _init(new_side: int = 1) -> void:
	side = new_side


## lead_started: a human began a stroke on this tick. lead_bracing: a human drags the
## blade. steer: where the boat should turn, -1 (toward -x) to 1 (toward +x).
## Returns the row value for this tick (0 = blade out).
func decide(lead_started: bool, lead_bracing: bool, steer: float, rng: SimRng) -> float:
	if lead_started and _delay < 0 and _hold == 0:
		_delay = rng.range_int(MIN_DELAY, MAX_DELAY)
		# A stroke on the right side turns the boat to the left, so ease off to go right.
		_power = clampf(NEUTRAL_POWER - steer * float(side) * STEER_POWER, MIN_POWER, MAX_POWER)
	if _delay >= 0:
		_delay -= 1
		if _delay < 0:
			_hold = OarSim.PULL_TICKS + 1
	if _hold > 0:
		_hold -= 1
		_pulled = true
		return _power
	# Keep the blade in the water for as long as the humans brace.
	if _pulled and lead_bracing:
		return _power
	_pulled = false
	return 0.0
