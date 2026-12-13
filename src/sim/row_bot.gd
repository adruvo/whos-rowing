class_name RowBot
extends RefCounted
## A rubber duck at an empty seat. It means well: it tries to copy the rhythm of the
## humans, but every duck has its own way to get it wrong. A steady human beat (or a
## shout) keeps the ducks focused; hectic rowing makes them worse.

## EAGER jumps the beat and rows on its own when nobody does, LATE is always a bit behind
## and sometimes very, DREAMY watches butterflies and misses whole strokes.
enum Mood { EAGER, LATE, DREAMY }
## What went wrong with the last stroke.
enum Slip { NONE, EARLY, LATE, MISSED, BACKWARD }

const MIN_DELAY: int = 1
const SHARP_DELAY: int = 3
const VAGUE_DELAY: int = 8
const NEUTRAL_POWER: float = 0.95
const STEER_POWER: float = 0.6
const MIN_POWER: float = 0.35
const MAX_POWER: float = 1.5
const START_FOCUS: float = 0.35
const FOCUS_GAIN: float = 0.17
const FOCUS_LOSS: float = 0.24
## A human beat counts as steady when it changes by at most this many ticks.
const STEADY_TICKS: int = 4
const SHOUT_FOCUS: float = 0.5
const SLIP_VAGUE: float = 0.55
const SLIP_FOCUSED: float = 0.13
## A duck that slipped is embarrassed and loses some focus.
const SLIP_SHAME: float = 0.16
const BORED_TICKS: int = 75
const SOLO_BEAT: int = 46

var side: int = 1
var mood: Mood = Mood.LATE
## 0 = chasing butterflies, 1 = a professional.
var focus: float = START_FOCUS
## Set for one tick when a stroke goes wrong, so the view can laugh about it.
var slip: Slip = Slip.NONE

var _delay: int = -1
var _hold: int = 0
var _power: float = NEUTRAL_POWER
var _direction: float = 1.0
var _pulled: bool = false
var _since_lead: int = 0
var _beat: int = 0
## Ticks until an eager duck pulls before the human does, -1 for not planned.
var _jump_in: int = -1


func _init(new_side: int = 1, new_mood: Mood = Mood.LATE) -> void:
	side = new_side
	mood = new_mood


## The character of the duck on a seat. The same on every machine, so it is not sent.
static func mood_for(seat: int, seed_value: int) -> Mood:
	return posmod(seed_value + seat, Mood.size()) as Mood


## Somebody shouted: wake up.
func shout() -> void:
	focus = minf(focus + SHOUT_FOCUS, 1.0)


## lead_started: a human began a stroke on this tick. lead_bracing: a human drags the
## blade. steer: where the boat should turn, -1 (toward -x) to 1 (toward +x).
## Returns the row value for this tick: 0 = blade out, negative = a back stroke.
func decide(lead_started: bool, lead_bracing: bool, steer: float, rng: SimRng) -> float:
	slip = Slip.NONE
	_since_lead += 1
	if lead_started:
		_listen()
		if _delay < 0 and _hold == 0:
			_plan(rng)
	elif mood == Mood.EAGER and _since_lead > BORED_TICKS and _delay < 0 and _hold == 0:
		_since_lead = BORED_TICKS - SOLO_BEAT
		_delay = 0
		_direction = 1.0
		slip = Slip.EARLY
	if _jump_in >= 0:
		_jump_in -= 1
		if _jump_in < 0 and _hold == 0 and _delay < 0:
			_delay = 0
			_direction = 1.0
			slip = Slip.EARLY
	if _delay >= 0:
		_delay -= 1
		if _delay < 0:
			_hold = OarSim.PULL_TICKS + 1
			# A stroke on the right side turns the boat to the left, so ease off to go
			# right. Only a duck that pays attention steers well.
			var care: float = STEER_POWER * lerpf(0.25, 1.0, focus)
			_power = clampf(NEUTRAL_POWER - steer * float(side) * care, MIN_POWER, MAX_POWER)
	if _hold > 0:
		_hold -= 1
		_pulled = true
		return _power * _direction
	# Keep the blade in the water for as long as the humans brace.
	if _pulled and lead_bracing:
		return _power * _direction
	_pulled = false
	return 0.0


## Focus follows how even the humans row.
func _listen() -> void:
	var steady: bool = _beat > 0 and absi(_since_lead - _beat) <= STEADY_TICKS
	focus = clampf(focus + (FOCUS_GAIN if steady else -FOCUS_LOSS), 0.0, 1.0)
	_beat = _since_lead
	_since_lead = 0


func _plan(rng: SimRng) -> void:
	_direction = 1.0
	_delay = rng.range_int(MIN_DELAY, roundi(lerpf(VAGUE_DELAY, SHARP_DELAY, focus)))
	if not rng.chance(lerpf(SLIP_VAGUE, SLIP_FOCUSED, focus)):
		return
	focus = maxf(focus - SLIP_SHAME, 0.0)
	match mood:
		Mood.EAGER:
			if rng.chance(0.2):
				slip = Slip.BACKWARD
				_direction = -1.0
			elif _beat > OarSim.PULL_TICKS + 8:
				# This stroke is fine, the next one comes too soon.
				_jump_in = maxi(_beat - rng.range_int(7, 12), OarSim.PULL_TICKS + 4)
		Mood.LATE:
			slip = Slip.LATE
			_delay = rng.range_int(9, 15)
		Mood.DREAMY:
			if rng.chance(0.25):
				slip = Slip.BACKWARD
				_direction = -1.0
			else:
				slip = Slip.MISSED
				_delay = -1
