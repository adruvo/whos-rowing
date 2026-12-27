class_name TroubleWedding
extends Trouble
## The troll wedding. The cake travels on the bow with candles on it, and every now and then it
## burns: only the pump puts it out. At the end hangs a rope with ribbons, where the guests want
## three chords: everybody honks at the same moment.
##
## Record: count the flames on the cake (HERE), then the chords sung (BUSY), progress how much of
## the cake is gone, who ALL while a chord is due.

const CAKE: Vector2 = Vector2(0.0, 3.5)
const INTRO: int = 70
## A fire begins with so many flames, one stroke of the pump takes one, and left alone it grows.
const FLAMES: int = 4
const MOST_FLAMES: int = 8
const GROWS: int = 75
## Ticks from one fire to the next, and a knock of this strength (m/s) lights it, too.
const QUIET_LEAST: int = 270
const QUIET_MOST: int = 480
const KNOCK: float = 1.6
const KNOCK_REST: int = 80
## With nobody else aboard the ducks blow at it.
const DUCKS_BLOW: int = 55
const CHORDS: int = 3
const REACH: float = 3.0
## From the first horn to the last one of a chord, and the breath between two.
const TOGETHER: int = 42
const BREATH: int = 26
## The guests bring their own hunger: what is eaten when they are kept waiting is from here on.
const LEFT: float = 0.45
const ALL: int = TroubleTroll.ALL

var _next_fire: int = 90
var _burning: int = 0
var _sang: int = 0
var _open: int = 0
var _breath: int = 0


func _arrive(_leg: LegSim, _y: float) -> void:
	now.is_aboard = true
	now.place = CAKE
	_next_fire = 60


func _step(leg: LegSim) -> void:
	match now.phase:
		TroubleRecord.Phase.COMING:
			if ticks >= INTRO:
				enter(TroubleRecord.Phase.HERE)
				tell(leg, Beat.HERE)
		TroubleRecord.Phase.HERE:
			_burn(leg)
			var gate: float = StageRules.gate_y(leg.river)
			hold(leg.boat, gate)
			if not now.is_over() and _is_at(leg, gate):
				now.count = 0
				now.progress = minf(now.progress, LEFT)
				enter(TroubleRecord.Phase.BUSY)
				tell(leg, Beat.MOVES, ALL)
		TroubleRecord.Phase.BUSY:
			hold(leg.boat, StageRules.gate_y(leg.river))
			_conduct(leg)


static func _is_at(leg: LegSim, gate: float) -> bool:
	return DeedSim.jam_gap(leg.boat, Vector3(0.0, 0.0, gate)) < REACH


func _burn(leg: LegSim) -> void:
	if now.count == 0:
		_next_fire -= 1
		if _next_fire <= 0 or _next_fire < QUIET_LEAST - KNOCK_REST and _is_knocked(leg):
			now.count = FLAMES
			_burning = 0
			tell(leg, Beat.HURT)
		return
	_burning += 1
	if _burning % GROWS == 0:
		now.count = mini(now.count + 1, MOST_FLAMES)
	if leg.is_lone() and _burning % DUCKS_BLOW == 0:
		_douse(leg, -1)
	now.progress = minf(now.progress + pace() * float(now.count) / float(FLAMES + 1), 1.0)
	if now.progress >= 1.0:
		finish(leg, TroubleRecord.Phase.WON)


static func _is_knocked(leg: LegSim) -> bool:
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.BUMP and event.value > KNOCK:
			return true
	return false


func hosed(leg: LegSim, slot: int) -> void:
	if now.phase == TroubleRecord.Phase.HERE and now.count > 0:
		_douse(leg, slot)


func _douse(leg: LegSim, slot: int) -> void:
	now.count = maxi(now.count - 1, 0)
	if now.count == 0:
		_next_fire = _rng.range_int(QUIET_LEAST, QUIET_MOST)
		tell(leg, Beat.HIT, -1, slot)


func honked(leg: LegSim, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.BUSY or now.who != ALL:
		return
	_open = maxi(_open, 1)
	_sang |= 1 << slot
	for member: int in people(leg):
		if _sang & (1 << member) == 0:
			return
	now.count += 1
	now.who = TroubleRecord.NOBODY
	_breath = BREATH
	tell(leg, Beat.HIT, -1, slot)
	if now.count >= CHORDS:
		finish(leg, TroubleRecord.Phase.PLEASED, slot)


## A crate in the water is nothing to it.
func fed(_leg: LegSim, _crate: CrateState, _slot: int) -> void:
	pass


func _conduct(leg: LegSim) -> void:
	_breath = maxi(_breath - 1, 0)
	if _breath == 0 and now.who != ALL:
		now.who = ALL
		_sang = 0
		_open = 0
	if _open > 0:
		_open += 1
		if _open > TOGETHER:
			# Somebody came too late: once more from the start of this one.
			tell(leg, Beat.SLIP)
			now.who = TroubleRecord.NOBODY
			_open = 0
			_breath = BREATH
	now.progress = minf(now.progress + pace(), 1.0)
	if now.progress >= 1.0:
		finish(leg, TroubleRecord.Phase.WON)
