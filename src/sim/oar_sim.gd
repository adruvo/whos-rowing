class_name OarSim
extends RefCounted
## One oar. Press to dip and pull one stroke, release to lift the blade. Keep holding
## after the pull and the blade drags in the water (a brace). Pressing again before the
## blade has recovered catches a crab and costs time.

enum Phase { READY, PULL, BRACE, RECOVER }
enum Change { NONE, STARTED, ENDED, CRAB }

const PULL_TICKS: int = 16
const RECOVER_TICKS: int = 10
const CRAB_TICKS: int = 8
const HOLD_THRESHOLD: float = 0.15
const MIN_DEPTH: float = 0.3
const SYNC_BOOST: float = 1.3
## Extra push per stroke of a running streak, up to STREAK_CAP strokes.
const STREAK_BOOST: float = 0.04
const STREAK_CAP: int = 8

var phase: Phase = Phase.READY
var ticks: int = 0
## 1 for a forward stroke, -1 for a back stroke.
var direction: int = 1
var depth: float = 1.0
var boost: float = 1.0
## Ticks the current recovery takes: a short stroke recovers faster.
var recover_length: int = RECOVER_TICKS

var _was_held: bool = false


## Advances one tick with the player's row and back values (0..1, may be above 1 for bots).
func step(row: float, back: float) -> Change:
	var held: bool = row > HOLD_THRESHOLD or back > HOLD_THRESHOLD
	var pressed: bool = held and not _was_held
	_was_held = held
	var change: Change = Change.NONE
	match phase:
		Phase.READY:
			if pressed:
				phase = Phase.PULL
				ticks = 0
				boost = 1.0
				direction = -1 if back > row else 1
				depth = maxf(maxf(row, back), MIN_DEPTH)
				change = Change.STARTED
		Phase.PULL:
			ticks += 1
			if not held:
				recover_length = maxi(roundi(float(RECOVER_TICKS) * progress()), 3)
				_enter_recover()
				change = Change.ENDED
			elif ticks >= PULL_TICKS:
				phase = Phase.BRACE
				ticks = 0
				change = Change.ENDED
		Phase.BRACE:
			ticks += 1
			if not held:
				recover_length = RECOVER_TICKS
				_enter_recover()
		Phase.RECOVER:
			ticks += 1
			if pressed:
				ticks = maxi(ticks - CRAB_TICKS, 0)
				change = Change.CRAB
			elif ticks >= recover_length:
				phase = Phase.READY
				ticks = 0
	return change


## How much harder a stroke in sync pulls. A crew that stays in rhythm really flies.
static func sync_boost(streak: int) -> float:
	return SYNC_BOOST + STREAK_BOOST * float(clampi(streak - 1, 0, STREAK_CAP))


## Part of the current phase that is done, 0..1.
func progress() -> float:
	match phase:
		Phase.PULL:
			return clampf(float(ticks) / float(PULL_TICKS), 0.0, 1.0)
		Phase.RECOVER:
			return clampf(float(ticks) / float(maxi(recover_length, 1)), 0.0, 1.0)
	return 0.0


## Signed share of the full oar force right now: positive pushes the boat forward.
func force_factor() -> float:
	if phase != Phase.PULL:
		return 0.0
	return float(direction) * depth * boost * sin(PI * progress())


## 1 while the blade drags in the water, else 0.
func brace_factor() -> float:
	return 1.0 if phase == Phase.BRACE else 0.0


## Sets the oar to a state received over the network. held: the button was down then.
func restore(new_phase: Phase, part: float, new_direction: int, held: bool) -> void:
	phase = new_phase
	direction = new_direction
	recover_length = RECOVER_TICKS
	_was_held = held
	match phase:
		Phase.PULL:
			ticks = roundi(part * float(PULL_TICKS))
		Phase.RECOVER:
			ticks = roundi(part * float(RECOVER_TICKS))
		_:
			ticks = 0


## Somebody honked right behind the rower: the stroke that was being pulled is gone.
func startle() -> bool:
	if phase != Phase.PULL:
		return false
	recover_length = RECOVER_TICKS
	_enter_recover()
	return true


func is_busy() -> bool:
	return phase != Phase.READY


func _enter_recover() -> void:
	phase = Phase.RECOVER
	ticks = 0
