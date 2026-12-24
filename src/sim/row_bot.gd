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
## Ducks that row without a human pull on this shared beat, with less than full power.
const ALONE_BEAT: int = 36
const ALONE_POWER: float = 0.78
## A human who rowed this recently sets the beat, an order to row changes nothing then.
const LED_TICKS: int = 50
## How long an order counts, by CallDefs.Call. Bailing ends early when the boat is dry.
const ORDER_TICKS: PackedInt32Array = [64, 64, 300, 44, 420]
const TURN_POWER: float = 1.25
const TURN_BACK_POWER: float = 0.7
const STOP_POWER: float = 0.8
## With a drum aboard the ducks pull on its beat, whatever the people do.
const DRUM_BEAT: int = 36
const DRUM_POWER: float = 0.95

var side: int = 1
var mood: Mood = Mood.LATE
## 0 = chasing butterflies, 1 = a professional.
var focus: float = START_FOCUS
## Set for one tick when a stroke goes wrong, so the view can laugh about it.
var slip: Slip = Slip.NONE
## The call this duck is following (CallDefs.Call), -1 for none.
var order: int = -1
## Set by the leg: no human holds an oar right now, so the ducks keep the boat going.
var alone: bool = false
## Set by the leg: the tick of the shared beat.
var beat_tick: int = 0
## Set by the leg: a drum beats the time (DRUM_BEAT), on drum_tick.
var drum: bool = false
var drum_tick: int = 0
## Set by the leg: the boat hangs over a waterfall. Ducks know that nobody rows there.
var quiet: bool = false

var _order_left: int = 0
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


## A rower called something. Ducks drop what they are doing and do it.
func obey(call: int) -> void:
	if not CallDefs.is_order(call):
		return
	order = call
	_order_left = ORDER_TICKS[call]
	_delay = -1
	_hold = 0
	_jump_in = -1
	focus = minf(focus + SHOUT_FOCUS, 1.0)


func is_bailing() -> bool:
	return order == CallDefs.Call.BAIL


func stop_order() -> void:
	order = -1
	_order_left = 0


## lead_started: a human began a stroke on this tick. lead_bracing: a human drags the
## blade. steer: where the boat should turn, -1 (toward -x) to 1 (toward +x).
## oar_ready: the oar is out of the water and may start a stroke.
## Returns the row value for this tick: 0 = blade out, negative = a back stroke.
func decide(
	lead_started: bool, lead_bracing: bool, steer: float, rng: SimRng, oar_ready: bool = true
) -> float:
	slip = Slip.NONE
	_since_lead += 1
	if _order_left > 0:
		_order_left -= 1
		if _order_left == 0:
			stop_order()
	if quiet:
		_delay = -1
		_jump_in = -1
		_since_lead = 0
		return 0.0
	if order >= 0 and order != CallDefs.Call.ROW:
		if lead_started:
			_listen()
		return _follow_order(oar_ready)
	if drum:
		return _on_drum(steer, oar_ready)
	if (alone or order == CallDefs.Call.ROW) and _since_lead > LED_TICKS:
		return _keep_going(steer, oar_ready)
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


## Left and right: one side pulls, the other backs. Stop: blade in and hold it there.
func _follow_order(oar_ready: bool) -> float:
	if order == CallDefs.Call.BAIL:
		return 0.0
	if _hold > 0:
		_hold -= 1
		return _power * _direction
	if not oar_ready:
		return 0.0
	_hold = OarSim.PULL_TICKS
	_direction = -1.0
	_power = STOP_POWER
	if order == CallDefs.Call.STOP:
		_hold = maxi(_order_left, 1)
	else:
		var way: int = -1 if order == CallDefs.Call.LEFT else 1
		# A stroke on the right side turns the boat to the left.
		if side * way < 0:
			_direction = 1.0
			_power = TURN_POWER
		else:
			_power = TURN_BACK_POWER
	return _power * _direction


## Nobody leads: all ducks pull on one shared beat and steer as well as they can see.
func _keep_going(steer: float, oar_ready: bool) -> float:
	if _hold > 0:
		_hold -= 1
		return _power
	if beat_tick % ALONE_BEAT != 0 or not oar_ready:
		return 0.0
	_hold = OarSim.PULL_TICKS
	_power = clampf(ALONE_POWER - steer * float(side) * STEER_POWER, MIN_POWER, MAX_POWER)
	return _power


## The drum: a stroke on every beat, steering a little. The beat never changes, so a duck
## with a drum is a good rower, and the crew follows it rather than each other.
func _on_drum(steer: float, oar_ready: bool) -> float:
	if _hold > 0:
		_hold -= 1
		return _power
	if drum_tick % DRUM_BEAT != 0 or not oar_ready:
		return 0.0
	_hold = OarSim.PULL_TICKS
	_power = clampf(DRUM_POWER - steer * float(side) * STEER_POWER, MIN_POWER, MAX_POWER)
	return _power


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
