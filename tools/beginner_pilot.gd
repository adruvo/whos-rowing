extends AutoPilot
## Somebody who has read nothing: rows as soon as there is an oar, sees a turn a second too late,
## pulls on the wrong side every third time, and two of them often answer the same rock at once.
## Slowly gets better: after some minutes most of it is right.

## Ticks between seeing something and doing something.
const LATE: int = 36
## Share of wrong answers at the start, and what is left after LEARNED ticks on the river.
const WRONG: float = 0.42
const WRONG_LATER: float = 0.12
const LEARNED: int = 6 * 60 * LegSim.TICKS_PER_SECOND

var _seen: PackedFloat32Array = PackedFloat32Array()
var _rowed: int = 0
var _dice: SimRng
## The answer to the turn ahead stays for some strokes, right or wrong.
var _stubborn: int = 0
var _is_wrong: bool = false


func _init(player_slot: int, seed_value: int, care: float = 0.3) -> void:
	super(player_slot, seed_value, care)
	style = Style.CHAOS
	_dice = SimRng.new(seed_value * 31 + player_slot)


func step(leg: LegSim) -> PlayerInput:
	if leg.phase == LegSim.Phase.RIVER:
		_rowed += 1
		_seen.append(_steer(leg, leg.crew.members[slot]))
		if _seen.size() > LATE:
			_seen.remove_at(0)
	return super(leg)


func _row_in_chaos(_leg: LegSim, me: CrewMember) -> void:
	_stubborn -= 1
	if _stubborn <= 0:
		_stubborn = _dice.range_int(3, 6)
		var part: float = clampf(float(_rowed) / float(LEARNED), 0.0, 1.0)
		_is_wrong = _dice.chance(lerpf(WRONG, WRONG_LATER, part))
	var turn: float = _seen[0] if not _seen.is_empty() else 0.0
	var want: float = turn * float(BoatSpec.seat_side(me.seat)) * (-1.0 if _is_wrong else 1.0)
	_power = _dice.range_float(0.7, 1.0)
	_back = want > 0.45 and _dice.chance(0.6)
	_hold = _dice.range_int(8, OarSim.PULL_TICKS + 8)
	# Rest when the boat should turn my way, else pull as fast as it goes.
	_rest = _dice.range_int(22, 40) if want > 0.25 and not _back else _dice.range_int(4, 20)
